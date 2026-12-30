# Local environment findings

Date: 2026-12-29.

## 1. Windows PC: not observed

The assignment asks for read-only discovery of the owner's Windows environment. The session that produced these
documents ran in a cloud sandbox and was not linked to that computer. **No Windows finding in this repository is
an observation.** This requirement is open and is the first item of the recommended next assignment (PL.00.02).

## 2. What was observed (Linux cloud sandbox)

| Item | Observation |
|---|---|
| OS, Python, SQLite | Linux 6.18, Python 3.13.18, SQLite 3.55.0 |
| Claude Code | 2.1.358; `CLAUDE_CODE_ENTRYPOINT=remote_cowork` |
| Transcripts | No `*.jsonl` under either `.claude` directory or `/tmp` |
| Config directories | Present: policy cache, `sessions/`, `session-env/`, `shell-snapshots/`, `backups/`, `plugins/` (names only) |
| Telemetry | `CLAUDE_CODE_ENABLE_TELEMETRY` unset |
| Large tool results | Spilled to files under a temp directory |

This says nothing about the owner's machine. It does show that a hosted session can leave no transcript.
No credential files were opened and no configuration was changed.

## 3. Profiling case: this assignment

No token, cost or per-tool duration data was available to the agent, so **none is reported**.

| Measure | Value | How obtained |
|---|---|---|
| Web searches and page fetches | 18 | Counted by the agent from its own calls (not instrumented) |
| Repositories cloned | 2 | Same |
| Subagents used | 0 | Same |
| Start | 2026-12-29 20:15 local (UTC-05:00) | Timestamp of the request |

Treat this as an anecdote, not a benchmark data point. If the owner can export this session's usage from the
product, it can be attached later.

## 4. Windows discovery (PL.00.02)

The inline probe from PL.00.01 is replaced by `scripts/Discover-ClaudeData.ps1`; see
[the instructions](../discovery/WINDOWS-INSTRUCTIONS.md). **Still not run.** PL.00.02 was also prepared without
access to the PC, so there are no Windows observations.
