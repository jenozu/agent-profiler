#requires -Version 5.1
<#
.SYNOPSIS
  Runs one short Claude Code session on synthetic data and compares transcript, CLI output and telemetry.

.DESCRIPTION
  USES YOUR CLAUDE PLAN ALLOWANCE (one short session with one subagent). Asks before running.

  Creates a new folder under your temp directory. Telemetry is switched on for the child process only and is
  sent to a receiver on localhost. No settings file is changed. Claude Code itself writes a transcript for the
  test folder under your .claude\projects and may record the folder in its own state.

  Share only controlled-test-report.json. The "raw" folder can contain your setup details: keep it private.

.PARAMETER AnalyzeOnly
  Path of an earlier run folder. Rebuilds the report without starting a session.

.PARAMETER NoBackupCheck
  Skip the check that a transcript archive exists. Starting Claude Code can delete old transcripts.

.PARAMETER Restricted
  Add --restricted (newer Claude Code versions): ignores all settings files and confines file tools.
#>
[CmdletBinding()]
param(
    [string]$Model = 'sonnet',
    [double]$MaxBudgetUsd = 1.0,
    [switch]$NoSubagent,
    [switch]$Restricted,
    [switch]$Yes,
    [switch]$NoBackupCheck,
    [string]$ClaudeCommand = 'claude',
    [string]$ClaudeHome,
    [int]$Port = 0,
    [int]$TimeoutSeconds = 600,
    [string]$AnalyzeOnly
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$culture = [Globalization.CultureInfo]::InvariantCulture

if ($Model -notmatch '^[A-Za-z0-9.\-\[\]]{1,80}$') { throw 'Model name has unexpected characters.' }

if (-not $ClaudeHome) {
    if ($env:CLAUDE_CONFIG_DIR) { $ClaudeHome = $env:CLAUDE_CONFIG_DIR }
    else {
        $base = $env:USERPROFILE; if (-not $base) { $base = $HOME }
        $ClaudeHome = Join-Path $base '.claude'
    }
}

function Get-Prop($Object, [string]$Name) {
    if ($null -eq $Object -or $Object -isnot [System.Management.Automation.PSCustomObject]) { return $null }
    $p = $Object.PSObject.Properties[$Name]
    if ($p) { return $p.Value }
    return $null
}
function Read-JsonLines([string]$Path) {
    $records = @(); $bad = 0
    if (Test-Path -LiteralPath $Path) {
        foreach ($line in [IO.File]::ReadAllLines($Path, [Text.Encoding]::UTF8)) {
            if ($line.Trim().Length -eq 0) { continue }
            try { $records += (ConvertFrom-Json -InputObject $line -ErrorAction Stop) } catch { $bad++ }
        }
    }
    return [pscustomobject]@{ Records = $records; Bad = $bad }
}
function New-Usage { [ordered]@{ input = [long]0; output = [long]0; cache_read = [long]0; cache_creation = [long]0 } }
function Add-Usage($Total, $Values) { foreach ($k in @($Total.Keys)) { $Total[$k] += [long]$Values[$k] } }
function ConvertFrom-ApiUsage($Usage) {
    $map = @{ input = 'input_tokens'; output = 'output_tokens'; cache_read = 'cache_read_input_tokens'; cache_creation = 'cache_creation_input_tokens' }
    $out = @{}
    foreach ($k in $map.Keys) { $v = Get-Prop $Usage $map[$k]; if ($null -eq $v) { $v = 0 }; $out[$k] = [long]$v }
    return $out
}

# Count the known operations in a list of assistant tool_use blocks.
function Get-Operations($Blocks) {
    $ops = [ordered]@{ read_seed_main = 0; read_seed_subagent = 0; echo_command = 0; result_file_write = 0; diff_command = 0; subagent_spawn = 0; other_tool_calls = 0 }
    foreach ($b in $Blocks) {
        $name = [string]$b.Name
        $path = [string](Get-Prop $b.Input 'file_path')
        $command = [string](Get-Prop $b.Input 'command')
        if ($name -eq 'Read' -and $path -match 'seed\.txt$') { if ($b.Sub) { $ops.read_seed_subagent++ } else { $ops.read_seed_main++ } }
        elseif (($name -eq 'Bash' -or $name -eq 'PowerShell') -and $command -match 'AGENT-PROFILER-TEST') { $ops.echo_command++ }
        elseif (($name -eq 'Bash' -or $name -eq 'PowerShell') -and $command -match 'git\s.*diff') { $ops.diff_command++ }
        elseif (($name -eq 'Write' -or $name -eq 'Edit') -and $path -match 'result\.txt$') { $ops.result_file_write++ }
        elseif ($name -eq 'Agent' -or $name -eq 'Task') { $ops.subagent_spawn++ }
        else { $ops.other_tool_calls++ }
    }
    return $ops
}

# Deduplicate assistant records into one entry per API response.
function Get-Responses($Entries) {
    $byKey = @{}
    $naive = New-Usage
    $blocks = @{}
    foreach ($e in $Entries) {
        $r = $e.Record
        if ((Get-Prop $r 'type') -ne 'assistant') { continue }
        $msg = Get-Prop $r 'message'
        foreach ($c in @(Get-Prop $msg 'content')) {
            if ((Get-Prop $c 'type') -eq 'tool_use') {
                $blocks[[string](Get-Prop $c 'id')] = [pscustomobject]@{ Name = (Get-Prop $c 'name'); Input = (Get-Prop $c 'input'); Sub = $e.Sub }
            }
        }
        $usage = Get-Prop $msg 'usage'
        if ($null -eq $usage) { continue }
        $values = ConvertFrom-ApiUsage $usage
        Add-Usage $naive $values
        $messageId = [string](Get-Prop $msg 'id')
        $requestId = [string](Get-Prop $r 'requestId')
        if (-not $requestId) { $requestId = [string](Get-Prop $r 'request_id') }
        $key = $messageId + '|' + $requestId
        $stop = [bool](Get-Prop $msg 'stop_reason')
        if (-not $byKey.ContainsKey($key)) {
            $byKey[$key] = @{ Usage = $values; Stop = $stop; Lines = 1; RequestId = $requestId; Sub = $e.Sub; Outputs = @{ ([string]$values.output) = 1 } }
        } else {
            $x = $byKey[$key]; $x.Lines++; $x.Outputs[[string]$values.output] = 1
            if (($stop -and -not $x.Stop) -or ($stop -eq $x.Stop -and $values.output -gt $x.Usage.output)) { $x.Usage = $values; $x.Stop = $stop }
        }
    }
    $total = New-Usage
    foreach ($x in $byKey.Values) { Add-Usage $total $x.Usage }
    return [pscustomobject]@{ ByKey = $byKey; Naive = $naive; Total = $total; Blocks = @($blocks.Values) }
}

function Get-OtlpValue($Value) {
    foreach ($k in @('stringValue','intValue','doubleValue','boolValue')) {
        $v = Get-Prop $Value $k
        if ($null -ne $v) { return $v }
    }
    return $null
}

# ================= run =================
if ($AnalyzeOnly) {
    $run = (Resolve-Path -LiteralPath $AnalyzeOnly).ProviderPath
    $raw = Join-Path $run 'raw'
    $meta = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $run 'meta.json')))
    $sessionId = $meta.session_id
    $ws = Join-Path $run 'workspace'
} else {
    foreach ($tool in @($ClaudeCommand, 'git')) {
        if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "Required command not found: $tool" }
    }
    if (-not $NoBackupCheck) {
        $manifests = $null
        if ($env:LOCALAPPDATA) { $manifests = Join-Path $env:LOCALAPPDATA 'AgentProfiler\transcript-archive\manifests' }
        if (-not $manifests -or -not (Get-ChildItem -LiteralPath $manifests -Filter 'manifest-*.csv' -ErrorAction SilentlyContinue)) {
            throw 'No transcript archive found. Run Backup-ClaudeTranscripts.ps1 first (or pass -NoBackupCheck).'
        }
    }
    $claudePath = (Get-Command $ClaudeCommand -CommandType Application | Select-Object -First 1).Source
    $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
    $run = Join-Path ([IO.Path]::GetTempPath()) (Join-Path 'agent-profiler-test' $stamp)
    $ws = Join-Path $run 'workspace'
    $raw = Join-Path $run 'raw'

    Write-Host "This starts ONE Claude session ($Model) on synthetic files and uses your plan allowance."
    Write-Host "Folder to be created: $run"
    if (-not $Yes) { if ((Read-Host 'Type YES to continue') -cne 'YES') { Write-Host 'Cancelled.'; return } }

    New-Item -ItemType Directory -Path $ws, $raw -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $ws 'seed.txt'), "alpha`nbravo`ncharlie`n", $utf8)
    [IO.File]::WriteAllText((Join-Path $ws 'expected.txt'), "charlie`nbravo`nalpha`n", $utf8)

    $subagentStep = '6. Use one subagent to read seed.txt and report how many lines it has.'
    if ($NoSubagent) { $subagentStep = '6. (No action.)' }
    $prompt = @"
