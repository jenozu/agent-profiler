#requires -Version 5.1
<#
.SYNOPSIS
  Read-only discovery of local Claude Code and Claude Desktop records.

.DESCRIPTION
  Writes one sanitized JSON report (counts, sizes, dates, field names, record types, token totals).
  It never writes to Claude folders, makes no network calls and never opens credential or account files.
  The report contains no message text, file paths, project names, user names or IDs.

  It does READ transcript lines (and, for counting setting names, settings.json) in memory to compute the report.

.PARAMETER TranscriptRoot
  Analyse only the transcripts under this folder (used for the synthetic dry run). Nothing else is inspected.

.PARAMETER Full
  Read every line of every transcript. Without it, a sample is read.

.PARAMETER ProjectMapPath
  Optional. Also write a LOCAL file mapping project pseudonyms to real folders. Do not share it.

.EXAMPLE
  .\scripts\Discover-ClaudeData.ps1 -TranscriptRoot .\fixtures\synthetic\claude-code -OutFile .\dryrun-discovery-report.json
.EXAMPLE
  .\scripts\Discover-ClaudeData.ps1
#>
[CmdletBinding()]
param(
    [string]$OutFile = '.\agent-profiler-discovery-report.json',
    [string]$ClaudeHome,
    [string]$TranscriptRoot,
    [switch]$SkipDesktop,
    [ValidateRange(1, 100000)][int]$SampleFiles = 40,
    [ValidateRange(1, 10000000)][int]$MaxLinesPerFile = 5000,
    [switch]$Full,
    [int]$MaxLineChars = 2000000,
    [string]$ProjectMapPath
)

$ScriptVersion = '0.2.0'

$BuiltinTools = @('Read','Write','Edit','MultiEdit','NotebookEdit','NotebookRead','Bash','PowerShell','BashOutput',
    'KillShell','KillBash','Glob','Grep','LS','WebFetch','WebSearch','Task','Agent','TaskOutput','TaskStop',
    'TaskCreate','TaskUpdate','TaskGet','TaskList','TodoWrite','TodoRead','AskUserQuestion','EnterPlanMode',
    'ExitPlanMode','Skill','SlashCommand','ToolSearch','ListMcpResourcesTool','ReadMcpResourceTool','SendMessage',
    'Monitor','EnterWorktree','ExitWorktree','SendUserFile','StructuredOutput','Workflow')
$SettingNamePattern = '^(CLAUDE_CODE_ENABLE_TELEMETRY|CLAUDE_CODE_ENHANCED_TELEMETRY_BETA|CLAUDE_CODE_SKIP_PROMPT_HISTORY|OTEL_[A-Z0-9_]+)$'

