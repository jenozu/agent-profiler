# Architecture

Status: the technology stack and metadata-only default were **approved** on 2026-12-29 (PL.00.02). Other points
remain proposed. See [the reconciliation](PL.00.02-RECONCILIATION.md).

## 1. Shape

```
 provider files (read only)        opt-in live sources (later)
          |                          hooks / OTLP / stream-json
          v                                   |
   +-------------- provider adapters ---------+
   | discover -> fingerprint -> parse -> normalize
   +----------------------+-------------------+
                          v
        privacy filter (classify, redact, hash)      <- before anything is stored
                          v
                SQLite (single local file)
                          v
      analysis: ledger, timeline, detectors, benchmarks
              |                        |
             CLI  ---- same core ---- local API (127.0.0.1) -> React dashboard
              |
        versioned exports
```

Constraints: local only; no LLM calls; no outbound network in the core; read-only toward provider data; usable
without Master Harness; observational and advisory.

## 2. Components

| Component | Responsibility |
|---|---|
| `core` | Normalized model, ledger, queries. No provider knowledge |
| `adapters/claude_code` | Transcripts first; hooks and OTLP later |
| `adapters/claude_desktop` | Session index and Cowork, after PL.00.02 confirms formats |
| `adapters/codex` | Later |
| `privacy` | Path policy, secret detection, redaction, keyed hashing |
| `store` | SQLite, forward-only migrations |
| `analysis` | Deterministic detectors and metrics |
| `cli` | `scan`, `import`, `sessions`, `show`, `usage`, `findings`, `export`, `purge`, `doctor`, `serve` |
| `api` + `web` | Dashboard |

## 3. Adapter contract

```
capabilities() -> per field: exact | partial | derived | unavailable
discover(roots) -> [SourceRef]            # no content read
fingerprint(SourceRef) -> Fingerprint     # size, mtime, prefix hash
parse(SourceRef, from_offset) -> iterator of RawRecord(offset, bytes)
normalize(RawRecord, context) -> [Event] | Unknown(reason)
```

- Parsing is line by line with size and depth limits; a bad line is quarantined with its offset and reason.
- A final line without a newline is left for the next scan.
- Schema handling: detect the version in records, dispatch to mappers, keep unknown types and fields counted.
  `doctor` reports the unknown share; a rising share means the format changed.
- Discovery order: explicit config, `CLAUDE_CONFIG_DIR`, OS default locations.

## 4. Technology decisions

| ADR | Decision | Alternatives considered | Why |
|---|---|---|---|
| 001 | Python 3.11+ for ingestion and analysis, standard library first | TypeScript (one language with the UI), Go | Strong JSON and SQLite support, same language as Master Harness, fast to test |
| 002 | SQLite (WAL) | DuckDB, flat Parquet files | Transactions, zero service, single file. Revisit DuckDB only if a measured query misses its target |
| 003 | FastAPI + Uvicorn for the local API, installed as an optional extra | Standard-library `http.server`, Starlette | Typed request models and an OpenAPI contract for the TypeScript client. Core and CLI stay usable without it |
| 004 | React + TypeScript + Vite, built to static files the API serves; Apache ECharts | Server-rendered HTML, Svelte | Timeline and comparison views are interactive; no Node needed at run time. Charts must load with no CDN |
| 005 | No Rust for now | Rust parser or Tauri shell | No measured need. Revisit if targets in §6 fail after profiling |
| 006 | Browser UI, no desktop shell | Tauri, Electron | Less to package and secure |
| 007 | Metadata-only storage by default | Store full content | Smallest sensitive footprint; content stays in the provider's files |
| 008 | Historical transcripts first, live sources opt-in later | OTel first | Works on existing history with no configuration change |
| 009 | Own normalized schema; map OpenTelemetry names where they fit | Adopt GenAI semantic conventions as the schema | Need provenance, accuracy tiers and file-level events the conventions do not carry |

ADR-007 trade-off: once a provider deletes a transcript, its content cannot be shown again. An opt-in
`redacted-content` mode keeps redacted text.

## 5. CLI and export contract

- Every read command takes `--json`. Output includes `schema_version`.
- Exports: JSON Lines of normalized entities with a manifest (`export_version`, app version, content mode, price
  table version, row counts, accuracy summary). Additive changes bump the minor version; breaking ones the major.
- Exit codes: 0 ok, 1 findings or partial import, 2 usage or configuration error.

## 6. Performance targets (to be validated, not promises)

| Operation | Target on the owner's PC |
|---|---|
| Cold import of 1 GB of transcripts | under 5 minutes |
| Rescan with nothing new | under 5 seconds |
| Session timeline, 10,000 events | under 1 second |
| Peak memory during import | under 500 MB |

## 7. Portability

Use `pathlib`; no shell calls; store paths with their OS flavour; compare Windows paths case-insensitively;
UTF-8 everywhere; open provider files read-only without locking them; CI on Windows and Linux from IM.01, macOS
before it is claimed as supported. Distribution: `pipx`/`uv tool` first; a packaged Windows executable later.

On MSIX installs, a profiler launched from inside a Claude Desktop session may have its AppData writes redirected
(reported). The data directory is therefore configurable and `doctor` prints the resolved path.
