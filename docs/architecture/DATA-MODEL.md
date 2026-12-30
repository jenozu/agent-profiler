# Data model (draft)

## 1. Principles

Ledger rows are unique per API response. Aggregates are computed, not stored (caches may be rebuilt). Every row
traces to a source and offset. Re-importing is idempotent.

## 2. Schema

```sql
CREATE TABLE source (
  id INTEGER PRIMARY KEY, provider TEXT NOT NULL, kind TEXT NOT NULL, path TEXT NOT NULL UNIQUE,
  size INTEGER NOT NULL, mtime_ns INTEGER NOT NULL, prefix_hash TEXT NOT NULL,
  parsed_offset INTEGER NOT NULL DEFAULT 0, adapter_version TEXT NOT NULL,
  status TEXT NOT NULL, last_scanned TEXT NOT NULL);

CREATE TABLE project (
  id INTEGER PRIMARY KEY, identity TEXT NOT NULL UNIQUE, label TEXT NOT NULL);

CREATE TABLE session (
  id INTEGER PRIMARY KEY, provider TEXT NOT NULL, provider_session_id TEXT NOT NULL,
  project_id INTEGER REFERENCES project(id), surface TEXT NOT NULL, provider_version TEXT,
  started_at TEXT, ended_at TEXT, completeness TEXT NOT NULL,
  UNIQUE (provider, provider_session_id));

CREATE TABLE agent_node (
  id INTEGER PRIMARY KEY, session_id INTEGER NOT NULL REFERENCES session(id) ON DELETE CASCADE,
  external_id TEXT NOT NULL, parent_id INTEGER REFERENCES agent_node(id), agent_type TEXT,
  link_confidence TEXT NOT NULL, UNIQUE (session_id, external_id));

CREATE TABLE event (
  id INTEGER PRIMARY KEY, event_key TEXT NOT NULL UNIQUE,
  session_id INTEGER NOT NULL REFERENCES session(id) ON DELETE CASCADE,
  agent_id INTEGER NOT NULL REFERENCES agent_node(id),
  source_id INTEGER NOT NULL REFERENCES source(id), source_offset INTEGER NOT NULL,
  seq INTEGER NOT NULL, ts TEXT, type TEXT NOT NULL, accuracy TEXT NOT NULL, payload TEXT NOT NULL);
CREATE INDEX event_session_order ON event(session_id, ts, seq);

CREATE TABLE model_request (
  id INTEGER PRIMARY KEY, provider TEXT NOT NULL, message_id TEXT NOT NULL, request_id TEXT NOT NULL DEFAULT '',
  session_id INTEGER NOT NULL REFERENCES session(id) ON DELETE CASCADE,
  agent_id INTEGER NOT NULL REFERENCES agent_node(id), ts TEXT, model TEXT,
  input_tokens INTEGER, output_tokens INTEGER, cache_read_tokens INTEGER,
  cache_write_5m_tokens INTEGER, cache_write_1h_tokens INTEGER, cache_write_unsplit_tokens INTEGER,
  stop_reason TEXT, accuracy TEXT NOT NULL, usage_source TEXT NOT NULL,
  UNIQUE (provider, message_id, request_id));

CREATE TABLE tool_call (
  id INTEGER PRIMARY KEY, session_id INTEGER NOT NULL REFERENCES session(id) ON DELETE CASCADE,
  tool_use_id TEXT NOT NULL, agent_id INTEGER NOT NULL REFERENCES agent_node(id), tool TEXT NOT NULL,
  category TEXT NOT NULL, args_hash TEXT, outcome TEXT NOT NULL, result_bytes INTEGER, result_hash TEXT,
  duration_ms INTEGER, duration_source TEXT, started_at TEXT, UNIQUE (session_id, tool_use_id));

CREATE TABLE file_access (
  tool_call_id INTEGER NOT NULL REFERENCES tool_call(id) ON DELETE CASCADE, path_token TEXT NOT NULL,
  mode TEXT NOT NULL, range_start INTEGER, range_end INTEGER, content_hash TEXT);

CREATE TABLE command_run (
  tool_call_id INTEGER PRIMARY KEY REFERENCES tool_call(id) ON DELETE CASCADE,
  normalized_hash TEXT NOT NULL, program TEXT, redacted_text TEXT, exit_code INTEGER);

CREATE TABLE import_issue (
  id INTEGER PRIMARY KEY, source_id INTEGER NOT NULL REFERENCES source(id) ON DELETE CASCADE,
  source_offset INTEGER NOT NULL, kind TEXT NOT NULL, detail TEXT NOT NULL,
  UNIQUE (source_id, source_offset, kind));

CREATE TABLE finding (
  id INTEGER PRIMARY KEY, detector TEXT NOT NULL, detector_version TEXT NOT NULL,
  session_id INTEGER NOT NULL REFERENCES session(id) ON DELETE CASCADE,
  confidence TEXT NOT NULL, status TEXT NOT NULL, evidence TEXT NOT NULL);
```

Benchmark, recommendation and external-task tables arrive by migration in IM.08 to IM.10:
`benchmark_task`, `benchmark_run`, `outcome`, `recommendation`, `external_task_link`, `price_table`.

## 3. Incremental import and duplicates

1. Unchanged size, mtime and prefix hash: skip.
2. Longer with the same prefix: parse from `parsed_offset`.
3. Shorter or different prefix: reparse the whole file; unique keys keep it idempotent; remove events of that
   source that no longer exist.
4. Same content under another path: record the source, add no events.
5. Each file is applied in one transaction, so an interrupted import leaves no half state.

A later line for the same response updates the ledger row by the rules in token accounting §4.

## 4. Deletion

Deleting a session or project cascades. `purge` then runs `VACUUM` with `secure_delete` on. Migrations are
forward only and back up the database first.
