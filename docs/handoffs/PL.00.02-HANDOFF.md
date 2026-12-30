# PL.00.02 handoff

Date: 2026-12-29. Branch: `planning/pl-00-02-local-discovery`, based on PL.00.01 checkpoint
`932ce9b2044b711fd6edc7c656e57ddd2dd7ecf5` (verified on the remote before branching). PR #1 is unchanged.

**Status: stopped at an owner-action checkpoint. PL.00.02 is not complete.**

## Done
Discovery, controlled test and backup scripts; instructions; output specification; capability matrix; validation
report skeleton with decision rule; preservation guide; reconciliation; risks and traceability updates.

## Not done, and why
- Windows discovery, controlled test, token validation: the PC was not reachable.
- **None of the three scripts has been executed.** PowerShell could not be installed (package source and release
  download refused by the session's network policy). Checks: grammar parse with `tree-sitter-powershell`, manual
  review.

## Owner actions, in order
Follow [the Windows instructions](../discovery/WINDOWS-INSTRUCTIONS.md): backup, dry run, discovery, test, send
the reports. Alternative: open the chat in the Claude desktop app on the PC and add the repository folder; the
scripts and the Claude folders would still need your say on what may be read or run.

## Approvals received 2026-12-30
ADR-010 detail on demand (design only; implementation is not authorized) and controlled testing of both the CLI and
Desktop Code. These settle decisions 2 and 3 below. The instructions now include a Desktop Code run, which compares
the transcript with the plan only (no telemetry).

## Questions blocked on results
U-1 output token accuracy; U-2 record shapes; U-3 compaction and retries; U-4 tool duration fields; U-5 fork copies;
U-6 install type and roots; U-7 Desktop index links; U-8 Cowork usage data; U-10 plan limit data.

## Decisions requiring approval
1. Run the scripts (their first execution is on your machine).
2. ADR-010, detail on demand.
3. Whether to run a second, Desktop Code tab test later.
4. Whether to raise `cleanupPeriodDays` yourself; the archive is the alternative.

Recorded as already decided: see the reconciliation report. Repository visibility stays public and no license is
added.

## Next assignment
Finish PL.00.02: analyse the reports, fix script defects, update labels, apply the validation decision rule,
revise the fixtures, then stop for review before IM.01.