# ---------- helpers ----------
# The leading comma stops PowerShell unrolling an empty collection into nothing.
function New-Map { , (New-Object 'System.Collections.Generic.Dictionary[string,long]' ([StringComparer]::Ordinal)) }
function New-Set { , (New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)) }
function Add-Count($Map, [string]$Key, [long]$By = 1) {
    if ($Map.ContainsKey($Key)) { $Map[$Key] = $Map[$Key] + $By } else { $Map[$Key] = $By }
}
function ConvertTo-Sorted($Map) {
    $o = New-Object System.Collections.Specialized.OrderedDictionary ([StringComparer]::Ordinal)
    foreach ($k in ($Map.get_Keys() | Sort-Object)) { $o[$k] = $Map[$k] }
    return $o
}
function Get-Prop($Object, [string]$Name) {
    if ($null -eq $Object) { return $null }
    if ($Object -isnot [System.Management.Automation.PSCustomObject]) { return $null }
    $p = $Object.PSObject.Properties[$Name]
    if ($p) { return $p.Value }
    return $null
}
function Get-Names($Object) {
    if ($Object -is [System.Management.Automation.PSCustomObject]) {
        foreach ($p in $Object.PSObject.Properties) { $p.Name }
    }
}
# Only schema-like identifiers may leave the machine.
function Get-SafeName($Value) {
    if ($null -eq $Value) { return '<null>' }
    $t = [string]$Value
    if ($t -match '^[0-9a-f]{8}-' -or $t -match '^[0-9a-f]{24,}$') { return '<id>' }
    if ($t -cmatch '^[A-Za-z_$][A-Za-z0-9_.\-]{0,39}$') { return $t }
    return '<redacted>'
}
function Get-SafeValue($Value, [string]$Pattern) {
    if ($null -ne $Value -and ([string]$Value) -cmatch $Pattern) { return [string]$Value }
    return 'other'
}
function Get-SafeTool($Name) {
    if ($BuiltinTools -ccontains $Name) { return [string]$Name }
    if ([string]$Name -like 'mcp__*') { return 'mcp-tool' }
    return 'other-tool'
}
function Get-SafeModel($Name) {
    if ($Name -eq '<synthetic>' -or $Name -eq 'synthetic-model') { return [string]$Name }
    if ([string]$Name -cmatch '^claude-[a-z0-9.\-]{1,60}(\[[a-z0-9]+\])?$') { return [string]$Name }
    return 'other-model'
}
function ConvertTo-UtcTime($Value) {
    if ($Value -is [datetime]) { return $Value.ToUniversalTime() }
    if ($Value -is [datetimeoffset]) { return $Value.UtcDateTime }
    if ($Value -is [string] -and $Value) {
        $d = [datetimeoffset]::MinValue
        $style = [Globalization.DateTimeStyles]::AssumeUniversal
        if ([datetimeoffset]::TryParse($Value, [Globalization.CultureInfo]::InvariantCulture, $style, [ref]$d)) { return $d.UtcDateTime }
    }
    return $null
}
function Get-Files([string]$Root) {
    $errs = @()
    $files = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue -ErrorVariable errs)
    return [pscustomobject]@{ Files = $files; Errors = @($errs).Count }
}
function Get-Summary($Files) {
    $list = @($Files | Where-Object { $null -ne $_ })
    $o = [ordered]@{ files = $list.Count; bytes = 0; oldest = $null; newest = $null }
    if ($list.Count) {
        $o.bytes = [long](($list | Measure-Object -Property Length -Sum).Sum)
        $s = @($list | Sort-Object LastWriteTimeUtc)
        $o.oldest = $s[0].LastWriteTimeUtc.ToString('yyyy-MM-dd')
        $o.newest = $s[-1].LastWriteTimeUtc.ToString('yyyy-MM-dd')
    }
    return $o
}
function Get-Extensions($Files) {
    $m = New-Map
    foreach ($f in $Files) { Add-Count $m (Get-SafeValue $f.Extension.ToLowerInvariant() '^\.[a-z0-9]{1,8}$') }
    return (ConvertTo-Sorted $m)
}
function Get-Stats($Values) {
    $a = @($Values | Sort-Object)
    if ($a.Count -eq 0) { return [ordered]@{ count = 0 } }
    return [ordered]@{
        count  = $a.Count
        median = $a[[int][math]::Floor(($a.Count - 1) * 0.5)]
        p95    = $a[[int][math]::Floor(($a.Count - 1) * 0.95)]
        max    = $a[$a.Count - 1]
    }
}
function Open-SharedReader([string]$Path) {
    $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
    $fs = New-Object System.IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, $share)
    return (New-Object System.IO.StreamReader($fs, [Text.Encoding]::UTF8))
}
function Test-EndsWithNewline([string]$Path) {
    $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
    $fs = New-Object System.IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, $share)
    try {
        if ($fs.Length -eq 0) { return $true }
        [void]$fs.Seek(-1, [IO.SeekOrigin]::End)
        return ($fs.ReadByte() -eq 10)
    } finally { $fs.Dispose() }
}

# ---------- locations ----------
$userHome = $env:USERPROFILE
if (-not $userHome) { $userHome = $HOME }
$fixtureMode = [bool]$TranscriptRoot
if ($ClaudeHome) { $claudeDir = $ClaudeHome }
elseif ($env:CLAUDE_CONFIG_DIR) { $claudeDir = $env:CLAUDE_CONFIG_DIR }
else { $claudeDir = Join-Path $userHome '.claude' }
if ($fixtureMode) {
    $projectsRoot = (Resolve-Path -LiteralPath $TranscriptRoot -ErrorAction Stop).ProviderPath
    $SkipDesktop = $true
} else {
    $projectsRoot = Join-Path $claudeDir 'projects'
}

$report = [ordered]@{
    report_schema  = 'agent-profiler.discovery/1'
    script_version = $ScriptVersion
    generated_date = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd')
    fixture_mode   = $fixtureMode
    mode           = [ordered]@{ full = [bool]$Full; sample_files = $SampleFiles; max_lines_per_file = $MaxLinesPerFile }
    powershell     = [string]$PSVersionTable.PSVersion
    os             = [string][Environment]::OSVersion.Platform
}

