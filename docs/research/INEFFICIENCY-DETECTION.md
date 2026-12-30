# Inefficiency detection and recommendations

## 1. Rules

- Every finding is **potential** until a controlled comparison shows the operation could be removed with no loss.
- A finding lists its evidence (event references), what would explain it legitimately, and a confidence.
- Detectors are deterministic. No LLM calls.
- Findings are never turned into a single "waste score" or an invented "tokens saved" figure.

## 2. Candidate detectors

Content is compared by keyed hash, so file contents need not be stored.

| ID | Pattern | Signal | Legitimate explanations to exclude | Confidence | Stage |
|---|---|---|---|---|---|
| D01 | Repeated read of unchanged file | Same path, overlapping range, same content hash, no write in between | Compaction in between; different agent; post-edit check | High if no shell command in between, else medium | MVP |
| D02 | Oversized retrieval | Result above a byte threshold, or truncated or spilled | Whole file genuinely needed | Low to medium | MVP |
| D03 | Repeated repository discovery | Same list/glob/grep with same result hash | Files changed | Medium | MVP |
| D04 | Redundant search | Normalized query repeated, same results | Time-sensitive source | Medium | MVP |
| D05 | Duplicate documentation retrieval | Same URL fetched, same hash | Different question of the page; cache expiry | Medium | MVP |
| D06 | Repeated command | Same normalized command and cwd, same output hash | State changed; polling; verification | Low to medium | MVP |
| D07 | Possibly unnecessary tests | Test rerun with no relevant change since a pass | Gate, release, flakiness check, independent verification | Low | Later |
| D08 | Excessive retries | Same call failing repeatedly with same error class | Transient provider or network fault | High for identical failures | MVP |
| D09 | Repeated planning | Multiple plan updates without intervening work | New information, user change | Low | Later |
| D10 | Excessive intermediate reporting | High share of text-only responses between tool calls | User asked for updates | Low | Later |
| D11 | Context reconstruction | Files re-read after compaction or new session | Expected after compaction; measure, do not blame | Medium | Later |
| D12 | Repeated instruction loading | Same instruction file in context through both auto-load and reads | Subagents need their own context | Medium | Later |
| D13 | Context growth and compaction overhead | Growth per request; compaction count and duration | Large task | Descriptive only | MVP (metric) |
| D14 | Deterministic replacement | Recurrent mechanical sequences (same commands, same shape) across sessions | Judgement needed at a step | Low | Later |

Thresholds are configuration, start conservative, and are recorded with each finding.

## 3. Protected operations

Never classified as waste because repeated:

- independent verification by a different agent or in a clean checkout;
- security, secret and permission checks;
- acceptance and release gates, including Master Harness tier 4 and hosted checks;
- reads after a file changed, after an edit failure, or after compaction;
- anything the user explicitly asked to repeat.

They appear under "required or justified repetition" with their cost, so the cost stays visible without being
called avoidable. Commands are classed as verification by user-editable rules or by harness records, never by
guesswork alone; unclear cases are `unclassified`.

A shell command can change anything. After one, "unchanged" must be proven by content hash, not assumed.

## 4. Validating the detectors

Before a detector is enabled by default: run it on a hand-labelled set, including protected cases. Target
precision at least 0.8 for high-confidence findings and **zero** protected operations reported as waste in the
fixtures.

## 5. Recommendation engine (advisory)

A recommendation is produced from findings by versioned rules.

| Field | Content |
|---|---|
| `area` | prompt, context, navigation, retrieval, decomposition, tool choice, verification, model routing, deterministic processing |
| `evidence` | finding and event IDs, across how many sessions |
| `suggestion` | concrete change, for example "add a module map to the project instructions" |
| `risk` | what could get worse |
| `verify_with` | the benchmark that would test it |
| `status` | proposed, testing, supported, rejected, dismissed |

Rules: require recurrence (default 3 sessions) before recommending; never recommend removing a protected
operation; a recommendation is "supported" only after a benchmark shows no drop in success or verification
quality; the profiler never applies a change itself.
