# Dashboard specification

Planning only; nothing is implemented.

## 1. Rules for every view

- Global filters: date range, project, provider and surface, model.
- Every number shows its accuracy tier (solid: reported; hatched or `~`: partial or estimated) and has a
  "how computed" note.
- Missing data reads "not available", never 0.
- Money is labelled "API list-price equivalent" with the price table version.
- Keyboard accessible; colour is never the only signal.

## 2. Navigation

```
+----------------+--------------------------------------------------+
| Overview       |  [date] [project] [provider] [model]             |
| Projects       |                                                  |
| Sessions       |                 view content                     |
| Analysis   >   |                                                  |
| Benchmarks     |                                                  |
| Recommendations|                                                  |
| Data           |                                                  |
| Privacy        |                                                  |
+----------------+--------------------------------------------------+
```
Analysis holds: tokens, tools, files, redundancy, context.

## 3. Metric definitions

| Metric | Definition |
|---|---|
| Total input | input + cache writes + cache reads, per unique response |
| Output | output tokens per unique response; share that is partial shown beside it |
| Cache read share | cache reads ÷ total input |
| Wall time | last minus first event, includes waiting for the user |
| Active time | sum of gaps between events shorter than 5 minutes (configurable), `derived` |
| Tool calls | unique `tool_use_id`s |
| Tool error rate | error results ÷ calls with a known outcome |
| Retry count | calls in a retry chain beyond the first |
| Repeat read rate | unchanged repeat reads ÷ all reads |
| Peak context | largest total input of one request |
| Compactions | explicit count; inferred count shown separately |

## 4. Views

**Overview**
```
[sessions] [total input] [output] [cache read share] [est. cost]
[ tokens per day, stacked by bucket ........................... ]
[ top projects ........ ] [ top potential findings ........... ]
[ data health: unknown records, partial usage share, last scan  ]
```
**Project explorer:** table of projects (sessions, tokens, cost, last active); detail with trend, models, hottest
files, recurring findings.

**Session explorer:** filterable table (start, project, surface, model, duration, tokens, calls, errors,
completeness); row opens detail with the agent tree.

**Execution timeline**
```
agent lanes   |--plan--|  read read search  edit  test(x)  edit test(ok)  report
subagent A              |  search read read  |
context size  __/‾‾‾‾/‾‾‾‾‾‾\__ (compaction)
[selected event: tool, arguments (redacted), duration + source, outcome, request usage]
```
**Token consumption:** by model, agent, session, bucket; per-request series; accuracy breakdown; cross-check
differences between sources.

**Tool analytics:** calls, total and p50/p95 duration (by duration source), error rate, result bytes.

**File access:** tree with reads, writes, repeat reads, bytes returned; drill to events.

**Redundancy:** findings by detector with confidence, evidence and legitimate explanations; separate tab for
required or justified repetition; dismiss with reason.

**Context utilization:** per-request context against window; growth contributors by result size (`estimated`);
compaction events.

**Session comparison:** two to four sessions aligned on the metrics above, with a warning when task, model,
repository state or surface differ.

**Benchmarking:** task list; arm comparison with success rate first, then per-success distributions (dots and
interval, not only means); run validity and exclusions.

**Recommendations:** cards with evidence, risk, how to test, status.

**Import and data management:** discovered roots, per-source status, issues, rescan, manual import, storage size,
delete.

**Privacy and configuration:** content mode per project, patterns, retention, data directory, price table,
detector thresholds, export preview. Enabling hooks or telemetry shows the exact change and is done by the user.

## 5. Delivery

MVP (IM.06): overview, sessions, timeline, tokens, tools, files, data management, privacy. Later: projects detail,
redundancy (IM.06 if IM.05 is done), context, comparison, benchmarking, recommendations.