# ---------- transcript inventory (metadata only) ----------
$mains = @(); $subs = @(); $setAside = @(); $toolResults = @(); $memoryFiles = @(); $otherFiles = @()
$inventoryErrors = 0
if (Test-Path -LiteralPath $projectsRoot) {
    $rootFull = (Resolve-Path -LiteralPath $projectsRoot).ProviderPath.TrimEnd('\', '/')
    $inv = Get-Files $rootFull
    $inventoryErrors = $inv.Errors
    foreach ($f in $inv.Files) {
        $rel = $f.FullName.Substring($rootFull.Length).TrimStart('\', '/')
        $parts = @($rel -split '[\\/]')
        $projectDir = '<root>'
        if ($parts.Count -ge 2) { $projectDir = $parts[0] }
        $item = [pscustomobject]@{
            File = $f; Project = $projectDir; Session = $f.BaseName
            FullName = $f.FullName; Length = $f.Length; LastWriteTimeUtc = $f.LastWriteTimeUtc; Extension = $f.Extension
        }
        $subIndex = [array]::IndexOf($parts, 'subagents')
        if ($subIndex -gt 0 -and $f.Extension -eq '.jsonl') { $item.Session = $parts[$subIndex - 1]; $subs += $item }
        elseif ($parts -contains 'tool-results') { $toolResults += $item }
        elseif ($parts -contains 'memory') { $memoryFiles += $item }
        elseif ($f.Name -match '\.(orphaned|superseded)-') { $item.Session = ($f.Name -split '\.')[0]; $setAside += $item }
        elseif ($f.Extension -eq '.jsonl') { $mains += $item }
        else { $otherFiles += $item }
    }
}
$mainIds = New-Set
foreach ($m in $mains) { [void]$mainIds.Add($m.Session) }
$byMonth = New-Map
foreach ($m in $mains) { Add-Count $byMonth $m.LastWriteTimeUtc.ToString('yyyy-MM') }
$parentsWithSubs = New-Set
$subsWithoutParent = 0
foreach ($s in $subs) {
    [void]$parentsWithSubs.Add($s.Session)
    if (-not $mainIds.Contains($s.Session)) { $subsWithoutParent++ }
}
$report.claude_code = [ordered]@{
    projects_root_present = (Test-Path -LiteralPath $projectsRoot)
    unreadable_paths      = $inventoryErrors
    main_transcripts      = (Get-Summary $mains)
    subagent_transcripts  = (Get-Summary $subs)
    set_aside_transcripts = (Get-Summary $setAside)
    tool_result_files     = (Get-Summary $toolResults)
    project_memory_files  = (Get-Summary $memoryFiles)
    other_files           = (Get-Summary $otherFiles)
    main_by_month         = (ConvertTo-Sorted $byMonth)
    sessions_with_subagent_files      = $parentsWithSubs.Count
    subagent_files_without_parent     = $subsWithoutParent
}

# ---------- choose the content sample ----------
$sortedMains = @($mains | Sort-Object LastWriteTimeUtc -Descending)
if ($Full -or $sortedMains.Count -le $SampleFiles) {
    $chosen = $sortedMains
} else {
    $newestCount = [int][math]::Ceiling($SampleFiles * 0.75)
    $chosen = @($sortedMains[0..($newestCount - 1)])
    $rest = @($sortedMains[$newestCount..($sortedMains.Count - 1)])
    $want = $SampleFiles - $newestCount
    if ($want -gt 0) {
        $step = $rest.Count / $want
        for ($i = 0; $i -lt $want; $i++) { $chosen += $rest[[int][math]::Floor($i * $step)] }
    }
}
$chosenIds = New-Set
foreach ($c in $chosen) { [void]$chosenIds.Add($c.Session) }
$work = @()
$work += @($chosen | Sort-Object LastWriteTimeUtc | ForEach-Object { [pscustomobject]@{ Item = $_; Kind = 'main' } })
$work += @($subs | Where-Object { $Full -or $chosenIds.Contains($_.Session) } | ForEach-Object { [pscustomobject]@{ Item = $_; Kind = 'subagent' } })
$work += @($setAside | Where-Object { $Full -or $chosenIds.Contains($_.Session) } | ForEach-Object { [pscustomobject]@{ Item = $_; Kind = 'set_aside' } })

# ---------- schema and usage sample ----------
$recordTypes = New-Map; $topKeys = New-Map; $messageKeys = New-Map; $usageKeys = New-Map
$blockTypes = New-Map; $subtypes = New-Map; $resultKeys = New-Map; $versions = New-Map
$entrypoints = New-Map; $compaction = New-Map; $compactKeys = New-Map; $errorsFound = New-Map
$durationFields = New-Map; $linkFields = New-Map; $keysByType = @{}
$msgs = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)
$calls = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)
$results = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)
$uuidFile = New-Object 'System.Collections.Generic.Dictionary[string,int]' ([StringComparer]::Ordinal)
$spawnAgentIds = New-Set
$sessionStats = @()
$naive = @{ input_tokens = [long]0; output_tokens = [long]0; cache_read_input_tokens = [long]0; cache_creation_input_tokens = [long]0 }
$lines = 0; $unparseable = 0; $trailing = 0; $oversized = 0; $unreadableFiles = 0; $truncatedFiles = 0
$linesWithUsage = 0; $uuidRepeats = 0; $sidechainInMain = 0; $fileIndex = 0

