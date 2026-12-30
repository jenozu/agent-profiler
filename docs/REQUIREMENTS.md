# Requirements and traceability

Source: assignment PL.00.01. `Phase` refers to [the roadmap](planning/IMPLEMENTATION-ROADMAP.md); `AC` to
[acceptance criteria](planning/ACCEPTANCE-CRITERIA.md). "Must" is required for the first usable release (MVP,
IM.01 to IM.06); "Later" follows it.

## Ingestion

| ID | Requirement | Priority | Design | Phase | AC |
|---|---|---|---|---|---|
| ING-01 | Discover sessions automatically | Must | ARCHITECTURE §3 | IM.02 | AC-02.1 |
| ING-02 | Import a file or directory by hand | Must | ARCHITECTURE §3 | IM.02 | AC-02.2 |
| ING-03 | Ingest incrementally | Must | DATA-MODEL §3 | IM.02 | AC-02.3 |
| ING-04 | Detect duplicate files and records | Must | DATA-MODEL §3 | IM.02 | AC-02.4 |
| ING-05 | Identify the project of a session | Must | NORMALIZED-EVENT-SCHEMA §4 | IM.02 | AC-02.5 |
| ING-06 | Reconstruct sessions | Must | NORMALIZED-EVENT-SCHEMA §2 | IM.02 | AC-02.6 |
| ING-07 | Link parent and child agents | Must | NORMALIZED-EVENT-SCHEMA §4 | IM.02 | AC-02.6 |
| ING-08 | Tolerate incomplete and malformed records | Must | SECURITY-AND-PRIVACY §3 | IM.02 | AC-02.7 |
| ING-09 | Handle schema versions | Must | ARCHITECTURE §3 | IM.02 | AC-02.8 |

## Profiling

| ID | Requirement | Priority | Design | Phase | AC |
|---|---|---|---|---|---|
| PRO-01 | Chronological timeline | Must | DASHBOARD §4 | IM.04 | AC-04.1 |
| PRO-02 | Tool invocation counts and durations, with duration provenance | Must | NORMALIZED-EVENT-SCHEMA §3 | IM.04 | AC-04.2 |
| PRO-03 | File reads and writes | Must | DATA-MODEL §2 | IM.04 | AC-04.3 |
| PRO-04 | Terminal commands | Must | DATA-MODEL §2 | IM.04 | AC-04.3 |
| PRO-05 | Exploration, search and documentation retrieval | Must | NORMALIZED-EVENT-SCHEMA §5 | IM.04 | AC-04.4 |
| PRO-06 | Testing and verification activity | Must | NORMALIZED-EVENT-SCHEMA §5 | IM.04 | AC-04.4 |
| PRO-07 | Error and retry sequences | Must | NORMALIZED-EVENT-SCHEMA §3 | IM.04 | AC-04.5 |
| PRO-08 | Planning, implementation and reporting phases where observable | Later | NORMALIZED-EVENT-SCHEMA §5 | IM.04 | AC-04.4 |

## Token and cost accounting

| ID | Requirement | Priority | Design | Phase | AC |
|---|---|---|---|---|---|
| TOK-01 | Input, output, cache-read and cache-creation tokens | Must | TOKEN-ACCOUNTING §2 | IM.03 | AC-03.1 |
| TOK-02 | Totals by model, session and project | Must | TOKEN-ACCOUNTING §5 | IM.03 | AC-03.2 |
| TOK-03 | Per-task totals only where attributable | Later | MASTER-HARNESS-INTEGRATION §4 | IM.10 | AC-10.2 |
| TOK-04 | Context compaction and utilization | Must | TOKEN-ACCOUNTING §6 | IM.03 | AC-03.3 |
| TOK-05 | Separate reported, partial, derived and estimated figures | Must | TOKEN-ACCOUNTING §3 | IM.03 | AC-03.4 |
| TOK-06 | Cost estimation with a versioned price table | Must | TOKEN-ACCOUNTING §7 | IM.03 | AC-03.5 |
| TOK-07 | No double counting (repeats, streaming, retries, forks, subagents) | Must | TOKEN-ACCOUNTING §4 | IM.03 | AC-03.6 |
| TOK-08 | Never present estimated per-operation attribution as measured | Must | TOKEN-ACCOUNTING §8 | IM.03 | AC-03.4 |

## Inefficiency detection and recommendations

| ID | Requirement | Priority | Design | Phase | AC |
|---|---|---|---|---|---|
| INE-01 | Detect the candidate patterns listed in the assignment | Must (core six), Later (rest) | INEFFICIENCY-DETECTION §2 | IM.05 | AC-05.1 |
| INE-02 | Label findings "potential" until evidence shows otherwise | Must | INEFFICIENCY-DETECTION §1 | IM.05 | AC-05.2 |
| INE-03 | Never classify verification, security or required gates as waste by repetition | Must | INEFFICIENCY-DETECTION §3 | IM.05 | AC-05.3 |
| REC-01 | Evidence-linked recommendations for prompts, context, navigation, retrieval, decomposition, tools, verification, model routing, deterministic processing | Later | INEFFICIENCY-DETECTION §5 | IM.09 | AC-09.1 |
| REC-02 | Observational and advisory only | Must | ARCHITECTURE §1 | all | AC-G.4 |

## Benchmarking

