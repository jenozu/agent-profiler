# Running the PL.00.02 scripts on Windows

**Status of the scripts: never executed.** They were written without access to PowerShell and checked only with a
third-party grammar parser and by reading them. Follow the order below; stop at the first unexpected result.

Use an ordinary **Windows PowerShell** or PowerShell 7 window from the Start menu, not a terminal inside Claude
Desktop (packaged apps can redirect where files are written). Git is required. Keep the same window open
throughout.

## 0. Get the files

```powershell
cd $env:USERPROFILE
git clone https://github.com/jenozu/agent-profiler.git
cd agent-profiler
git checkout planning/pl-00-02-local-discovery
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
```

The last line affects only that window (answer `Y` if asked). If it is already cloned, run
`cd $env:USERPROFILE\agent-profiler; git checkout planning/pl-00-02-local-discovery; git pull` instead. If your
organization's policy blocks scripts, stop; do not work around it.

## 1. Preserve transcripts (do this first)

Claude Code deletes old transcripts when it starts, so do this before opening it again if you can.

```powershell
.\scripts\Backup-ClaudeTranscripts.ps1 -WhatIf     # lists what would be copied, copies nothing
.\scripts\Backup-ClaudeTranscripts.ps1
.\scripts\Backup-ClaudeTranscripts.ps1 -Verify     # expect: 0 failed
```

The second command must end with `failed 0` and `unreadable source paths 0`. The archive goes to
`%LOCALAPPDATA%\AgentProfiler\transcript-archive`. See the
[preservation guide](../operations/TRANSCRIPT-PRESERVATION.md).

## 2. Dry run on synthetic data

```powershell
.\scripts\Discover-ClaudeData.ps1 -TranscriptRoot .\fixtures\synthetic\claude-code -OutFile .\dryrun-discovery-report.json

$r = Get-Content .\dryrun-discovery-report.json -Raw | ConvertFrom-Json
$r.claude_code.main_transcripts.files                    # 2
$r.claude_code.subagent_transcripts.files                # 1
$r.schema_sample.unparseable_lines                       # 1
$r.schema_sample.incomplete_trailing_lines               # 1
$r.tokens.unique_responses                               # 6
$r.tokens.responses_without_stop_reason                  # 1
$r.tokens.responses_seen_in_more_than_one_file           # 1
$r.tokens.naive_line_sum.output_tokens                   # 320
$r.tokens.deduplicated_sum.output_tokens                 # 198
$r.tokens.deduplicated_sum.cache_read_input_tokens       # 4250
$r.tools.calls_by_name                                   # Bash 1, Read 2, Task 1
```

Each line prints a value that must match its comment. If any differs, stop and send the report.

## 3. Discovery on your data

```powershell
.\scripts\Discover-ClaudeData.ps1
```

Writes `agent-profiler-discovery-report.json` from a sample of transcripts. Add `-Full` to read everything
(slower). `-ProjectMapPath .\project-map.csv` also writes the real folder names; **do not share that file**.

## 4. Controlled test: Claude Code CLI

Uses a small part of your plan allowance. Read the [protocol](../testing/CONTROLLED-TEST-PROTOCOL.md) first.

```powershell
claude --version          # if this is not recognised, skip section 4 and tell me
.\scripts\Invoke-ControlledTest.ps1
Get-ChildItem "$env:TEMP\agent-profiler-test" -Recurse -Filter controlled-test-report.json |
  Sort-Object LastWriteTime | Select-Object -Last 1 | Copy-Item -Destination .
```

Type `YES` when asked. If analysis fails after the session has run, do not rerun the session: use
`.\scripts\Invoke-ControlledTest.ps1 -AnalyzeOnly <run folder>`.

## 5. Controlled test: Claude Desktop Code

A second short session. First create the synthetic folder:

```powershell
$ws = "$env:USERPROFILE\ap-desktop-test"
New-Item -ItemType Directory -Path $ws -Force | Out-Null
[IO.File]::WriteAllText("$ws\seed.txt", "alpha`nbravo`ncharlie`n")
[IO.File]::WriteAllText("$ws\expected.txt", "charlie`nbravo`nalpha`n")
```

In Claude Desktop, open the **Code** tab, start a new **Local** session on the folder `ap-desktop-test`, pick a
Sonnet model, and send this exactly. Allow the two commands and the file creation if asked.

```text
This is a synthetic test. Work only in the current directory. Do these steps in order, one tool call at a time.
Do not add or skip steps.
1. Read the file seed.txt.
2. Read seed.txt again, even though you already have it.
3. Run this command: echo AGENT-PROFILER-TEST
4. Create result.txt containing the lines of seed.txt in reverse order, each line ending with a newline.
5. Run this command: git diff --no-index expected.txt result.txt
6. Use one subagent to read seed.txt and report how many lines it has.
7. Reply with one short sentence saying whether the diff found a difference.
```

When the reply has arrived, go back to PowerShell:

```powershell
cd $env:USERPROFILE\agent-profiler
$cc = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { "$env:USERPROFILE\.claude" }
$p = @(Get-ChildItem "$cc\projects" -Directory -Filter '*ap-desktop-test*')
$p.Count                  # must be 1; if not, stop and tell me the number
.\scripts\Discover-ClaudeData.ps1 -TranscriptRoot $p[0].FullName -Full -OutFile .\desktop-test-discovery-report.json
```

Expected tool calls: Read 3, Bash or PowerShell 2, Write 1, Agent (or Task) 1. The report says
`fixture_mode: true` here only because a single folder was analysed.

This run checks what the Desktop transcript records. It has no telemetry to compare against, because turning
telemetry on for Desktop would mean changing its settings, which is not approved.

## 6. Send back the results

1. Open each report and read it (`notepad <file>`). It should contain no message text, paths, project names or
   names of people. If it does, do not send it; tell me which field.
2. Attach to the chat, from the `agent-profiler` folder:
   - `dryrun-discovery-report.json`
   - `agent-profiler-discovery-report.json`
   - `controlled-test-report.json`
   - `desktop-test-discovery-report.json`
3. **Do not send** the `raw` folder, the archive, `project-map.csv` or any transcript.
4. Do not commit the reports. `.gitignore` excludes their default names.

If a script fails, send the error message after removing your user name and folder names from it.