foreach ($w in $work) {
    $fileIndex++
    $path = $w.Item.FullName
    $stat = [pscustomobject]@{
        Kind = $w.Kind; Project = $w.Item.Project; Session = $w.Item.Session
        First = $null; Last = $null; Cwds = (New-Set); Branch = $false; Assignment = $false; Entry = 'not_recorded'
    }
    $reader = $null
    try {
        $reader = Open-SharedReader $path
        $count = 0
        $pendingFailure = $false
        while ($true) {
            $line = $reader.ReadLine()
            if ($null -eq $line) { break }
            if (-not $Full -and $count -ge $MaxLinesPerFile) { $truncatedFiles++; break }
            # A parse failure counts as "unparseable" only once we know another line follows it.
            if ($pendingFailure) { $unparseable++; $pendingFailure = $false }
            $count++; $lines++
            if ($line.Trim().Length -eq 0) { continue }
            if ($line.Length -gt $MaxLineChars) { $oversized++; continue }
            try { $r = ConvertFrom-Json -InputObject $line -ErrorAction Stop } catch { $pendingFailure = $true; continue }
            if ($r -isnot [System.Management.Automation.PSCustomObject]) { $pendingFailure = $true; continue }

            $type = Get-SafeName (Get-Prop $r 'type')
            Add-Count $recordTypes $type
            if (-not $keysByType.ContainsKey($type)) { $keysByType[$type] = New-Set }
            foreach ($k in (Get-Names $r)) {
                $safe = Get-SafeName $k
                Add-Count $topKeys $safe
                [void]$keysByType[$type].Add($safe)
            }

            $ts = ConvertTo-UtcTime (Get-Prop $r 'timestamp')
            if ($null -ne $ts) {
                if ($null -eq $stat.First -or $ts -lt $stat.First) { $stat.First = $ts }
                if ($null -eq $stat.Last -or $ts -gt $stat.Last) { $stat.Last = $ts }
            }
            $cwd = Get-Prop $r 'cwd'
            if ($cwd) { [void]$stat.Cwds.Add([string]$cwd) }
            if (Get-Prop $r 'gitBranch') { $stat.Branch = $true }
            $version = Get-Prop $r 'version'
            $safeVersion = $null
            if ($version) { $safeVersion = Get-SafeValue $version '^\d{1,3}\.\d{1,3}\.\d{1,5}$'; Add-Count $versions $safeVersion }
            $entry = Get-Prop $r 'entrypoint'
            if ($entry) { $stat.Entry = Get-SafeValue $entry '^[a-z][a-z0-9_\-]{0,30}$'; Add-Count $entrypoints $stat.Entry }

            $uuid = Get-Prop $r 'uuid'
            if ($uuid) {
                if ($uuidFile.ContainsKey([string]$uuid)) { if ($uuidFile[[string]$uuid] -ne $fileIndex) { $uuidRepeats++ } }
                else { $uuidFile[[string]$uuid] = $fileIndex }
            }

            $subtype = Get-Prop $r 'subtype'
            if ($subtype) { Add-Count $subtypes (Get-SafeName $subtype) }
            if ($type -eq 'summary') { Add-Count $compaction 'record_type_summary' }
            if ((Get-Prop $r 'isCompactSummary') -eq $true) { Add-Count $compaction 'isCompactSummary' }
            if ([string]$subtype -match 'compact') { Add-Count $compaction ('subtype_' + (Get-SafeName $subtype)) }
            $meta = Get-Prop $r 'compactMetadata'
            if ($meta) { Add-Count $compaction 'compactMetadata'; foreach ($k in (Get-Names $meta)) { Add-Count $compactKeys (Get-SafeName $k) } }

            if ((Get-Prop $r 'isApiErrorMessage') -eq $true) { Add-Count $errorsFound 'isApiErrorMessage' }
            if ($subtype -eq 'api_error') { Add-Count $errorsFound 'subtype_api_error' }
            if ($null -ne (Get-Prop $r 'retryAttempt')) { Add-Count $errorsFound 'retryAttempt' }
            if ($null -ne (Get-Prop $r 'durationMs')) { Add-Count $durationFields 'record.durationMs' }

            foreach ($name in @('agentId','parentUuid','parentToolUseID','toolUseID','sourceToolUseID','sourceToolAssistantUUID')) {
                if ($null -ne (Get-Prop $r $name)) { Add-Count $linkFields $name }
            }
            $sidechain = ((Get-Prop $r 'isSidechain') -eq $true)
            if ($sidechain) { Add-Count $linkFields 'isSidechain_true'; if ($w.Kind -eq 'main') { $sidechainInMain++ } }

            $toolResult = Get-Prop $r 'toolUseResult'
            if ($toolResult -is [System.Management.Automation.PSCustomObject]) {
                foreach ($k in (Get-Names $toolResult)) { Add-Count $resultKeys (Get-SafeName $k) }
                foreach ($name in @('durationMs','totalDurationMs')) {
                    if ($null -ne (Get-Prop $toolResult $name)) { Add-Count $durationFields ('toolUseResult.' + $name) }
                }
                $agentId = Get-Prop $toolResult 'agentId'
                if ($agentId) { [void]$spawnAgentIds.Add([string]$agentId) }
            }

            $msg = Get-Prop $r 'message'
            if ($msg -isnot [System.Management.Automation.PSCustomObject]) { continue }
            foreach ($k in (Get-Names $msg)) { Add-Count $messageKeys (Get-SafeName $k) }
            $content = Get-Prop $msg 'content'
            $texts = @()
            if ($content -is [string]) { $texts += $content; Add-Count $blockTypes 'plain_string' }
            else {
                foreach ($b in @($content)) {
                    if ($null -eq $b) { continue }
                    $bt = Get-Prop $b 'type'
                    Add-Count $blockTypes (Get-SafeName $bt)
                    if ($bt -eq 'text') { $texts += [string](Get-Prop $b 'text') }
                    elseif ($bt -eq 'tool_use') {
                        $id = [string](Get-Prop $b 'id')
                        if ($id -and -not $calls.ContainsKey($id)) { $calls[$id] = @{ Name = (Get-SafeTool (Get-Prop $b 'name')); Time = $ts } }
                    }
                    elseif ($bt -eq 'tool_result') {
                        $id = [string](Get-Prop $b 'tool_use_id')
                        if ($id -and -not $results.ContainsKey($id)) { $results[$id] = @{ Error = ((Get-Prop $b 'is_error') -eq $true); Time = $ts } }
                    }
                }
            }
            if ($type -eq 'user' -and -not $stat.Assignment) {
                foreach ($t in $texts) { if ($t -cmatch '\b[A-Z]{2,5}\.\d{2}(\.\d{2})?\b') { $stat.Assignment = $true; break } }
            }

            $usage = Get-Prop $msg 'usage'
            if ($null -eq $usage) { continue }
            $linesWithUsage++
            foreach ($k in (Get-Names $usage)) { Add-Count $usageKeys (Get-SafeName $k) }
            $values = @{}
            foreach ($name in @($naive.Keys)) {
                $v = Get-Prop $usage $name
                if ($null -eq $v) { $v = 0 }
                $values[$name] = [long]$v
                $naive[$name] += [long]$v
            }
            $messageId = [string](Get-Prop $msg 'id')
            $requestId = [string](Get-Prop $r 'requestId')
            if (-not $messageId) { $messageId = 'no-id-' + [string]$uuid }
            $key = $messageId + '|' + $requestId
            if (-not $msgs.ContainsKey($key)) {
                $msgs[$key] = @{
                    Lines = 0; Outputs = (New-Set); Stop = $false; Best = $null; BestStop = $false
                    File = $fileIndex; OtherFile = $false; NoRequestId = (-not $requestId); Sidechain = $sidechain
                    Entry = $stat.Entry; Version = $safeVersion; Model = (Get-SafeModel (Get-Prop $msg 'model'))
                    Session = ($w.Item.Session); StopReason = $null
                }
            }
            $m = $msgs[$key]
            $m.Lines++
            if ($m.File -ne $fileIndex) { $m.OtherFile = $true }
            [void]$m.Outputs.Add([string]$values.output_tokens)
            $stopReason = Get-Prop $msg 'stop_reason'
            $hasStop = [bool]$stopReason
            if ($hasStop) { $m.Stop = $true; $m.StopReason = Get-SafeValue $stopReason '^[a-z_]{1,30}$' }
            if ($null -eq $m.Best -or ($hasStop -and -not $m.BestStop) -or
                ($hasStop -eq $m.BestStop -and $values.output_tokens -gt $m.Best.output_tokens)) {
                $m.Best = $values; $m.BestStop = $hasStop
            }
        }
        if ($pendingFailure) {
            if (Test-EndsWithNewline $path) { $unparseable++ } else { $trailing++ }
        }
    } catch {
        $unreadableFiles++
    } finally {
        if ($reader) { $reader.Dispose() }
    }
    $sessionStats += $stat
}

