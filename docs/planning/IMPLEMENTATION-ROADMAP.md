# Implementation roadmap

Each assignment is bounded, ends in a pull request, and **starts only after owner approval**. Criteria are in
[acceptance criteria](ACCEPTANCE-CRITERIA.md). No dates or effort estimates are given.

| ID | Assignment | Depends on | Delivers | Independent check |
|---|---|---|---|---|
| PL.00.02 | Windows discovery and format verification (read-only) | PL.00.01 approval | Run probe on the PC; update research docs; correct fixtures; resolve U-1, U-2, U-6 | Owner can re-run the probe and match the numbers |
| IM.01 | Foundation | PL.00.02 | Package, CI (Windows, Linux), schema and migrations, privacy primitives | Unit tests, secret-scan gate |
| IM.02 | Claude Code transcript adapter | IM.01 | Discover, import, incremental, dedup, lineage, issues | Fixture tests; rerun is a no-op |
| IM.03 | Token ledger | IM.02 | Ledger, tiers, cost, context | Fixture totals; reconciliation against a captured run |
| IM.04 | Analytics CLI and exports | IM.03 | Timeline, tools, files, commands, export, purge | Golden outputs |
| IM.05 | Detectors D01 to D06, D08 | IM.04 | Findings with evidence | Labelled set, protected cases |
| IM.06 | Local API and MVP dashboard | IM.04 | Core views | API security tests; browser tests |
| **MVP** | IM.01 to IM.06 | | | |
| IM.07 | Opt-in live sources | IM.06 | Passive hook, local OTLP receiver | Cross-source agreement |
| IM.08 | Benchmark runner | IM.03, IM.07 | Protocol, corpus, comparison view | Reproducible pilot |
| IM.09 | Recommendations | IM.05, IM.08 | Rules and lifecycle | Each links to evidence and a test |
| IM.10 | Master Harness integration | IM.04; harness V2.0 accepted | L0, L1 readers; L2 proposal | Harness files unchanged |
| IM.11 | Codex adapter | IM.04 | Second provider | Core unchanged except capability data |
| IM.12 | Packaging and macOS | MVP | Installer, macOS CI | Clean-machine install |

Claude Desktop-specific ingestion (session index, Cowork) joins IM.02 only if PL.00.02 shows a usable format;
otherwise it becomes its own assignment.

## Recommended next assignment: PL.00.02

Run from a session that can reach the Windows PC.

1. Run the probe in `docs/research/LOCAL-ENVIRONMENT-FINDINGS.md` (review it first).
2. Inspect field names of a few transcripts and Desktop index files; no content leaves the PC.
3. With explicit owner consent, run one short throwaway session with `--output-format stream-json` and compare its
   totals with its transcript.
4. Replace assumed fixture shapes with verified synthetic ones; update labels from R or A to O.
5. Stop for review.
