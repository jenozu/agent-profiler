# Security and privacy

Transcripts hold source code, command output, pasted text and, when a tool read them, credentials. The provider
stores them unencrypted (documented). Treat them as sensitive **and hostile**.

## 1. Data boundaries

- No outbound network connections from the core. No analytics, update checks or remote fonts or scripts.
- Provider files are opened read-only and never edited, moved or deleted.
- The profiler never opens credential or account files (`.credentials.json`, `~/.claude.json`, `auth.json`).

## 2. Threats

| Threat | Control |
|---|---|
| Transcript text runs as script in the dashboard | Render as text only; no raw HTML or remote images; strict CSP; links inert until clicked and shown in full |
| Terminal escape sequences in CLI output | Strip control characters |
| Recorded paths used to reach files (traversal) | Never open a path found in a record, except a child transcript resolved inside its session directory |
| Command execution from history | No code path executes recovered text; no `eval`, no shell, no replay feature |
| Malformed or giant input (memory, recursion) | Line, file, depth and field-count limits; streaming parser; quarantine |
| SQL injection | Parameterized statements only |
| Spreadsheet formula injection | Prefix risky CSV cells |
| Symlinks or junctions escaping import roots | Resolve and require containment |
| Prompt injection | The core calls no model. Any future LLM feature needs its own review and authorization |
| Other local users or web pages reaching the API | §5 |

## 3. Untrusted parsing

Records are data. Unknown fields are ignored, never dispatched on as code or module names. No `pickle`. Archive
import is not supported at first. Fuzz the parser with truncated, deeply nested, huge and invalid UTF-8 input.

## 4. Redaction and content modes

| Mode | Stored |
|---|---|
| `metadata` (default) | Sizes, counts, keyed hashes, tool names, path tokens, program names |
| `redacted-content` (opt-in, per project) | Also redacted message, argument and result text |

There is no "raw" mode.

- Detection before any write: known key formats, private key blocks, connection strings, bearer tokens,
  `NAME=value` assignments with secret-like names, high-entropy strings. Plus user patterns.
- Redaction is best effort and will miss things. That is why metadata mode is the default.
- Hashes use HMAC with a random per-install key, so a short secret cannot be recovered by guessing.
- Paths: project paths become `<project>/...`; home becomes `~`; account and organization IDs are hashed.
  Sensitive locations (`.env*`, `.ssh`, key and credential files) never have content stored in any mode.
- Command text is stored only after redaction, and only in `redacted-content` mode.
- Reasoning blocks: size only, never text.

## 5. Local API

Bind `127.0.0.1` only; random bearer token per start, not placed in a URL query; check `Host` (DNS rebinding) and
`Origin`; no CORS; state-changing calls require the token and a custom header; no endpoint accepts a free file
path to read; import is limited to configured roots or a CLI action.

## 6. Exports

Metadata only unless asked; content export needs an explicit flag and re-runs redaction; a manifest states what is
included; files are created with owner-only permissions; a preview lists distinct path tokens and finding counts.

## 7. Retention and deletion

Configurable age and size limits; delete by session, project or everything; `purge` removes database rows, caches
and backups and states that provider originals are untouched. The database sits in a user-only directory.
Disk encryption such as BitLocker is recommended; database encryption is a later option.

## 8. Repository hygiene

`.gitignore` excludes transcripts, databases, logs, credentials and local settings. Only hand-written synthetic
fixtures under `fixtures/synthetic/` are tracked. From IM.01, CI runs a secret scan and fails on other `.jsonl`,
database or log files. Bug reports must use `doctor` output, which contains no content.