# ---------- aggregate ----------
$dedup = @{ input_tokens = [long]0; output_tokens = [long]0; cache_read_input_tokens = [long]0; cache_creation_input_tokens = [long]0 }
$models = New-Map; $stopReasons = New-Map; $context = @()
$byEntry = @{}; $byVersion = @{}
$multiLine = 0; $differs = 0; $noStop = 0; $noRequestId = 0; $crossFile = 0; $sidechainResponses = 0
foreach ($m in $msgs.get_Values()) {
    foreach ($name in @($dedup.Keys)) { $dedup[$name] += $m.Best[$name] }
    Add-Count $models $m.Model
    if ($m.StopReason) { Add-Count $stopReasons $m.StopReason }
    if ($m.Lines -gt 1) { $multiLine++ }
    if ($m.Outputs.Count -gt 1) { $differs++ }
    if (-not $m.Stop) { $noStop++ }
    if ($m.NoRequestId) { $noRequestId++ }
    if ($m.OtherFile) { $crossFile++ }
    if ($m.Sidechain) { $sidechainResponses++ }
    $context += ($m.Best.input_tokens + $m.Best.cache_read_input_tokens + $m.Best.cache_creation_input_tokens)
    foreach ($pair in @(@($byEntry, $m.Entry), @($byVersion, [string]$m.Version))) {
        $table = $pair[0]; $k = $pair[1]
        if (-not $k) { $k = 'not_recorded' }
        if (-not $table.ContainsKey($k)) { $table[$k] = [ordered]@{ responses = 0; without_stop_reason = 0 } }
        $table[$k].responses++
        if (-not $m.Stop) { $table[$k].without_stop_reason++ }
    }
}

