# Running the PL.00.02 scripts on Windows

**Status of the scripts: never executed.** They were written without access to PowerShell and checked only with a
third-party grammar parser and by reading them. Follow the order below; stop at the first unexpected result.

Use an ordinary **Windows PowerShell** or PowerShell 7 window from the Start menu, not a terminal inside Claude
Desktop (packaged apps can redirect where files are written). Git is required.

## 0. Get the files

```powershell
git clone https://github.com/jenozu/agent-profiler.git
cd agent-profiler
git checkout planning/pl-00-02-local-discovery
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
```

The last line affects only that window. If you downloaded a ZIP instead, read the scripts, then run
`Unblock-File .\scripts\*.ps1`. If your organization's policy blocks scripts, stop; do not work around it.

## 1. Preserve transcripts (do this first)

Do this **before opening Claude Code again** if you can: it deletes old transcripts at startup.

```powershell
.\scripts\Backup-ClaudeTranscripts.ps1 -WhatIf     # lists what would be copied, copies nothing
.\scripts\Backup-ClaudeTranscripts.ps1
.\scripts\Backup-ClaudeTranscripts.ps1 -Verify     # expect: 0 failed
```

The archive goes to `%LOCALAPPDATA%\AgentProfiler\transcript-archive`. See the
[preservation guide](../operations/TRANSCRIPT-PRESERVATION.md).

## 2. Dry run on synthetic data

```powershell
.\scripts\Discover-ClaudeData.ps1 -TranscriptRoot .\fixtures\synthetic\claude-code -OutFile .\dryrun-discovery-report.json
```

It must show these values. If any differs, send me the report and stop: the script is wrong.

| Report field | Expected |
|---|---|
| `claude_code.main_transcripts.files` | 2 |
| `claude_code.subagent_transcripts.files` | 1 |
| `schema_sample.unparseable_lines` | 1 |
| `schema_sample.incomplete_trailing_lines` | 1 |
| `tokens.unique_responses` | 6 |
| `tokens.responses_without_stop_reason` | 1 |
| `tokens.responses_seen_in_more_than_one_file` | 1 |
| `tokens.naive_line_sum.output_tokens` | 320 |
| `tokens.deduplicated_sum.output_tokens` | 198 |
| `tokens.deduplicated_sum.cache_read_input_tokens` | 4250 |
| `tools.calls_by_name` | Bash 1, Read 2, Task 1 |

## 3. Discovery on your data

```powershell
.\scripts\Discover-ClaudeData.ps1
```

This reads a sample of transcripts and writes `agent-profiler-discovery-report.json`. Add `-Full` to read
everything (slower). Add `-ProjectMapPath .\project-map.csv` if you want to know which `project-001` is which;
that file contains real folder paths, so **do not share it**.

## 4. Controlled test session

Uses a small part of your plan allowance. Read the [protocol](../testing/CONTROLLED-TEST-PROTOCOL.md) first.

```powershell
.\scripts\Invoke-ControlledTest.ps1
```

Type `YES` when asked. If analysis fails after the session has run, do not rerun it: use
`-AnalyzeOnly <run folder>`.

## 5. Send back the results

1. Open each report in Notepad and read it. It should contain no message text, paths, project names or names of
   people. If it does, do not send it; tell me which field.
2. Attach to the chat: `agent-profiler-discovery-report.json`, `controlled-test-report.json`, and the dry-run
   report.
3. **Do not send** the `raw` folder, the archive, `project-map.csv` or any transcript.
4. Do not commit the reports. `.gitignore` excludes their default names.

If a script fails, send the error message after removing your user name and folder names from it.
