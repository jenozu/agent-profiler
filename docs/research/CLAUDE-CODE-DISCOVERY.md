# Claude Code discovery

Labels and source IDs: [capability matrix](PROVIDER-CAPABILITY-MATRIX.md).

## 1. Storage

| Path under `~/.claude/` | Content | Label |
|---|---|---|
| `projects/<project>/<session>.jsonl` | Messages, tool calls and results, system prompt, tool definitions, request parameters | V S1 |
| `projects/<project>/<session>/subagents/` | Subagent transcripts, same format as the parent | V S1 |
| `projects/<project>/<session>/tool-results/` | Large tool outputs spilled to files | V S1 |
| `projects/<project>/<session>.orphaned-*.jsonl`, `*.jsonl.superseded-*` | Set-aside earlier transcripts. **Possible duplicates** | V S1 |
| `history.jsonl` | Typed prompts with timestamp and project path | V S1 |
| `stats-cache.json` | Aggregated token and cost counts shown by `/usage` | V S1 |
| `debug/` | Per-session logs, only while debug logging is on | V S1 |
| `file-history/`, `tasks/`, `session-env/` | Edit snapshots, task lists, environment metadata | V S1 |

Never read by the profiler: `.credentials.json`, `~/.claude.json`, `backups/`, `shell-snapshots/`, `session-env/`.

### Project directory name
The working directory with non-alphanumeric characters replaced by `-`, truncated with a hash beyond 200
characters (V S2). It is lossy, so the project must be identified from the `cwd` recorded inside entries (A: the
field's presence needs checking on the owner's machine). `CLAUDE_CODE_PROJECT_DIR_NAME` can override the name (V).

### Retention: act on this early
- Transcripts are deleted at startup once older than `cleanupPeriodDays`, **default 30** (V S1).
- Desktop Code tab transcripts are kept at any age by default (V S1).
- History already deleted cannot be profiled. Raising the setting or copying transcripts is the owner's choice.
- `claude purge` deletes a project's state (V).

### Format stability
Official documentation says the entry format is internal and changes between versions, and that scripts parsing
the files can break on any release (V S2). The adapter must therefore be tolerant, version-aware and tested
against fixtures for each observed version.

### Transcripts can be absent
`CLAUDE_CODE_SKIP_PROMPT_HISTORY` and `--no-session-persistence` suppress them (V S1). In the sandbox used for
this assignment no transcript file existed at all, although the variable was not set; the reason is unknown (O, U).

## 2. Record content (unverified shapes)

Third-party reports, to be confirmed on the owner's machine (R S11, S12):

- One line per content block; lines from one API response repeat `message.id` and `requestId`.
- `usage` on those lines may be identical, or `output_tokens` may grow across streaming snapshots.
- The final usage record (with `stop_reason`) is sometimes never written, especially for subagents.

The synthetic fixtures in `fixtures/synthetic/` model these cases. **They are not copies of real records.**

## 3. Session identifiers and lineage

- Session ID is the file name; `claude --resume <id>` finds it across projects (V S2).
- `/branch` and `--fork-session` copy history into a new session ID (V S2). Copied records must be counted once.
- Two processes resuming one session write to the same transcript (V S2), so lines can interleave.
- `/clear` starts a new session ID (V S3, S7).
- `--session-id <uuid>` sets the ID of a new session (O: `claude --help`, v2.1.358).

## 4. Verbose transcript

`--verbose` and the terminal and Desktop transcript views change what is **displayed** (Desktop offers Normal,
Thinking and Verbose, V S8). Treat them as views, not extra data sources (A). Thinking shown by the product is not
a requirement of the profiler, which does not analyse or store model reasoning.

## 5. Hooks

Documented events include `SessionStart`, `SessionEnd`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`,
`SubagentStart`, `SubagentStop`, `PreCompact`, `PostCompact`, `Stop` (V S4).

- Common input: `session_id`, `prompt_id`, `transcript_path`, `cwd`, `permission_mode`, `model`,
  `context_window`, `hook_event_name`; `agent_id`/`agent_type` inside subagents (V S4).
- `PostToolUse` carries `tool_input`, `tool_response`, `tool_use_id`, optional `duration_ms` excluding permission
  wait (V S4).
- The transcript is written asynchronously and may lag behind a hook (V S4).
- Input fields of the subagent and compaction events were not read (U).

A future profiler hook must be passive: append metadata locally, return immediately, never block or alter a call.

## 6. CLI structured output

- `--output-format json` returns result, session ID, usage, `total_cost_usd` and per-model breakdown (V S5).
- `stream-json` emits events; `system/init` metadata, `system/api_retry`, and `parent_tool_use_id` identify
  subagent messages (V S5).
- Result `usage` excludes subagents; `total_cost_usd` and `modelUsage` include them (V S6).
- Without `--bare`, `-p` runs a project's hooks and MCP servers even in an untrusted folder (V S5). Benchmarks
  must use trusted fixtures only.

## 7. OpenTelemetry

Off unless configured. Details in [token accounting](TOKEN-ACCOUNTING.md).

- Metrics include `claude_code.token.usage`, `cost.usage`, `session.count`, `active_time.total` (V S3).
- Events include `user_prompt`, `assistant_response`, `tool_result`, `tool_decision`, `api_request`, `api_error`,
  `compaction`, `subagent_completed`, `retention_sweep` (V S3).
- Traces are beta (V S3).
- Prompt text, responses, tool arguments, paths and tool content are withheld by default (V S3). The profiler
  should leave those defaults alone; `OTEL_LOG_RAW_API_BODIES` in particular records whole conversations.

## 8. Unresolved

| ID | Question | How to resolve |
|---|---|---|
| U-1 | How often do transcripts lack final `output_tokens` on the owner's versions? | Windows probe, then compare with OTel or `stream-json` |
| U-2 | Exact record types, field names, and subagent file naming | Windows probe |
| U-3 | How compaction and retries appear in transcripts | Probe plus a controlled session |
| U-4 | Is a tool's wall time recorded in transcripts, or only derivable from timestamps? | Probe |
| U-5 | Do fork copies keep original record UUIDs? | Controlled fork |