$callsByName = New-Map; $pairSeconds = @(); $withoutResult = 0; $resultErrors = 0; $orphanResults = 0
foreach ($entryPair in $calls.GetEnumerator()) {
    Add-Count $callsByName $entryPair.Value.Name
    if ($results.ContainsKey($entryPair.Key)) {
        $end = $results[$entryPair.Key].Time; $start = $entryPair.Value.Time
        if ($null -ne $end -and $null -ne $start) { $pairSeconds += [math]::Round(($end - $start).TotalSeconds, 2) }
    } else { $withoutResult++ }
}
foreach ($entryPair in $results.GetEnumerator()) {
    if ($entryPair.Value.Error) { $resultErrors++ }
    if (-not $calls.ContainsKey($entryPair.Key)) { $orphanResults++ }
}

$subMatched = 0
foreach ($s in $subs) {
    $agentName = $s.File.BaseName -replace '^agent-', ''
    if ($spawnAgentIds.Contains($agentName)) { $subMatched++ }
}

$mainStats = @($sessionStats | Where-Object { $_.Kind -eq 'main' })
$durations = @($mainStats | Where-Object { $null -ne $_.First } | ForEach-Object { [math]::Round(($_.Last - $_.First).TotalMinutes, 1) })
$sessionsByEntry = New-Map
foreach ($s in $mainStats) { Add-Count $sessionsByEntry $s.Entry }

$byTypeOut = [ordered]@{}
foreach ($k in ($keysByType.Keys | Sort-Object)) { $byTypeOut[$k] = @($keysByType[$k] | Sort-Object) }

$report.schema_sample = [ordered]@{
    files_read = $work.Count; main_files_read = $mainStats.Count; lines_read = $lines
    files_cut_at_line_limit = $truncatedFiles; unreadable_files = $unreadableFiles
    unparseable_lines = $unparseable; incomplete_trailing_lines = $trailing; oversized_lines_skipped = $oversized
    record_types = (ConvertTo-Sorted $recordTypes)
    top_level_keys = (ConvertTo-Sorted $topKeys)
    keys_by_record_type = $byTypeOut
    message_keys = (ConvertTo-Sorted $messageKeys)
    usage_keys = (ConvertTo-Sorted $usageKeys)
    content_block_types = (ConvertTo-Sorted $blockTypes)
    system_subtypes = (ConvertTo-Sorted $subtypes)
    tool_use_result_keys = (ConvertTo-Sorted $resultKeys)
    versions = (ConvertTo-Sorted $versions)
    entrypoints = (ConvertTo-Sorted $entrypoints)
    models_by_response = (ConvertTo-Sorted $models)
}
$report.tokens = [ordered]@{
    note = 'Transcript figures from the files read only. Not validated against any other source.'
    lines_with_usage = $linesWithUsage
    unique_responses = $msgs.get_Count()
    responses_on_multiple_lines = $multiLine
    responses_with_differing_output_tokens = $differs
    responses_without_stop_reason = $noStop
    responses_without_request_id = $noRequestId
    responses_seen_in_more_than_one_file = $crossFile
    records_with_uuid_seen_in_another_file = $uuidRepeats
    sidechain_responses = $sidechainResponses
    naive_line_sum = $naive
    deduplicated_sum = $dedup
    stop_reasons = (ConvertTo-Sorted $stopReasons)
    by_entrypoint = $byEntry
    by_version = $byVersion
}
$report.tools = [ordered]@{
    calls_by_name = (ConvertTo-Sorted $callsByName)
    results = $results.get_Count()
    error_results = $resultErrors
    calls_without_result = $withoutResult
    results_without_call = $orphanResults
    explicit_duration_fields = (ConvertTo-Sorted $durationFields)
    call_to_result_seconds_from_timestamps = (Get-Stats $pairSeconds)
}
$report.sessions = [ordered]@{
    duration_minutes_first_to_last = (Get-Stats $durations)
    with_more_than_one_cwd = @($mainStats | Where-Object { $_.Cwds.Count -gt 1 }).Count
    with_no_cwd = @($mainStats | Where-Object { $_.Cwds.Count -eq 0 }).Count
    with_git_branch = @($mainStats | Where-Object { $_.Branch }).Count
    with_assignment_style_id_in_user_text = @($mainStats | Where-Object { $_.Assignment }).Count
    by_entrypoint = (ConvertTo-Sorted $sessionsByEntry)
    total_input_tokens_per_request = (Get-Stats $context)
}
$report.agents = [ordered]@{
    linkage_fields = (ConvertTo-Sorted $linkFields)
    sidechain_records_in_main_files = $sidechainInMain
    spawn_result_agent_ids = $spawnAgentIds.Count
    subagent_files_matched_to_a_spawn_result = $subMatched
}
$report.compaction = [ordered]@{ markers = (ConvertTo-Sorted $compaction); metadata_keys = (ConvertTo-Sorted $compactKeys) }
$report.errors_and_retries = [ordered]@{ markers = (ConvertTo-Sorted $errorsFound); tool_error_results = $resultErrors }

