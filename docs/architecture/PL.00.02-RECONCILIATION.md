# Architecture reconciliation (PL.00.02)

**No local findings exist yet, so no design change is confirmed by data.** What follows separates owner decisions
from proposals and open assumptions.

## Confirmed by owner decision (2026-12-29)

Python, SQLite, FastAPI and React/TypeScript; metadata-only storage by default; Rust deferred until measured need;
non-destructive transcript preservation; on-demand, local-only transcript detail view (ADR-010, approved
2026-12-30); controlled testing of both Claude Code CLI and Claude Desktop Code.

## By area

| Area | Proposed change | Still to validate |
|---|---|---|
| Historical ingestion | Accept the transcript archive as a source; merge live and archived copies by ledger keys | Sizes, long paths, set-aside files |
| Provider adapters | Derive surface from recorded `entrypoint`; optional Desktop index adapter for links | Whether either exists |
| Event schema | Add source origin (`live`, `archive`) and `detail_available` | Record and block types |
| Token accounting | Keep tiers; apply the decision rule in the validation report; do not use per-message stream output | All of it |
| Session reconstruction | Join subagents by folder and spawn result ID | Both fields |
| Persistence | `source.origin`, `source.content_available` | Volume against targets |
| Privacy | ADR-010 below | Redaction on real shapes |
| Inefficiency detection | None until record shapes are known | Whether results carry enough to hash |
| Dashboard | Data coverage panel: earliest record, retention risk, partial share | n/a |
| Master Harness | None. An assignment ID in text never links a task by itself | L1 reading, hook environment |

## ADR-010 (design approved 2026-12-30, not implemented): detail on demand

Purpose: inspect what an operation actually did without storing content.

- Off by default; enabled per project.
- The API takes an **event ID**, never a path. The server finds the source and offset, rereads that record from
  the original or archived file and checks its hash.
- Redaction runs before display. Nothing is written to the database, logs, exports or browser cache.
- Text only rendering, same access controls as the rest of the API.
- If the file has gone or changed, show "detail unavailable".

Compared with `redacted-content` mode: less stored sensitive data, but no search across content. Keep both; build
detail on demand first. Redaction remains best effort, so the screen can still show a secret to whoever uses the
app.

## Other notes

- The discovery and backup utilities are PowerShell, so they need no Python on the PC. Whether a suitable Python
  is installed must be checked before IM.01 (the report does not cover it).
- Dependency on validation: IM.02 (adapter) and IM.03 (ledger) should not start before the reports are analysed.
