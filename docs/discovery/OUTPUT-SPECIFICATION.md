# Sanitized output specification

Status: **proposed**; describes what the scripts are written to produce. No output has been observed.

## 1. Discovery report (`agent-profiler.discovery/1`)

| Section | Content |
|---|---|
| header | Script version, date, mode and sample limits, PowerShell version, OS platform |
| `claude_code` | Counts, bytes and date ranges for main, subagent, set-aside, tool-result, memory and other files; files by month; unreadable paths |
| `schema_sample` | Files and lines read; bad, trailing and oversized lines; record types; field names overall and per type; block types; versions; entrypoints; model IDs |
| `tokens` | Naive and de-duplicated totals; repeated, incomplete, cross-file and sidechain responses; by entrypoint and version |
| `tools` | Calls by built-in tool name; errors; unmatched calls; duration fields found; call-to-result seconds |
| `sessions` | Duration and context size statistics; sessions with several folders, a git branch or an assignment-style ID |
| `agents` | Which linking fields exist; subagent files matched to their spawn result |
| `compaction`, `errors_and_retries` | Marker counts |
| `projects` | Per `project-NNN`: sessions, subagent files, bytes, dates, whether a recorded folder is a git root |
| `settings` | Retention numbers; whether hooks or managed settings exist; telemetry **variable names** only |
| `claude_home_other` | Counts and sizes of debug, telemetry, usage, history and other folders; stats cache key names |
| `claude_desktop` | Per install root: session index key names and links to transcripts; Cowork counts and record types; log counts |

## 2. Controlled test report (`agent-profiler.controlled-test/1`)

Versions and model; exit code; whether the result file is correct; file counts per source; expected versus observed
operations; token totals per source; a per-request transcript and telemetry comparison (`r01`, `r02`, ...);
telemetry event counts; subagent event figures; transcript record types.

## 3. What is kept out

| Never included | How |
|---|---|
| Message, tool argument and result text | Not copied to the report |
| File paths, project and folder names | Replaced by pseudonyms or counted |
| Session, request, message, account IDs | Used only to join, then dropped |
| Unknown field names that are not identifier-like | `<redacted>` or `<id>` |
| MCP and custom tool names | `mcp-tool`, `other-tool` |
| Credential files | Never opened |

The discovery script does read transcript text in memory, for one purpose beyond structure: it tests whether user
text contains an assignment-style ID such as `PL.00.02`, and reports only a count.

## 4. What the report does reveal

Activity dates and volumes, token totals, model and product versions, project count and sizes. If that is
sensitive, edit the report before sending it and say which fields you removed.

## 5. Limits

The filtering has not been tested by execution. Reading the report before sharing it is part of the procedure.