# ---------- projects (pseudonyms) ----------
$allProjects = @($mains + $subs | Group-Object Project | Sort-Object { ($_.Group | Sort-Object LastWriteTimeUtc | Select-Object -Last 1).LastWriteTimeUtc } -Descending)
$projectRows = @(); $mapRows = @(); $n = 0
foreach ($g in $allProjects) {
    $n++
    $id = 'project-{0:000}' -f $n
    $cwds = New-Set
    foreach ($s in ($mainStats | Where-Object { $_.Project -ceq $g.Name })) { foreach ($c in $s.Cwds) { [void]$cwds.Add($c) } }
    $git = 'unknown'
    if ($cwds.Count -and -not $fixtureMode) {
        $git = $false
        foreach ($c in $cwds) {
            if ($c.StartsWith('\\')) { continue }
            try {
                $dotGit = [IO.Path]::Combine($c, '.git')
                if ([IO.Directory]::Exists($dotGit) -or [IO.File]::Exists($dotGit)) { $git = $true }
            } catch { }
        }
    }
    $summary = Get-Summary $g.Group
    $projectRows += [ordered]@{
        id = $id
        main_sessions = @($mains | Where-Object { $_.Project -ceq $g.Name }).Count
        subagent_files = @($subs | Where-Object { $_.Project -ceq $g.Name }).Count
        bytes = $summary.bytes; oldest = $summary.oldest; newest = $summary.newest
        distinct_cwd_in_sample = $cwds.Count
        a_recorded_cwd_is_a_git_root = $git
    }
    foreach ($c in $cwds) { $mapRows += [pscustomobject]@{ id = $id; folder = $g.Name; cwd = $c } }
}
$report.projects = @($projectRows)

# ---------- settings, other Claude Code folders ----------
if (-not $fixtureMode) {
    $settings = [ordered]@{ user_settings_file = $false; cleanupPeriodDays = 'not set'; desktopSessionCleanupPeriodDays = 'not set'
        hooks_configured = $false; setting_env_names = @(); process_env_names = @(); managed_settings_file = $false }
    $settings.process_env_names = @(Get-ChildItem Env: | Where-Object { $_.Name -cmatch $SettingNamePattern } | ForEach-Object { $_.Name } | Sort-Object)
    if ($env:ProgramFiles) { $settings.managed_settings_file = Test-Path -LiteralPath (Join-Path $env:ProgramFiles 'ClaudeCode\managed-settings.json') }
    $settingsPath = Join-Path $claudeDir 'settings.json'
    if (Test-Path -LiteralPath $settingsPath) {
        $settings.user_settings_file = $true
        try {
            $json = ConvertFrom-Json -InputObject (Get-Content -LiteralPath $settingsPath -Raw -Encoding UTF8) -ErrorAction Stop
            foreach ($name in @('cleanupPeriodDays','desktopSessionCleanupPeriodDays')) {
                $v = Get-Prop $json $name
                if ($null -ne $v) { $settings[$name] = Get-SafeValue $v '^\d{1,6}$' }
            }
            $settings.hooks_configured = ($null -ne (Get-Prop $json 'hooks'))
            $settings.setting_env_names = @(Get-Names (Get-Prop $json 'env') | Where-Object { $_ -cmatch $SettingNamePattern } | Sort-Object)
        } catch { $settings.user_settings_file = 'unreadable' }
    }
    $report.settings = $settings

    $folders = [ordered]@{}
    foreach ($name in @('debug','telemetry','usage-data','file-history','tasks','sessions')) {
        $p = Join-Path $claudeDir $name
        if (Test-Path -LiteralPath $p) { $folders[$name] = Get-Summary (Get-Files $p).Files } else { $folders[$name] = 'absent' }
    }
    foreach ($name in @('history.jsonl','stats-cache.json')) {
        $p = Join-Path $claudeDir $name
        if (Test-Path -LiteralPath $p) { $folders[$name] = Get-Summary @(Get-Item -LiteralPath $p -Force) } else { $folders[$name] = 'absent' }
    }
    $statsPath = Join-Path $claudeDir 'stats-cache.json'
    if (Test-Path -LiteralPath $statsPath) {
        try {
            $json = ConvertFrom-Json -InputObject (Get-Content -LiteralPath $statsPath -Raw -Encoding UTF8) -ErrorAction Stop
            $folders['stats_cache_keys'] = @(Get-Names $json | ForEach-Object { Get-SafeName $_ } | Sort-Object)
        } catch { $folders['stats_cache_keys'] = 'unreadable' }
    }
    $report.claude_home_other = $folders
    $report.never_opened = @('.credentials.json','.claude.json','backups','shell-snapshots','session-env')
}