| ID | Requirement | Priority | Design | Phase | AC |
|---|---|---|---|---|---|
| BEN-01 | Tokens, time, tool calls and cost per successful task | Later | BENCHMARK-STRATEGY §4 | IM.08 | AC-08.1 |
| BEN-02 | First-attempt success, coverage, regression and intervention rates | Later | BENCHMARK-STRATEGY §4 | IM.08 | AC-08.2 |
| BEN-03 | Verification quality and evidence completeness | Later | BENCHMARK-STRATEGY §4 | IM.08 | AC-08.2 |
| BEN-04 | Compare standalone, harness, prompts, models, tools, versions, strategies | Later | BENCHMARK-STRATEGY §2 | IM.08 | AC-08.3 |
| BEN-05 | Repeatable protocol accounting for variability, difficulty, caching, environment | Later | BENCHMARK-STRATEGY §3 | IM.08 | AC-08.4 |

## Architecture, security, integration, interface

| ID | Requirement | Priority | Design | Phase | AC |
|---|---|---|---|---|---|
| ARC-01 | Local-first; no LLM calls, paid services, cloud database or external telemetry | Must | ARCHITECTURE §1 | all | AC-G.1 |
| ARC-02 | Windows first, portable to Linux and macOS | Must | ARCHITECTURE §7 | IM.01, IM.12 | AC-01.1, AC-12.1 |
| ARC-03 | Provider adapters and provider-independent schema | Must | ARCHITECTURE §3 | IM.01 | AC-01.2 |
| ARC-04 | Documented CLI and versioned exports | Must | ARCHITECTURE §5 | IM.04 | AC-04.6 |
| SEC-01 | Local-only processing | Must | SECURITY-AND-PRIVACY §1 | all | AC-G.1 |
| SEC-02 | Secret detection and redaction | Must | SECURITY-AND-PRIVACY §4 | IM.01 | AC-01.3 |
| SEC-03 | Sensitive path and source-code protection | Must | SECURITY-AND-PRIVACY §4 | IM.01 | AC-01.4 |
| SEC-04 | Safe exports | Must | SECURITY-AND-PRIVACY §6 | IM.04 | AC-04.6 |
| SEC-05 | Retention and deletion controls | Must | SECURITY-AND-PRIVACY §7 | IM.04 | AC-04.7 |
| SEC-06 | Transcript content is untrusted data; never execute it | Must | SECURITY-AND-PRIVACY §3 | all | AC-G.2 |
| SEC-07 | Restricted local API | Must | SECURITY-AND-PRIVACY §5 | IM.06 | AC-06.2 |
| SEC-08 | Keep raw data, databases, logs and credentials out of git | Must | SECURITY-AND-PRIVACY §8 | all | AC-G.3 |
| INT-01 | Optional Master Harness integration via versioned contracts | Later | MASTER-HARNESS-INTEGRATION | IM.10 | AC-10.1 |
| INT-02 | Usable without Master Harness | Must | ARCHITECTURE §1 | all | AC-G.5 |
| UI-01 | Dashboard with the fourteen views listed in the assignment | Must (core), Later (rest) | DASHBOARD-SPECIFICATION | IM.06, IM.08, IM.09 | AC-06.1 |

## PL.00.02

| ID | Requirement | Artifact | State |
|---|---|---|---|
| DIS-01 | Read-only PowerShell discovery | `scripts/Discover-ClaudeData.ps1` | Written, not run |
| DIS-02 | Run instructions and safe return of results | discovery/WINDOWS-INSTRUCTIONS.md | Done |
| DIS-03 | Sanitized output specification | discovery/OUTPUT-SPECIFICATION.md | Proposed |
| DIS-04 | Local findings | research/LOCAL-ENVIRONMENT-FINDINGS.md | **Blocked** |
| DIS-05 | Historical record capability matrix | research/HISTORICAL-RECORD-CAPABILITY-MATRIX.md | Partly, unverified |
| VAL-01 | Token accounting validation | research/TOKEN-ACCOUNTING-VALIDATION.md | **Blocked** |
| VAL-02 | Controlled test protocol | testing/CONTROLLED-TEST-PROTOCOL.md, `scripts/Invoke-ControlledTest.ps1` | Written, not run |
| VAL-03 | Controlled test results | testing/CONTROLLED-TEST-RESULTS.md | **Not executed** |
| PRE-01 | Non-destructive preservation | operations/TRANSCRIPT-PRESERVATION.md, `scripts/Backup-ClaudeTranscripts.ps1` | Written, not run |
| REC-03 | Architecture reconciliation | architecture/PL.00.02-RECONCILIATION.md | Without local data |
| PRI-01 | Investigate optional local detailed analysis | reconciliation ADR-010 | Proposed |

## Research topics

| Topic | Where answered |
|---|---|
| Claude Code JSONL, verbose transcript, hooks, CLI output, session IDs, subagents | research/CLAUDE-CODE-DISCOVERY.md |
| Claude Desktop storage and modes | research/CLAUDE-DESKTOP-DISCOVERY.md |
| OpenTelemetry, request metadata, tool calls, OS differences, Codex | research/PROVIDER-CAPABILITY-MATRIX.md |
| Tokens, context, compaction, subscription versus API | research/TOKEN-ACCOUNTING.md |
| This environment and the Windows machine | research/LOCAL-ENVIRONMENT-FINDINGS.md |
