# Risk register

L = likelihood, I = impact (H, M, L). Judgements, not measurements.

| ID | Risk | L | I | Mitigation |
|---|---|---|---|---|
| R-01 | Transcript format changes without notice (documented as internal) | H | H | Tolerant versioned adapter, unknown-record counter, fixtures per version, documented sources for live capture |
| R-02 | Historical output tokens incomplete, so totals read low | H | H | Accuracy tiers, partial share shown, reconciliation in IM.03 |
| R-03 | History deleted before it is profiled (30-day default) | H | M | Tell the owner now; early import; owner may raise retention |
| R-04 | Secrets or proprietary code leak through database or export | M | H | Metadata default, redaction, keyed hashes, export preview |
| R-05 | Malicious transcript content attacks the dashboard | M | H | Text-only rendering, CSP, parser limits, tests |
| R-06 | Desktop modes expose less than assumed | M | M | Per-surface capabilities; PL.00.02 before promises |
| R-07 | MSIX redirection hides or splits data | M | M | Probe both roots; show resolved paths |
| R-08 | Findings mistaken for proven waste, leading to weaker verification | M | H | "Potential" labels, protected operations, success guardrail |
| R-09 | Benchmarks underpowered or confounded | H | M | Predeclared protocol, repetitions, "inconclusive" allowed |
| R-10 | Benchmarking consumes plan limits or money | M | M | Owner-started, run counts shown before start |
| R-11 | Harness schema changes break integration | M | L | Pin `user_version`, refuse unknown, prefer export |
| R-12 | Prices and multipliers go stale | H | L | Versioned editable table; tokens are primary |
| R-13 | Scope too large for one developer | M | M | MVP boundary, bounded assignments |
| R-14 | Research from partial page reads is wrong in detail | M | M | Re-verify when building each adapter |
| R-15 | Collecting data conflicts with employer or client rules on their code | L | H | Local only, per-project exclusion, owner's responsibility to check |
| R-16 | PL.00.02 scripts have never run and may fail or misreport | H | M | Synthetic dry run with expected values, `-WhatIf`, `-AnalyzeOnly`, read reports before trusting |
| R-17 | History keeps expiring until the backup is run (adds to R-03) | H | M | Backup is the first owner action |
| R-18 | The archive concentrates sensitive data in one place | M | H | Local only, refuses synced and git folders, disk encryption |
| R-19 | A test run triggers startup cleanup of old transcripts | L | H | Archive required first; long retention for that run |
| R-20 | A sanitized report still carries something sensitive | L | M | Allow-list output, owner reads it before sending |
| R-21 | One short CLI session is taken as validating all versions and surfaces | M | H | Decision rule limits what it proves |
