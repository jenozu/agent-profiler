# Normalized event schema (draft 0.1)

## 1. Envelope

Every event has:

| Field | Meaning |
|---|---|
| `schema_version` | `0.1` until IM.01 freezes `1.0` |
| `event_id` | Deterministic: hash of provider, session, record ID and block index |
| `provider`, `surface` | `claude`, `codex`; `cli`, `desktop_code`, `cowork`, `unknown` |
| `provider_version` | As recorded, or null |
| `session_id`, `agent_node_id` | Lineage |
| `seq`, `ts` | Order within the source; UTC timestamp or null |
| `type` | See §2 |
| `provenance` | source ID, byte offset, source kind (`transcript`, `hook`, `otel`, `stream`) |
| `accuracy` | `reported_final`, `reported_partial`, `derived`, `estimated` |
| `payload` | Type specific |

Order by `(ts, source, seq)`; where timestamps tie or are missing, keep source order and do not invent times.

## 2. Event types

| Type | Key payload |
|---|---|
| `session.start` / `session.end` | cwd token, git branch, entrypoint |
| `message.user` / `message.assistant` | size, content hash, optional redacted text; reasoning blocks: size only, never text |
| `model.request` | request ID, message ID, model, token buckets, stop reason, duration, attempt |
| `tool.call` | `tool_use_id`, tool name, category, argument hash, path or command tokens |
| `tool.result` | `tool_use_id`, ok/error/cancelled, size, content hash, truncated flag, duration and its source |
| `agent.spawn` / `agent.complete` | child node, agent type, spawning `tool_use_id` |
| `context.compaction` | trigger, approximate before and after, explicit or inferred |
| `error` / `retry` | class, status code, attempt |
| `permission.decision` | accept or reject, source |
| `unknown` | raw type name and size, no content |

## 3. Durations and outcomes

`duration_source` is `provider` (hook or OTel `duration_ms`) or `timestamps` (result time minus call time, which
includes permission waits and queuing, tier `derived`). The two are never mixed in one aggregate without saying so.
A call with no result is `outcome: unknown`, not failed. A retry chain links calls with equal tool and argument
hash after an error.

## 4. Identity

- **Project:** git remote (hashed) plus root when available, else normalized `cwd`; worktrees of one repository
  group together. The user can merge or split projects.
- **Agent tree:** root node per session; a child links to its parent by the spawning `tool_use_id` or the parent
  directory of its transcript. Unresolved children attach to the root and are flagged.

## 5. Activity categories

Deterministic mapping with a confidence:

| Category | Source of truth |
|---|---|
| `read`, `write`, `search`, `list`, `fetch` | Tool name (high) |
| `test`, `build`, `vcs`, `package`, `explore` | Command rules, user editable (medium) |
| `verification` | Harness records or user rules (high), else command rules (medium) |
| `planning` | Plan mode and task-list tools (medium) |
| `reporting` | Text-only responses (low) |
| `implementation` | Writes and edits (medium) |
| `unclassified` | Everything else |

## 6. Example (synthetic)

```json
{"schema_version":"0.1","event_id":"ev_3f2a","provider":"claude","surface":"cli","provider_version":null,
 "session_id":"00000000-0000-4000-8000-000000000001","agent_node_id":"root","seq":12,
 "ts":"2026-01-01T10:00:05Z","type":"tool.call",
 "provenance":{"source_id":1,"offset":2048,"kind":"transcript"},"accuracy":"reported_final",
 "payload":{"tool_use_id":"toolu_SYNTH1","tool":"Read","category":"read","path":"<project>/src/app.py"}}
```