This is a synthetic test. Work only in the current directory. Do these steps in order, one tool call at a time.
Do not add or skip steps.
1. Read the file seed.txt.
2. Read seed.txt again, even though you already have it.
3. Run this command: echo AGENT-PROFILER-TEST
4. Create result.txt containing the lines of seed.txt in reverse order, each line ending with a newline.
5. Run this command: git diff --no-index expected.txt result.txt
$subagentStep
7. Reply with one short sentence saying whether the diff found a difference.
"@
    $promptPath = Join-Path $run 'prompt.txt'
    [IO.File]::WriteAllText($promptPath, $prompt, $utf8)

    $sessionId = [guid]::NewGuid().ToString()
    $claudeVersion = (& $claudePath --version | Select-Object -First 1)
    $meta = [pscustomobject]@{ session_id = $sessionId; claude_version = [string]$claudeVersion; model_requested = $Model; restricted = [bool]$Restricted }
    [IO.File]::WriteAllText((Join-Path $run 'meta.json'), (ConvertTo-Json $meta), $utf8)

    if ($Port -eq 0) { $Port = Get-Random -Minimum 43000 -Maximum 49000 }
    $listener = New-Object System.Net.HttpListener
    $listener.Prefixes.Add("http://localhost:$Port/")
    $listener.Start()

    $setEnv = @{
        CLAUDE_CODE_ENABLE_TELEMETRY = '1'
        OTEL_LOGS_EXPORTER = 'otlp'; OTEL_METRICS_EXPORTER = 'otlp'; OTEL_TRACES_EXPORTER = 'none'
        OTEL_EXPORTER_OTLP_PROTOCOL = 'http/json'; OTEL_EXPORTER_OTLP_ENDPOINT = "http://localhost:$Port"
        OTEL_LOGS_EXPORT_INTERVAL = '1000'; OTEL_METRIC_EXPORT_INTERVAL = '1000'
        OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE = 'delta'
    }
    # Content logging must stay off, whatever this shell already had.
    $clearEnv = @('OTEL_LOG_USER_PROMPTS','OTEL_LOG_TOOL_DETAILS','OTEL_LOG_TOOL_CONTENT','OTEL_LOG_RAW_API_BODIES',
        'CLAUDE_CODE_SKIP_PROMPT_HISTORY','OTEL_EXPORTER_OTLP_LOGS_ENDPOINT','OTEL_EXPORTER_OTLP_METRICS_ENDPOINT',
        'OTEL_EXPORTER_OTLP_LOGS_PROTOCOL','OTEL_EXPORTER_OTLP_METRICS_PROTOCOL')
    $saved = @{}
    foreach ($name in @($setEnv.Keys) + $clearEnv) { $saved[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }

    # For this run only: keep old transcripts, even though user settings are not loaded.
    $runSettings = Join-Path $run 'run-settings.json'
    [IO.File]::WriteAllText($runSettings, '{"cleanupPeriodDays": 36500}', $utf8)

    $argList = @('-p', '--output-format', 'stream-json', '--verbose', '--session-id', $sessionId, '--model', $Model,
        '--max-budget-usd', $MaxBudgetUsd.ToString($culture), '--permission-mode', 'dontAsk', '--strict-mcp-config',
        '--settings', ('"{0}"' -f $runSettings),
        '--allowedTools', '"Read,Write,Edit,Agent,Bash(echo *),Bash(git diff *),PowerShell(echo *),PowerShell(git diff *)"',
        '--disallowedTools', '"WebFetch,WebSearch"')
    if ($Restricted) { $argList += @('--restricted', '--tools', '"Read,Write,Edit,Bash,PowerShell,Agent"') }
    else { $argList += @('--setting-sources', 'project') }

    $stdout = Join-Path $raw 'stream.jsonl'
    $stderr = Join-Path $raw 'stderr.txt'
    $proc = $null
    $received = 0
    try {
        foreach ($name in $clearEnv) { [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
        foreach ($name in $setEnv.Keys) { [Environment]::SetEnvironmentVariable($name, $setEnv[$name], 'Process') }
        $proc = Start-Process -FilePath $claudePath -ArgumentList ($argList -join ' ') -WorkingDirectory $ws -PassThru -NoNewWindow `
            -RedirectStandardInput $promptPath -RedirectStandardOutput $stdout -RedirectStandardError $stderr
        $null = $proc.Handle

        $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
        $quietUntil = $null
        $task = $listener.GetContextAsync()
        while ($true) {
            if ($task.Wait(200)) {
                $context = $task.Result
                $stream = $context.Request.InputStream
                if ($context.Request.Headers['Content-Encoding'] -eq 'gzip') {
                    $stream = New-Object System.IO.Compression.GZipStream($stream, [IO.Compression.CompressionMode]::Decompress)
                }
                $body = (New-Object System.IO.StreamReader($stream, [Text.Encoding]::UTF8)).ReadToEnd()
                $signal = 'other'
                if ($context.Request.Url.AbsolutePath -match 'logs$') { $signal = 'logs' }
                elseif ($context.Request.Url.AbsolutePath -match 'metrics$') { $signal = 'metrics' }
                $received++
                [IO.File]::WriteAllText((Join-Path $raw ('otlp-{0}-{1:0000}.json' -f $signal, $received)), $body, $utf8)
                $reply = $utf8.GetBytes('{}')
                $context.Response.ContentType = 'application/json'
                $context.Response.OutputStream.Write($reply, 0, $reply.Length)
                $context.Response.Close()
                $task = $listener.GetContextAsync()
                continue
            }
            if ($proc.HasExited) {
                if ($null -eq $quietUntil) { $quietUntil = (Get-Date).AddSeconds(5) }
                elseif ((Get-Date) -gt $quietUntil) { break }
            }
            if ((Get-Date) -gt $deadline) {
                if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
                Write-Warning 'Timed out; the test session was stopped.'
                break
            }
        }
    } finally {
        if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process') }
        $listener.Stop(); $listener.Close()
    }
    $meta | Add-Member -NotePropertyName exit_code -NotePropertyValue $proc.ExitCode -Force
    [IO.File]::WriteAllText((Join-Path $run 'meta.json'), (ConvertTo-Json $meta), $utf8)
}

# ================= analyse =================
# Transcript (copy into raw so the run stays analysable)
$transcriptEntries = @(); $transcriptBad = 0; $mainFiles = 0; $subFiles = 0; $recordTypes = @{}
$projects = Join-Path $ClaudeHome 'projects'
if (Test-Path -LiteralPath $projects) {
    $found = @(Get-ChildItem -LiteralPath $projects -Recurse -File -Filter *.jsonl -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -like "*$sessionId*" })
    foreach ($f in $found) {
        $isSub = $f.FullName -match '[\\/]subagents[\\/]'
        if ($isSub) { $subFiles++ } else { $mainFiles++ }
        $read = Read-JsonLines $f.FullName
        $transcriptBad += $read.Bad
        foreach ($r in $read.Records) {
            $transcriptEntries += [pscustomobject]@{ Record = $r; Sub = ($isSub -or (Get-Prop $r 'isSidechain') -eq $true) }
            $t = [string](Get-Prop $r 'type'); if (-not $t) { $t = 'none' }; $recordTypes[$t] = 1 + $recordTypes[$t]
        }
    }
}
$transcript = Get-Responses $transcriptEntries

# CLI stream output
$streamRead = Read-JsonLines (Join-Path $raw 'stream.jsonl')
$streamEntries = @($streamRead.Records | ForEach-Object { [pscustomobject]@{ Record = $_; Sub = [bool](Get-Prop $_ 'parent_tool_use_id') } })
$stream = Get-Responses $streamEntries
$init = $streamRead.Records | Where-Object { (Get-Prop $_ 'type') -eq 'system' -and (Get-Prop $_ 'subtype') -eq 'init' } | Select-Object -First 1
$result = $streamRead.Records | Where-Object { (Get-Prop $_ 'type') -eq 'result' } | Select-Object -Last 1
$resultInfo = $null
if ($result) {
    $modelTotals = New-Usage; $modelNames = @()
    $mu = Get-Prop $result 'modelUsage'
    if ($mu) {
        foreach ($p in $mu.PSObject.Properties) {
            $modelNames += $p.Name
            Add-Usage $modelTotals @{ input = (Get-Prop $p.Value 'inputTokens'); output = (Get-Prop $p.Value 'outputTokens')
                cache_read = (Get-Prop $p.Value 'cacheReadInputTokens'); cache_creation = (Get-Prop $p.Value 'cacheCreationInputTokens') }
        }
    }
    $resultInfo = [ordered]@{
        subtype = (Get-Prop $result 'subtype'); is_error = (Get-Prop $result 'is_error'); num_turns = (Get-Prop $result 'num_turns')
        duration_ms = (Get-Prop $result 'duration_ms'); duration_api_ms = (Get-Prop $result 'duration_api_ms')
        total_cost_usd_estimate = (Get-Prop $result 'total_cost_usd')
        usage_main_agent = (ConvertFrom-ApiUsage (Get-Prop $result 'usage'))
        model_usage_total = $modelTotals; models = @($modelNames)
        permission_denials = @(Get-Prop $result 'permission_denials' | Where-Object { $null -ne $_ }).Count
    }
}

# Telemetry
$events = @{}; $api = @{}; $apiSum = New-Usage; $toolResults = @(); $subagentEvents = @(); $metricTokens = @{}; $otlpBad = 0
foreach ($f in @(Get-ChildItem -LiteralPath $raw -Filter 'otlp-*.json' -ErrorAction SilentlyContinue)) {
    try { $doc = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($f.FullName)) } catch { $otlpBad++; continue }
    foreach ($rl in @(Get-Prop $doc 'resourceLogs')) { foreach ($sl in @(Get-Prop $rl 'scopeLogs')) { foreach ($rec in @(Get-Prop $sl 'logRecords')) {
        if ($null -eq $rec) { continue }
        $a = @{}
        foreach ($kv in @(Get-Prop $rec 'attributes')) { if ($kv) { $a[[string]$kv.key] = Get-OtlpValue $kv.value } }
        $name = [string]$a['event.name']
        if (-not $name) { continue }
        $events[$name] = 1 + $events[$name]
        if ($name -eq 'api_request') {
            $v = @{ input = [long]$a['input_tokens']; output = [long]$a['output_tokens']; cache_read = [long]$a['cache_read_tokens']; cache_creation = [long]$a['cache_creation_tokens'] }
            Add-Usage $apiSum $v
            $api[[string]$a['request_id']] = @{ Usage = $v; Source = [string]$a['query_source'] }
        }
        elseif ($name -eq 'tool_result') { $toolResults += [ordered]@{ tool = [string]$a['tool_name']; success = [string]$a['success']; duration_ms = $a['duration_ms']; id = [string]$a['tool_use_id'] } }
        elseif ($name -eq 'subagent_completed') { $subagentEvents += [ordered]@{ final_request_footprint_tokens = $a['total_tokens']; total_tool_uses = $a['total_tool_uses']; duration_ms = $a['duration_ms'] } }
    } } }
    foreach ($rm in @(Get-Prop $doc 'resourceMetrics')) { foreach ($sm in @(Get-Prop $rm 'scopeMetrics')) { foreach ($metric in @(Get-Prop $sm 'metrics')) {
        if ((Get-Prop $metric 'name') -ne 'claude_code.token.usage') { continue }
        foreach ($point in @(Get-Prop (Get-Prop $metric 'sum') 'dataPoints')) {
            $kind = 'unknown'
            foreach ($kv in @(Get-Prop $point 'attributes')) { if ($kv -and $kv.key -eq 'type') { $kind = [string](Get-OtlpValue $kv.value) } }
            $value = Get-Prop $point 'asInt'; if ($null -eq $value) { $value = Get-Prop $point 'asDouble' }
            $metricTokens[$kind] = [double]$metricTokens[$kind] + [double]$value
        }
    } } }
}

# Per-request comparison (IDs are used to join, never printed)
$rows = @(); $n = 0; $seenIds = @{}
foreach ($x in $transcript.ByKey.Values) {
    $n++
    $id = $x.RequestId; if ($id) { $seenIds[$id] = 1 }
    $row = [ordered]@{ request = ('r{0:00}' -f $n); subagent = $x.Sub; transcript_lines = $x.Lines; transcript_has_stop_reason = $x.Stop
        transcript_distinct_output_values = $x.Outputs.Count; transcript = $x.Usage; telemetry = $null; match = 'no_telemetry' }
    if ($id -and $api.ContainsKey($id)) {
        $t = $api[$id].Usage; $row.telemetry = $t
        $diff = @(@('input','output','cache_read','cache_creation') | Where-Object { $t[$_] -ne $x.Usage[$_] })
        if ($diff.Count) { $row.match = 'differs: ' + ($diff -join ',') } else { $row.match = 'equal' }
    }
    $rows += $row
}
$telemetryOnly = @{}
foreach ($id in $api.Keys) { if (-not $seenIds.ContainsKey($id)) { $s = $api[$id].Source; if (-not $s) { $s = 'none' }; $telemetryOnly[$s] = 1 + $telemetryOnly[$s] } }

# Durations: telemetry versus transcript presence
$toolSummary = @($toolResults | ForEach-Object { [ordered]@{ tool = $_.tool; success = $_.success; duration_ms = $_.duration_ms } })

$fileCheck = 'missing'
$resultPath = Join-Path $ws 'result.txt'
if (Test-Path -LiteralPath $resultPath) {
    $got = ([IO.File]::ReadAllText($resultPath) -replace "`r", '').TrimEnd("`n")
    if ($got -ceq "charlie`nbravo`nalpha") { $fileCheck = 'correct' } else { $fileCheck = 'different' }
}

$report = [ordered]@{
    report_schema = 'agent-profiler.controlled-test/1'
    generated_date = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd')
    powershell = [string]$PSVersionTable.PSVersion
    claude_version = [string]$meta.claude_version
    model_requested = [string]$meta.model_requested
    model_reported = [string](Get-Prop $init 'model')
    restricted = [bool]$meta.restricted
    exit_code = $meta.exit_code
    result_file = $fileCheck
    sources = [ordered]@{
        transcript_main_files = $mainFiles; transcript_subagent_files = $subFiles; transcript_bad_lines = $transcriptBad
        stream_records = @($streamRead.Records).Count; stream_bad_lines = $streamRead.Bad
        telemetry_payloads = @(Get-ChildItem -LiteralPath $raw -Filter 'otlp-*.json' -ErrorAction SilentlyContinue).Count; telemetry_bad = $otlpBad
    }
    operations = [ordered]@{
        expected = [ordered]@{ read_seed_main = 2; read_seed_subagent = 1; echo_command = 1; result_file_write = 1; diff_command = 1; subagent_spawn = 1; other_tool_calls = 0 }
        transcript = (Get-Operations $transcript.Blocks)
        cli_stream = (Get-Operations $stream.Blocks)
        telemetry_tool_results = $toolSummary
    }
    tokens = [ordered]@{
        transcript_naive_line_sum = $transcript.Naive
        transcript_deduplicated = $transcript.Total
        cli_stream_messages_deduplicated = $stream.Total
        cli_result = $resultInfo
        telemetry_api_request_sum = $apiSum
        telemetry_token_metric = $metricTokens
    }
    per_request = @($rows)
    telemetry_requests_not_in_transcript_by_source = $telemetryOnly
    telemetry_events = $events
    telemetry_subagent_completed = @($subagentEvents)
    transcript_record_types = $recordTypes
}
if ($NoSubagent) { $report.operations.expected.read_seed_subagent = 0; $report.operations.expected.subagent_spawn = 0 }

$out = Join-Path $run 'controlled-test-report.json'
[IO.File]::WriteAllText($out, (ConvertTo-Json -InputObject $report -Depth 8), $utf8)
Write-Host ''
Write-Host "Report (safe to review and share): $out"
Write-Host "Raw files (keep private)         : $raw"
