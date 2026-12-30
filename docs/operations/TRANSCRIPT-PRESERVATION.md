# Historical transcript preservation

## Why it is urgent

Claude Code deletes transcripts older than `cleanupPeriodDays` (default 30) when it starts (Verified). Desktop
Code tab transcripts are kept by default (Verified). Deleted history cannot be rebuilt. No Claude setting is
changed by this assignment.

## Recommendation

Copy, never move, into a local archive. Run `scripts/Backup-ClaudeTranscripts.ps1` (**never executed**; use
`-WhatIf` first) at least weekly, and before long breaks from running it.

| Concern | Recommendation and script behaviour |
|---|---|
| Local backup | `%LOCALAPPDATA%\AgentProfiler\transcript-archive`; refuses OneDrive-like and git folders |
| Incremental | Unchanged files (same size and time) are skipped; grown files are recopied |
| Duplicates | One current copy per source path; record-level duplicates are handled at import |
| Organization | `current\` mirrors the source; `versions\<time>\` keeps rewritten files; `manifests\` |
| Retention | The script never deletes. Review size monthly; delete whole old project folders by hand if wanted |
| Integrity | SHA-256 per file; each copy is checked against the source bytes; `-Verify` re-hashes |
| Sensitive data | Unencrypted. Turn on BitLocker; keep it out of sync, shares and repositories |
| Second copy | An encrypted external drive protects against disk failure; a plain cloud folder is not advised |

## Not covered

Desktop session index, Cowork records, diagnostic logs, `history.jsonl`, `stats-cache.json` and settings. Decide
about Desktop stores after discovery shows what they hold.

## Known limits

- Very long paths can fail on Windows PowerShell 5.1; failures are listed. PowerShell 7 usually copes (Inferred).
- A file being written may be captured mid-line; the next run completes it.
- No scheduled task is created. Creating one is a system change for the owner to decide.

## Restoring and ingestion

Treat the archive as read-only input. Copying files back into `.claude` is not needed and not advised, since
startup cleanup could remove them again. The profiler will import the archive as another source; the same record
in both places is counted once.
