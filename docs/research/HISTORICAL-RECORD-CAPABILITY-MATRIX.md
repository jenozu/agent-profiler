# Historical record capability matrix

Labels: **Verified** (official documentation), **Observed** (seen by us), **Inferred** (reasoned), **Unverified**
(third-party report or unknown). **Nothing on the owner's PC is Observed yet.**

| Record | Existence | Holds (expected) | Discovery reads | Backup copies |
|---|---|---|---|---|
| Claude Code transcripts | Verified | Messages, tool calls and results, usage | Metadata for all; content sample | Yes |
| Subagent transcripts | Verified | Same, per subagent | Yes | Yes |
| Spilled tool results | Verified | Large outputs | Metadata | Yes |
| Set-aside transcripts | Verified | Earlier versions | Yes, for sampled sessions | Yes |
| Desktop Code transcripts | Verified they are retained; location Unverified | As above | If under the Claude Code home | If there |
| Desktop Code session index | Unverified | Title, folder, session link (unknown) | Key names and links | **No** |
| Cowork records | Unverified | Unknown | Counts and record types | **No** |
| Desktop Chat | Unverified; Inferred not local | n/a | No | No |
| Diagnostic logs | Unverified (Desktop); Verified (Code, when debug is on) | Application events | Counts only | **No** |
| Past OpenTelemetry data | Verified: export is opt-in | Nothing unless it was enabled and collected | Variable names | No |
| `stats-cache.json` | Verified | Aggregated usage | Key names | No |
| `history.jsonl` | Verified | Typed prompts | Size and dates | No |

## Associations

| Link | Expected basis | Confidence today |
|---|---|---|
| Session to project | `cwd` recorded in entries | Unverified |
| Session to repository | `cwd` is a git root; `gitBranch` field | Unverified |
| Session to assignment | ID in user text (heuristic); Master Harness claim window | Heuristic at best |
| Subagent to parent | Folder layout; spawn result's agent ID | Layout Verified; ID link Unverified |
| Desktop entry to transcript | ID stored in the index file | Unverified |

An assignment ID appearing in text does not show the session did that assignment. It may only suggest a link for
the user to confirm.

## Claude Desktop compared with Claude Code

Unverified until the reports arrive. The discovery report separates results by recorded `entrypoint` and lists the
Desktop-only stores, which is what is needed to fill this in.
