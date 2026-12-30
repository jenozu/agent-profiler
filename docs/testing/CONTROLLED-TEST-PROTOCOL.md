# Controlled test session protocol

Owner approval: one short session (PL.00.02, section 1). Script: `scripts/Invoke-ControlledTest.ps1`.
**Never executed.**

## Setup

- New folder under the temp directory with synthetic `seed.txt` and `expected.txt`.
- One `claude -p` run with a fixed prompt, model `sonnet` (the exact ID is recorded), `--output-format
  stream-json`, a chosen session ID, no MCP servers, no web tools, and only the listed commands pre-approved.
- User settings are not loaded. A run-only settings file sets a very long transcript retention so that startup
  cleanup does not delete history. A transcript archive must exist first.
- Telemetry variables are set for that process only and sent to `localhost`. Content logging stays off.
- Budget cap: `--max-budget-usd 1.00` (a client-side estimate, not a bill).

## Expected operations

| # | Operation | Expected count |
|---|---|---|
| 1, 2 | Read `seed.txt` twice (main agent) | 2 |
| 3 | `echo AGENT-PROFILER-TEST` | 1 |
| 4 | Create `result.txt` | 1 |
| 5 | `git diff --no-index expected.txt result.txt` | 1 |
| 6 | One subagent reads `seed.txt` | 1 spawn, 1 read |
| 7 | Final sentence | n/a |

A model may not follow the steps exactly. Compare the three records of **what happened** with each other first,
and with the plan second.

## Comparison

1. Operations: transcript, CLI stream and telemetry `tool_result`.
2. Tokens per request: transcript against telemetry.
3. Totals: transcript (naive and de-duplicated), stream messages, result `usage` and `modelUsage`, telemetry
   requests and token metric.
4. Subagent: present in the transcript folder, the stream and telemetry, and counted once.

Result `usage` is expected to exclude the subagent while `modelUsage` includes it (documented).

## Desktop Code variant (approved 2026-12-30)

The same prompt, sent by hand in a local Desktop Code session on a synthetic folder; see the
[instructions](../discovery/WINDOWS-INSTRUCTIONS.md). It is analysed with the discovery script on that folder's
transcripts. User settings, instructions and connectors are loaded as usual, so token totals are not comparable
with the CLI run. There is no telemetry, so it checks completeness and record shape, not token accuracy.

## Limitations

- The script covers the CLI in non-interactive mode only; Desktop Code uses the variant above. Neither covers
  Cowork or interactive CLI use.
- Too short to trigger compaction or retries; those remain unvalidated.
- Writes a transcript under `.claude\projects`; Claude Code may also record the test folder in its own state.
  Delete the run folder afterwards if you wish.
- On versions where a flag is missing or changed, the run can fail; `raw\stderr.txt` says why.