# ---------- Claude Desktop ----------
if (-not $SkipDesktop) {
    $bases = [ordered]@{}
    if ($env:APPDATA) { $bases['appdata'] = Join-Path $env:APPDATA 'Claude' }
    if ($env:LOCALAPPDATA) {
        $i = 0
        $packages = Join-Path $env:LOCALAPPDATA 'Packages'
        Get-ChildItem -LiteralPath $packages -Directory -Filter '*Claude*' -ErrorAction SilentlyContinue | ForEach-Object {
            $i++; $bases["msix$i"] = Join-Path $_.FullName 'LocalCache\Roaming\Claude'
        }
    }
    $transcriptIds = New-Set
    foreach ($m in $mains) { [void]$transcriptIds.Add($m.Session) }
    $desktop = [ordered]@{}
    foreach ($label in $bases.Keys) {
        $base = $bases[$label]
        if (-not (Test-Path -LiteralPath $base)) { $desktop[$label] = 'absent'; continue }
        $d = [ordered]@{}

        $indexRoot = Join-Path $base 'claude-code-sessions'
        if (Test-Path -LiteralPath $indexRoot) {
            $files = @((Get-Files $indexRoot).Files)
            $keys = New-Map; $idKeys = New-Map; $matched = 0; $bad = 0
            foreach ($f in ($files | Where-Object { $_.Extension -eq '.json' -and $_.Length -lt 1048576 })) {
                try { $json = ConvertFrom-Json -InputObject (Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8) -ErrorAction Stop } catch { $bad++; continue }
                $hit = $false
                foreach ($k in (Get-Names $json)) {
                    Add-Count $keys (Get-SafeName $k)
                    $v = Get-Prop $json $k
                    if ($v -is [string] -and $transcriptIds.Contains($v)) { Add-Count $idKeys (Get-SafeName $k); $hit = $true }
                }
                if ($hit) { $matched++ }
            }
            $d['code_session_index'] = [ordered]@{ summary = (Get-Summary $files); extensions = (Get-Extensions $files)
                json_keys = (ConvertTo-Sorted $keys); unparseable = $bad
                entries_pointing_to_a_transcript = $matched; keys_that_hold_a_transcript_id = (ConvertTo-Sorted $idKeys) }
        } else { $d['code_session_index'] = 'absent' }

        $coworkRoot = Join-Path $base 'local-agent-mode-sessions'
        if (Test-Path -LiteralPath $coworkRoot) {
            $files = @((Get-Files $coworkRoot).Files)
            $jsonl = @($files | Where-Object { $_.Extension -eq '.jsonl' })
            $types = New-Map; $keys = New-Map; $usageCount = 0
            foreach ($f in ($jsonl | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 10)) {
                $reader = $null
                try {
                    $reader = Open-SharedReader $f.FullName
                    for ($i = 0; $i -lt 500; $i++) {
                        $line = $reader.ReadLine()
                        if ($null -eq $line) { break }
                        if ($line.Length -gt $MaxLineChars -or $line.Trim().Length -eq 0) { continue }
                        try { $r = ConvertFrom-Json -InputObject $line -ErrorAction Stop } catch { continue }
                        Add-Count $types (Get-SafeName (Get-Prop $r 'type'))
                        foreach ($k in (Get-Names $r)) { Add-Count $keys (Get-SafeName $k) }
                        if ($null -ne (Get-Prop (Get-Prop $r 'message') 'usage')) { $usageCount++ }
                    }
                } catch { } finally { if ($reader) { $reader.Dispose() } }
            }
            $d['cowork'] = [ordered]@{ summary = (Get-Summary $files); extensions = (Get-Extensions $files)
                jsonl_files = $jsonl.Count; sampled_record_types = (ConvertTo-Sorted $types)
                sampled_top_level_keys = (ConvertTo-Sorted $keys); sampled_lines_with_usage = $usageCount }
        } else { $d['cowork'] = 'absent' }

        $logRoot = Join-Path $base 'logs'
        if (Test-Path -LiteralPath $logRoot) { $d['diagnostic_logs'] = Get-Summary (Get-Files $logRoot).Files } else { $d['diagnostic_logs'] = 'absent' }
        $desktop[$label] = $d
    }
    $report.claude_desktop = $desktop
}

# ---------- write ----------
$outPath = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($OutFile)
$utf8 = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText($outPath, (ConvertTo-Json -InputObject $report -Depth 10), $utf8)
if ($ProjectMapPath) {
    $mapRows | Export-Csv -LiteralPath $PSCmdlet.GetUnresolvedProviderPathFromPSPath($ProjectMapPath) -NoTypeInformation -Encoding UTF8
    Write-Host 'Project map written. It contains real folder paths: keep it private.'
}
Write-Host ''
Write-Host ("Main transcripts : {0}" -f $mains.Count)
Write-Host ("Subagent files   : {0}" -f $subs.Count)
Write-Host ("Files read       : {0}" -f $work.Count)
Write-Host ("Unique responses : {0}" -f $msgs.get_Count())
Write-Host ("Report           : {0}" -f $outPath)
Write-Host 'Open and read the report before sharing it.'
