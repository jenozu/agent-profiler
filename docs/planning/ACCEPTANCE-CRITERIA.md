# Acceptance criteria

## PL.00.01 (this assignment)

| ID | Criterion | State at publication |
|---|---|---|
| AC-P.1 | All listed documents exist | Met |
| AC-P.2 | Findings are labelled by evidence level and sourced | Met |
| AC-P.3 | Windows discovery performed | **Not met**: PC not reachable; probe prepared, untested |
| AC-P.4 | No application code; no raw or private data | Met |
| AC-P.5 | Branch pushed, pull request open, not merged | See handoff |

## PL.00.02

| ID | Criterion | State |
|---|---|---|
| AC-D.1 | Discovery script and instructions published | Met |
| AC-D.2 | Script dry run matches the expected values on Windows | **Open** (owner) |
| AC-D.3 | Discovery report from the owner's PC analysed | **Open** |
| AC-D.4 | Controlled test run and compared | **Open** |
| AC-D.5 | Transcripts archived and verified | **Open** (owner) |
| AC-D.6 | No claim of completion without results; no production code; no raw data | Met |

## Every implementation assignment

| ID | Criterion |
|---|---|
| AC-G.1 | Test run with outbound network blocked passes; no model or cloud dependency |
| AC-G.2 | No code path executes, evaluates or replays transcript content (test plus review) |
| AC-G.3 | Secret scan and forbidden-file check pass in CI |
| AC-G.4 | Nothing modifies provider files, settings or agent behaviour without an explicit owner action |
| AC-G.5 | All tests pass with no Master Harness present |

## Per assignment

| ID | Criterion |
|---|---|
| AC-01.1 | CI green on Windows and Linux |
| AC-01.2 | A test adapter feeds the core with no core change; migrations apply from empty and from the previous version |
| AC-01.3 | Seeded fake secrets never appear in the database, logs or exports |
| AC-01.4 | Sensitive-path content is not stored in either mode; paths are tokenised |
| AC-02.1 | Discovery finds all fixture sessions under default and overridden roots |
| AC-02.2 | Manual import of one file and of a directory works |
| AC-02.3 | Appending lines imports only the new ones; a partial last line is picked up later |
| AC-02.4 | Re-import and duplicated files add no events |
| AC-02.5 | Project comes from recorded `cwd`, not the directory name |
| AC-02.6 | Fixture session with a subagent rebuilds the tree and order |
| AC-02.7 | Malformed, oversized and truncated lines are reported and do not stop the import |
| AC-02.8 | Unknown record types and fields are counted, not fatal |
| AC-03.1 | Four token buckets match `expected.json` for every fixture |
| AC-03.2 | Model, session and project totals equal the sum of ledger rows |
| AC-03.3 | Context series and explicit or inferred compactions are distinguished |
| AC-03.4 | Every output shows accuracy; estimates never enter measured totals |
| AC-03.5 | Cost uses a versioned table with per-model cache rates; unknown model gives "unknown", not zero |
| AC-03.6 | Repeated lines, streaming snapshots, fork copies and subagents are not double counted; on a captured real run the difference from the result totals is reported and explained |
| AC-04.1 | Timeline order matches fixtures |
| AC-04.2 | Counts match; duration source shown |
| AC-04.3 | Reads, writes and commands match fixtures |
| AC-04.4 | Category rules give expected labels; unknowns are `unclassified` |
| AC-04.5 | Retry chains match fixtures |
| AC-04.6 | CLI documented; export validates against its schema and passes the secret test |
| AC-04.7 | Deleting a project removes all its rows; provider files unchanged |
| AC-05.1 | Each enabled detector has positive and negative fixtures; high-confidence precision at least 0.8 on the labelled set |
| AC-05.2 | Every finding says "potential" and lists evidence |
| AC-05.3 | Zero protected operations reported as waste |
| AC-06.1 | MVP views work offline against fixtures |
| AC-06.2 | Tests show rejection of missing token, wrong Host, foreign Origin and non-loopback access; script text in a transcript renders as text |
| AC-08.1 | Per-success metrics include failed runs' consumption |
| AC-08.2 | Quality metrics computed from an external oracle |
| AC-08.3 | Two arms compare with one declared difference |
| AC-08.4 | Manifest records model, versions, commit, order, cache figures and exclusions |
| AC-09.1 | No recommendation without evidence, risk and a verification method |
| AC-10.1 | Integration reads only; `.harness/` is byte-identical afterwards; unknown versions are refused |
| AC-10.2 | Per-task totals appear only for unambiguous links |
| AC-12.1 | Clean-machine install works on each claimed OS |
