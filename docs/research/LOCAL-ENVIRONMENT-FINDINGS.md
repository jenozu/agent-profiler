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

## 4. Windows probe (for the next assignment)

Read-only. It prints counts, sizes, dates, record type names and field names. It does not print message text, file
paths, user names or IDs, and writes nothing. **It has not been run or syntax-checked on any PowerShell**; read it
before running, and check the output before sharing it.

```powershell
$cc = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
$roots = [ordered]@{
  'code-transcripts'   = Join-Path $cc 'projects'
  'desktop-code-index' = Join-Path $env:APPDATA 'Claude\claude-code-sessions'
  'desktop-cowork'     = Join-Path $env:APPDATA 'Claude\local-agent-mode-sessions'
}
$n = 0
Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Packages') -Directory -Filter '*Claude*' -ErrorAction SilentlyContinue |
  ForEach-Object {
    $n++
    $base = Join-Path $_.FullName 'LocalCache\Roaming\Claude'
    $roots["msix$n-code-index"] = Join-Path $base 'claude-code-sessions'
    $roots["msix$n-cowork"]     = Join-Path $base 'local-agent-mode-sessions'
  }

foreach ($label in $roots.Keys) {
  $root = $roots[$label]
  if (-not (Test-Path -LiteralPath $root)) { "$label : absent"; continue }
  $files = @(Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction SilentlyContinue)
  "$label : $($files.Count) files, $([math]::Round(($files | Measure-Object Length -Sum).Sum / 1MB, 1)) MB"
  $files | Group-Object Extension | ForEach-Object { "   ext '$($_.Name)': $($_.Count)" }
  if ($files.Count) {
    $s = $files | Sort-Object LastWriteTime
    "   oldest $($s[0].LastWriteTime.ToString('yyyy-MM-dd'))  newest $($s[-1].LastWriteTime.ToString('yyyy-MM-dd'))"
  }
  "   files under a 'subagents' folder: $(@($files | Where-Object { $_.Directory.Name -eq 'subagents' }).Count)"
}

# Schema sample: the five largest of the 30 newest transcripts, first 2000 lines each.
$sample = Get-ChildItem -LiteralPath $roots['code-transcripts'] -Recurse -File -Filter *.jsonl -ErrorAction SilentlyContinue |
  Sort-Object LastWriteTime -Descending | Select-Object -First 30 |
  Sort-Object Length -Descending | Select-Object -First 5
$keys = @{}; $types = @{}; $versions = @{}; $usageKeys = @{}; $msgs = @{}; $bad = 0
foreach ($f in $sample) {
  foreach ($line in (Get-Content -LiteralPath $f.FullName -TotalCount 2000 -Encoding UTF8)) {
    try { $r = $line | ConvertFrom-Json -ErrorAction Stop } catch { $bad++; continue }
    $r.PSObject.Properties.Name | ForEach-Object { $keys[$_] = 1 }
    if ($r.type) { $types[$r.type] = 1 + $types[$r.type] }
    if ($r.version) { $versions[[string]$r.version] = 1 }
    $u = $r.message.usage
    if ($u -and $r.message.id) {
      $u.PSObject.Properties.Name | ForEach-Object { $usageKeys[$_] = 1 }
      if (-not $msgs[$r.message.id]) { $msgs[$r.message.id] = @{ lines = 0; out = @{}; stop = $false } }
      $m = $msgs[$r.message.id]; $m.lines++; $m.out[[string]$u.output_tokens] = 1
      if ($r.message.stop_reason) { $m.stop = $true }
    }
  }
}
"sampled files: $(@($sample).Count); unparseable lines: $bad"
"top-level keys: $(($keys.Keys | Sort-Object) -join ', ')"
"usage keys: $(($usageKeys.Keys | Sort-Object) -join ', ')"
"versions: $(($versions.Keys | Sort-Object) -join ', ')"
$types.GetEnumerator() | Sort-Object Name | ForEach-Object { "type $($_.Name): $($_.Value)" }
"API responses: $($msgs.Count)"
"  on more than one line: $(@($msgs.Values | Where-Object { $_.lines -gt 1 }).Count)"
"  output_tokens differs between lines: $(@($msgs.Values | Where-Object { $_.out.Count -gt 1 }).Count)"
"  no line with stop_reason: $(@($msgs.Values | Where-Object { -not $_.stop }).Count)"
```

The last three numbers answer open question U-1, which decides how much the profiler can trust historical output
token counts.
