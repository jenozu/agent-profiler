# Master Harness V2 integration

Read-only review of `jenozu/master-harness-v2`, branch `build/v2`, commit
`ce4741de93964818259e74bcf9514fa051587041` (2026-12-29). Nothing was changed, run or pushed there. Its state file
says it is awaiting owner acceptance (draft PR #1); this design asks for no change to V2.0.

## 1. What exists (observed in code)

| Concept | Where |
|---|---|
| Task IDs, types, states | `.harness/plan.json`, `tasks` table, `harness/state.py` |
| Claims with `claimed_at`, `agent_id`, `session_id`, `generation`, `worktree`, `adapter` | `claims` table |
| Event log, hash chained and append only | `events` table |
| Immutable command runs, verifications, release checks | `runs`, `verifications`, `release_checks` |
| Incremental verification metrics | events `verification_metrics`, `evidence_reused` |
| Provider adapters | `manual`, `mock`, `process` |
| Export | `harness export` (`export_version: 1`, marked non-authoritative); `harness metrics`, `status --json` |
| Database version | SQLite `PRAGMA user_version` |

It records no token or cost figures, by design (its spec forbids invented ones). The two tools complement each other.

## 2. Gaps that matter

1. **The harness `session_id` is its own random ID, not the Claude Code session ID.** The process adapter's Claude
   preset asks for text output, so the provider ID is not captured.
2. `harness export` includes live claims but not claim history, event timestamps or verification records.
3. Real provider CLIs have not been run through the process adapter (stated in its limitations).

## 3. Contracts

| Level | Input | Needs harness change | Use |
|---|---|---|---|
| L0 | `harness export --output` / `metrics --json` | No | Task list, states, verification totals |
| L1 | `.harness/state.db`, opened read-only, pinned to known `user_version` (3 observed) | No | Claim windows, verifications, events |
| L2 | A small link file, proposed below | Yes, later, optional | Exact session-to-task mapping |

The harness location of `state.db` and safe concurrent read behaviour (WAL) must be confirmed in IM.10. The
profiler never writes to `.harness/`, never runs `trust`, approvals or `start`, and never touches owner keys. An
unknown `user_version` disables L1 with a message.

Proposed L2 record, `agent-profiler.link/1`, for a future harness version or a hook:

```json
{"contract": "agent-profiler.link/1", "project_id": "example", "task_id": "API", "generation": 1,
 "harness_session_id": "<hex>", "provider": "claude", "provider_session_id": "<uuid>",
 "started_at": "2026-01-01T10:00:00Z", "ended_at": null}
```

Possible producers: the adapter passing `--session-id <uuid>` (the flag exists in Claude Code 2.1.358) and logging
it; or a passive hook that records `session_id` with `HARNESS_SESSION_ID` (assumes hooks inherit that variable,
unverified).

## 4. Correlation without changes

Match a provider session to a claim when the recorded `cwd` is inside the claim's `worktree` and its activity
falls between that claim's start and the next claim or completion. Confidence `high` for a unique match, else
`ambiguous` and no per-task totals. A shared checkout, manual sessions elsewhere, or reused worktrees can defeat
this; the user can link by hand.

## 5. Mapping

| Harness | Profiler use |
|---|---|
| Task state `ACCEPTED`/`COMPLETED`, verification verdict | Outcome label |
| `claims.role` reviewer | Independent verification, protected |
| Tier 4, release gates, approvals | Protected operations |
| `evidence_reused`, `verification_metrics` | Verification cost and reuse |
| Attempts, generations | Retry and first-attempt measures |
| Approvals, recovery events | Human intervention |

## 6. Benchmarking

`benchmarks/incremental.py` measures wall time of selective versus full verification on a synthetic project. It is
a useful precedent (measured, with no token claims) but not an agent benchmark. See the benchmark strategy for
comparing standalone and governed Claude.
