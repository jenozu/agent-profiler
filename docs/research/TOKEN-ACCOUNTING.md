# Token accounting

Labels and source IDs: [capability matrix](PROVIDER-CAPABILITY-MATRIX.md).

## 1. The central finding

**Historical transcripts cannot be assumed to give exact token totals.** Summing every line over-counts, because
one response spans several lines that repeat its usage (R S11, S12). Keeping the first line under-counts, because
it can be a partial streaming snapshot (R S12). Sometimes the final figure is never written (R S11, S13).
Officially, the per-step `output_tokens` in the SDK message stream is a placeholder, with the real count only in
the result message (V S6). Whether the same applies to the owner's transcripts is open (U-1).

So every figure carries an accuracy tier, and totals show their worst tier.

## 2. Usage fields (V S9)

| Field | Meaning |
|---|---|
| `input_tokens` | Input after the last cache breakpoint (not read from or written to cache) |
| `cache_creation_input_tokens` | Written to cache; splits into 5-minute and 1-hour entries |
| `cache_read_input_tokens` | Read from cache |
| `output_tokens` | Generated output |

`total_input = input + cache_creation + cache_read`. Showing `input_tokens` alone badly understates input.
Other providers define these differently; adapters convert to these disjoint buckets and record how.

## 3. Accuracy tiers

| Tier | Meaning | Example |
|---|---|---|
| `reported_final` | Provider figure known to be complete | OTel `api_request` on a successful request; `modelUsage` in a result |
| `reported_partial` | Provider figure that may be a snapshot | Transcript response with no `stop_reason` |
| `derived` | Deterministic arithmetic over reported figures | Session total; cache hit share |
| `estimated` | Heuristic | Tokens of a tool result from its byte length |

Transcript figures with a `stop_reason` are provisionally `reported_final`; IM.03 must validate that against OTel
or `stream-json` before the tier is trusted.

## 4. Preventing double counting

1. **One API response is one ledger row.** Key: (provider, `message.id`, `requestId`). If an ID is missing, fall
   back to the record UUID and mark the row.
2. **Choose the row value** from the record with a non-null `stop_reason`; else the largest `output_tokens`, tier
   `reported_partial`. Never add the lines of one response together.
3. **Across files:** the key is global, so forked or resumed copies and `.orphaned`/`.superseded` files count
   once. Attribute to the earliest session that holds it.
4. **Parent and child:** totals are sums of ledger rows only. A subtree total is derived at query time. Never add
   a result-level total to per-request rows.
5. **Not additive:** OTel `subagent_completed.total_tokens` is the footprint of the subagent's final request, not
   its run (V S3). Store it as context size, never add it.
6. **Cumulative results:** resumed sessions report the whole session's spend (V S6). Use the latest, never the sum.
7. **Retries:** a retried request with its own request ID and billed usage is real consumption; show it as retry
   overhead. A repeated *record* of one request is not.
8. **Multiple sources:** one source wins per row, in order OTel, stream result, transcript. Keep the others as
   cross-checks and report disagreement.
9. **Usage that appears in no transcript** (auxiliary requests such as title generation or classifiers) means a
   transcript total is a lower bound (A).

## 5. Aggregation

By request, agent, session, project, model and time range. Per task only when a task link exists (a benchmark run,
or a Master Harness correlation); otherwise the field is empty.

## 6. Context window and compaction

- Context size at a request = `total_input`. Utilization = that divided by the model's window, taken from hooks
  (`context_window`, V S4) or a versioned model table; otherwise unknown.
- OTel `compaction` gives trigger, success, duration and **approximate** `pre_tokens`/`post_tokens` (V S3).
- From transcripts, a sharp drop in context size is only an inferred compaction (`estimated`) unless an explicit
  record is found (U-3).

## 7. Cost

- `cost = Σ tokens × rate` per model, from a versioned, user-editable price table. Store the table version with
  each result. No rates are hard-coded here.
- Multipliers over base input: 5-minute write 1.25×, 1-hour write 2×; reads 0.1× by default but lower on some
  current models, for example 0.05× on Sonnet 5.6 and Opus 5.6 and 0.025× on Fable 5.2 (V S9). A single read
  multiplier would be wrong.
- Modifiers such as data-residency pricing and per-request fees exist (V S6); unsupported ones are flagged.
- Providers' own `cost_usd` and `total_cost_usd` are client-side estimates (V S3, S6). Show them beside ours.

### Subscription versus API
On Pro, Max and Ultra the dollar figure is not the bill (V S7). Label it **"API list-price equivalent"**. Plan
limits (5-hour and weekly windows) are a separate quantity that tokens cannot be converted into (A). The plan
breakdown in `/usage` covers local history on one machine only (V S7). The profiler reports limit data only if a
documented local source provides it. **Open question U-10:** which local source, if any, records plan-limit use?

## 8. Per-operation attribution

A provider reports usage per request, not per tool call, file or phase. Any split is `estimated`, is shown in a
separate column with its method (for example bytes ÷ 4), and is **never** summed into measured totals. Allowed
exact statement: "this request followed these tool results". Not allowed: "this Read cost 12,400 tokens".

## 9. Codex (R S15, S16)

Rollout files carry cumulative and per-turn token counters. The adapter must take differences or last-turn values,
never sum cumulative ones, and must handle cached input being part of input (to be verified in IM.11).
