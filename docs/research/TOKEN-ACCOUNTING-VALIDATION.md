# Token accounting validation report

**Result: not validated.** No real transcript, command output or telemetry has been examined, and the scripts have
not run. The table below is what documentation supports (see [token accounting](TOKEN-ACCOUNTING.md)).

## Classification

D = directly observable, R = reliably derivable, E = estimated, U = unavailable, ? = not established.

| Metric | Transcript | CLI `stream-json` | OpenTelemetry | Evidence |
|---|---|---|---|---|
| Input tokens | D (reliability ?) | D in result | D | Docs; reports for transcripts |
| Output tokens | ? (may be partial) | D in result; per message is a placeholder | D, may be estimated if cancelled | Docs and reports |
| Cache read, cache creation | D (reliability ?) | D in result | D | Docs |
| Model ID | D | D | D | Docs |
| Request ID | D (reported) | ? | D | Docs, reports |
| Tool duration | R from timestamps (includes waiting) | ? | D | Docs |
| Session duration | R | D for runs you start | R | Inferred |
| Context size per request | R | ? | R | Docs for the arithmetic |
| Context utilization | E unless the window is known | ? | E | Inferred |
| Compaction | ? | ? | D, token figures approximate | Docs |
| Parent and child agents | R (folders) | D (`parent_tool_use_id`) | D (`agent_id`) | Docs |
| Errors and retries | ? | D (`api_retry`) | D (`api_error`) | Docs |
| Tokens per tool, file or phase | E | E | E | Never measured |

## Open checks and where the answer will come from

| Question | Report field |
|---|---|
| Lines repeated per response? | discovery `tokens.responses_on_multiple_lines` |
| Streaming snapshots? | discovery `tokens.responses_with_differing_output_tokens` |
| Final figures missing? | discovery `tokens.responses_without_stop_reason` |
| Copies across files? | discovery `tokens.responses_seen_in_more_than_one_file` |
| Do transcript figures equal telemetry, request by request? | test `per_request[].match` |
| Requests absent from transcripts? | test `telemetry_requests_not_in_transcript_by_source` |
| Do the totals of all sources agree? | test `tokens` |
| Has the schema changed over time? | discovery `tokens.by_version`, `schema_sample.versions` |

## Decision rule, set in advance

- Transcript usage may be tiered `reported_final` for a version only if every matched request with a
  `stop_reason` is `equal` in the test.
- Any mismatch keeps transcript figures at `reported_partial` and records the direction and size.
- One short session cannot show that older versions behave the same. Those stay `reported_partial` unless checked.
