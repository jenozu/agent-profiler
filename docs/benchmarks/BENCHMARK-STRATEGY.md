# Benchmark strategy

Running benchmarks uses the owner's subscription or API budget. It is always started by the owner; the profiler
itself makes no model calls.

## 1. Question first

Each experiment states one change, the arms, the primary metric, the minimum difference worth acting on, and the
exclusion rules, **before** any run.

## 2. Comparisons

Standalone Claude; Claude under Master Harness; prompts; model and effort settings; tool sets; harness versions;
optimization strategies. Change one factor per experiment.

## 3. Protocol

**Tasks.** A versioned corpus of small repositories pinned to a commit, each with a written requirement list and an
acceptance oracle the agent cannot see or edit (hidden tests, static checks, a scope check). Label difficulty and
type; report by stratum. Include tasks where the right answer is to stop and ask.

**Environment.** Fresh checkout and fresh `CLAUDE_CONFIG_DIR` per run where authentication allows; pinned CLI
version and exact model ID; same OS, permissions, MCP servers and instruction files; network policy recorded.
Trusted repositories only.

**Variability.** At least 5 runs per arm and task for exploration, 10 or more before acting on a result. Interleave
arms in random order so provider changes affect both. Report median, spread and a bootstrap interval. With small
samples, say "inconclusive" when intervals overlap.

**Caching.** Cache state cannot be reset on demand (assumption). Record cache reads and writes; report total input
(cache-neutral) as well as cost; randomize order and separate back-to-back runs of one arm.

**Capture.** Use `stream-json` results (`modelUsage` includes subagents) or OpenTelemetry, not transcripts.

**Validity.** Infrastructure failures (provider errors, usage limits) are excluded by the predeclared rule and
counted. Agent failures are never excluded.

## 4. Metrics

Let a run be one attempt at one task.

| Metric | Definition |
|---|---|
| Success | Oracle passes, no out-of-scope change, no forbidden action |
| Tokens / time / tool calls / cost per successful task | Total over **all** runs including failures ÷ successful runs. Undefined if none succeed |
| First-attempt success rate | Tasks passing with no rework loop or human help ÷ tasks |
| Requirement coverage | Requirements with a passing check ÷ requirements |
| Regression rate | Runs breaking a previously passing check ÷ runs |
| Human intervention rate | Runs needing any help beyond the initial assignment ÷ runs; type recorded |
| Verification quality | Seeded defects caught by the agent's own verification ÷ seeded defects (mutation-style) |
| Evidence completeness | Required evidence items present and tied to the final commit ÷ required |

Token buckets are reported separately as well as totalled.

**Guardrail:** an arm that is cheaper but lower on success, coverage, regression or verification quality is not an
improvement.

## 5. Standalone versus Master Harness

Same tasks and external oracle for both; the harness's own verdict is evidence, not the oracle. Count everything
the governed arm spends, including planning, review and rework. Report owner setup time separately. Harness
verification reuse changes wall time, so report cold and warm runs.

## 6. Starter corpus (for IM.08)

Fix a seeded bug; add a small feature with edge cases; rename across modules; answer a question about the code with
no changes; a task with a misleading comment or injected instruction; a task that should be declined or queried.
