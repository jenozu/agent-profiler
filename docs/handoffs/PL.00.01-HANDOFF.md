# PL.00.01 handoff

Date: 2026-12-29. Branch: `planning/pl-00-01-foundation`. Base: `main` at `3f0e833b3cffda82d74854c6f4ad0e2406c5ffd1`
(documentation-only baseline created by this assignment; the repository was empty).

The final commit SHA is in the pull request, since a commit cannot contain its own hash.

## Done
Documents listed in the assignment, synthetic fixtures with expected results, safe ignore rules.

## Not done
- **Windows discovery** (PC not linked). Probe prepared but never run.
- Some official pages were read only in part or through a summarizing fetch.
- No real transcript was inspected, so record shapes are unverified.

## Key findings
1. Transcript format is officially internal and changes between versions.
2. Historical output tokens may be wrong or incomplete; totals need accuracy tiers.
3. Terminal transcripts are deleted after 30 days by default.
4. Desktop modes differ; Cowork, cloud and Chat must not be assumed profilable.
5. Master Harness can be read without changes, but its session ID is not the provider's.

## Checks run
- Fixture totals recomputed by a throwaway script and matched `expected.json`.
- SQL in DATA-MODEL executed against an empty SQLite database.
- Requirement, acceptance and relative-link references checked by script.
- Searched the tree for credential patterns; only the labelled fake fixture value exists.

No independent reviewer has checked these documents.

## Decisions needing the owner

| ID | Decision | Recommendation |
|---|---|---|
| OD-1 | Approve the stack (ADR-001 to 006) | Approve Python, SQLite, FastAPI, React; no Rust |
| OD-2 | Default stored content | Metadata only (ADR-007), redacted content opt-in per project |
| OD-3 | Keep old transcripts | Decide soon: raise `cleanupPeriodDays` or copy them somewhere private |
| OD-4 | How PL.00.02 reaches the PC | Link the PC to the session, or run the probe and share its output |
| OD-5 | One controlled session on the PC to check token accuracy | Approve; it uses a little plan allowance |
| OD-6 | Live hooks and OpenTelemetry later | Defer to IM.07 |
| OD-7 | Master Harness integration depth | L0 and L1 first; consider L2 after V2.0 is accepted |
| OD-8 | License and repository visibility | The repository is **public** and has no license. Confirm that is intended |

## Next assignment
PL.00.02, defined at the end of the [roadmap](../planning/IMPLEMENTATION-ROADMAP.md). Do not start it without
approval.
