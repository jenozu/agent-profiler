# Provider capability matrix

Researched 2026-12-29. Provider behaviour changes often; re-verify before building an adapter.

## Evidence labels (used in every document)

| Label | Meaning |
|---|---|
| **V** | Verified in current official provider documentation |
| **O** | Observed directly during this assignment (Linux cloud sandbox or repository clone, not the owner's PC) |
| **R** | Reported by third parties (issues, community tools, posts). Unconfirmed |
| **A** | Assumption |
| **U** | Unresolved |

## Matrix

"Yes (R)" means third parties report it and it has not been confirmed here.

| Capability | Claude Code CLI (local) | Desktop Code tab (local) | Desktop Code (cloud / SSH / WSL) | Desktop Cowork | Desktop Chat | Codex CLI |
|---|---|---|---|---|---|---|
| Local historical transcript | Yes (V) | Yes; kept at any age by default (V). Location assumed shared with CLI (A, R) | U. Cloud runs on Anthropic infrastructure (V), so assume none locally (A) | Yes (V that transcripts exist; location R) | U; assume none (A) | Yes (R) |
| Stable, documented transcript format | **No**, internal (V) | No (A) | U | No (A) | n/a | U; no stability statement found |
| Token usage per request | Transcript (R, reliability disputed); OTel (V); stream-json (V, output placeholder) | As CLI for local (A) | U | U; its OTel form is separate (V) | U | Transcript (R); OTel (V that OTel exists; fields R) |
| Tool calls, arguments, results | Transcript, hooks, OTel (V) | Same for local (A) | U | U | U | Transcript (R), OTel (V) |
| Tool durations | Hooks `duration_ms`, OTel `tool_result` (V) | Hooks (A), OTel via managed or user settings (V) | U | U | U | OTel (R) |
| Subagent records | Separate transcript files (V); OTel `subagent_completed` (V) | A | U | U | n/a | U |
| Compaction events | Hooks `PreCompact`/`PostCompact`, OTel `compaction` (V) | A | U | U | U | U |
| Live hooks | Yes (V) | Likely; settings are shared (V), hook sharing not stated (U) | U | U | No (A) | U |

**Do not treat Desktop modes as equivalent.** Each column needs its own adapter capability declaration.

## Data sources for Claude Code, ranked

| Source | History? | Setup | Contract | Best for |
|---|---|---|---|---|
| Session transcripts (JSONL) | Yes | None | Internal, may break on any release (V) | Historical timelines |
| OpenTelemetry | No, forward only | Opt-in env vars | Documented (V); tracing is beta | Per-request tokens, durations, compaction |
| Hooks | No, forward only | Opt-in settings | Documented (V) | Lifecycle, tool timing, session to project mapping |
| `-p --output-format json` / `stream-json` | Only runs you start | Flags | Documented (V) | Benchmarks |
| `/export` | Per session, manual | None | Plain text for people (V) | Not a data source |

## Operating system differences

| Item | Windows | Linux | macOS |
|---|---|---|---|
| Claude Code home | `%USERPROFILE%\.claude` (V) | `~/.claude` (V) | `~/.claude` (V) |
| Temp / scratchpad | `%TEMP%\claude\` (V) | `/tmp/claude-<uid>/` (V) | `/private/tmp/claude-<uid>/` (V) |
| Desktop app data | `%APPDATA%\Claude`, or under `%LOCALAPPDATA%\Packages\Claude_*\LocalCache\Roaming\Claude` for MSIX installs (R) | `~/.config/Claude` (R) | `~/Library/Application Support/Claude` (R) |
| Gotcha | MSIX redirects AppData writes made by processes started inside the app (R) | None known | None known |

`CLAUDE_CONFIG_DIR` relocates the Claude Code home (V). `CODEX_HOME` defaults to `~/.codex` (V).

## Sources

| ID | Source | Kind |
|---|---|---|
| S1 | https://code.claude.com/docs/en/claude-directory | Official |
| S2 | https://code.claude.com/docs/en/sessions | Official |
| S3 | https://code.claude.com/docs/en/monitoring-usage (read in part) | Official |
| S4 | https://code.claude.com/docs/en/hooks (read in part) | Official |
| S5 | https://code.claude.com/docs/en/headless | Official |
| S6 | https://code.claude.com/docs/en/agent-sdk/cost-tracking | Official |
| S7 | https://code.claude.com/docs/en/costs | Official |
| S8 | https://code.claude.com/docs/en/desktop (read in part) | Official |
| S9 | https://platform.claude.com/docs/en/build-with-claude/prompt-caching (read in part) | Official |
| S10 | https://developers.openai.com/codex/config-advanced and /agent-approvals-security | Official |
| S11 | https://github.com/anthropics/claude-code/issues/27361 , /22686 , /97258 | Reports |
| S12 | https://github.com/ccusage/ccusage/issues/888 , /938 | Reports |
| S13 | https://github.com/unxmaal/SoHoT/issues/1160 | Report |
| S14 | https://github.com/anthropics/claude-code/issues/48362 , /93152 , /94254 | Reports |
| S15 | https://github.com/getagentseal/codeburn/blob/main/docs/providers/claude.md and codex.md | Community |
| S16 | https://codex.danielvaughan.com/2026/03/30/codex-cli-session-analytics-jsonl-rollout | Community |
| S17 | https://gist.github.com/n3tman/01d44696c3dc63ec95dcf3a4f6166b60 | Community |

Several pages were read through a summarizing fetch tool or only in part. Statements about those pages should be
spot-checked when the related adapter is built.
