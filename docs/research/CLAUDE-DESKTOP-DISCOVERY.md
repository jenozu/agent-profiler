# Claude Desktop discovery

Labels and source IDs: [capability matrix](PROVIDER-CAPABILITY-MATRIX.md). **Nothing here has been observed on the
owner's PC**; the chat running this assignment was not linked to it.

## 1. Modes

Desktop has Chat, Cowork and Code areas (V S8). Code sessions run Local, Cloud, SSH, or (Windows) WSL (V S8).
These differ in where they execute, so they must be assumed to differ in what is left on disk (A).

| Mode | Expected local data | Label | Initial support |
|---|---|---|---|
| Code, local | Transcripts in the Claude Code home, plus a Desktop session index | R S15, S17 | Target for MVP |
| Code, WSL | Probably inside the WSL distribution's home | A | Manual import |
| Code, SSH | Probably on the remote host; official page does not say | A / U | Manual import |
| Code, cloud | None, or partial | A | Unsupported until shown otherwise |
| Cowork | `local-agent-mode-sessions` under app data | R S15 | Research in PL.00.02 |
| Chat | No local transcript expected | A | Unsupported |

## 2. Reported Windows locations (R S14, S15, S17)

```
%USERPROFILE%\.claude\projects\                                  Code transcripts
%APPDATA%\Claude\claude-code-sessions\<account>\<org>\local_*.json   Code session index
%APPDATA%\Claude\local-agent-mode-sessions\                      Cowork
%LOCALAPPDATA%\Packages\Claude_*\LocalCache\Roaming\Claude\      same, for MSIX installs
```

Probe both the classic and packaged roots and de-duplicate. Account and organization IDs in paths are personal
identifiers: hash them on ingest.

## 3. What is documented (V S8, S1)

- Desktop does not list sessions started in the terminal or VS Code, though CLI sessions can be brought into
  Desktop by resuming them (V S2, S8). A CLI session and a Desktop entry may therefore refer to one transcript.
- Local sessions read some settings and `env` values from `~/.claude/settings.json`.
- The official desktop page, as far as it was read, does not say where session history is stored.
- Code tab transcripts have their own retention rule (`desktopSessionCleanupPeriodDays`).

## 4. Telemetry differences (V S3)

Code tab reads telemetry environment settings from managed settings; local user `env` values also apply to local
sessions (V S8). Cowork is configured separately in the organization's admin console and does not share that
configuration. The profiler must not assume one collector setting covers both.

## 5. Unresolved

| ID | Question |
|---|---|
| U-6 | Is the owner's install MSIX or classic, and which roots exist? |
| U-7 | What does a `local_*.json` index file contain, and does it point to the CLI session ID? |
| U-8 | Does Cowork record token usage locally in a usable form? |
| U-9 | Is there any supported source for Chat beyond an account data export (A: not checked)? |

The profiler will not scrape the Desktop app's browser storage or caches to obtain Chat content.
