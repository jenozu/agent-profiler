#requires -Version 5.1
<#
.SYNOPSIS
  Copy-only, incremental local archive of Claude Code transcripts, with SHA-256 verification.

.DESCRIPTION
  Never changes or deletes anything in the source. Never deletes from the archive: a file that was rewritten
  keeps its old copy under "versions". Refuses cloud-synced folders and Git working trees as destinations.
  The archive contains conversations, code and possibly secrets, unencrypted. Use disk encryption (BitLocker).

.PARAMETER Verify
  Re-hash every archived file against the latest manifest. Copies nothing.

.EXAMPLE
  .\scripts\Backup-ClaudeTranscripts.ps1 -WhatIf
.EXAMPLE
  .\scripts\Backup-ClaudeTranscripts.ps1
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$Source,
    [string]$Destination,
    [switch]$Verify,
    [switch]$AllowSyncedFolder
)
$ErrorActionPreference = 'Stop'
$userHome = $env:USERPROFILE; if (-not $userHome) { $userHome = $HOME }
if (-not $Source) {
    if ($env:CLAUDE_CONFIG_DIR) { $Source = Join-Path $env:CLAUDE_CONFIG_DIR 'projects' }
    else { $Source = Join-Path $userHome (Join-Path '.claude' 'projects') }
}
if (-not $Destination) {
    if (-not $env:LOCALAPPDATA) { throw 'Give -Destination.' }
    $Destination = Join-Path $env:LOCALAPPDATA 'AgentProfiler\transcript-archive'
}
$Source = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Source).TrimEnd('\', '/')
$Destination = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Destination).TrimEnd('\', '/')
$sep = [IO.Path]::DirectorySeparatorChar

function Test-Under([string]$Child, [string]$Parent) {
    return ($Child + $sep).StartsWith($Parent + $sep, [StringComparison]::OrdinalIgnoreCase)
}
if ((Test-Under $Destination $Source) -or (Test-Under $Source $Destination)) { throw 'Source and destination must not contain each other.' }
if (-not $AllowSyncedFolder) {
    foreach ($root in @($env:OneDrive, $env:OneDriveCommercial, $env:OneDriveConsumer)) {
        if ($root -and (Test-Under $Destination $root.TrimEnd('\'))) { throw 'Destination is inside OneDrive. Choose a local folder.' }
    }
    if ($Destination -match '[\\/](Dropbox|Google Drive|iCloudDrive|OneDrive[^\\/]*)([\\/]|$)') { throw 'Destination looks cloud-synced. Choose a local folder.' }
}
$probe = $Destination
while ($probe) {
    if (Test-Path -LiteralPath (Join-Path $probe '.git')) { throw 'Destination is inside a Git working tree. Choose a folder outside any repository.' }
    $probe = Split-Path -Parent $probe
}

# SHA-256 of the first $Length bytes (whole file when $Length is negative).
function Get-Sha256([string]$Path, [long]$Length = -1) {
    $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
    $fs = New-Object System.IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, $share)
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        if ($Length -lt 0) { $Length = $fs.Length }
        $buffer = New-Object byte[] 1048576
        $left = $Length
        while ($left -gt 0) {
            $want = [int][math]::Min([long]$buffer.Length, $left)
            $read = $fs.Read($buffer, 0, $want)
            if ($read -le 0) { break }
            [void]$sha.TransformBlock($buffer, 0, $read, $null, 0)
            $left -= $read
        }
        [void]$sha.TransformFinalBlock($buffer, 0, 0)
        return ([BitConverter]::ToString($sha.Hash) -replace '-', '').ToLowerInvariant()
    } finally { $sha.Dispose(); $fs.Dispose() }
}
function Copy-Shared([string]$From, [string]$To) {
    $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
    $in = New-Object System.IO.FileStream($From, [IO.FileMode]::Open, [IO.FileAccess]::Read, $share)
    try {
        $out = New-Object System.IO.FileStream($To, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try { $in.CopyTo($out) } finally { $out.Dispose() }
    } finally { $in.Dispose() }
}

$current = Join-Path $Destination 'current'
$manifests = Join-Path $Destination 'manifests'

if ($Verify) {
    $latest = Get-ChildItem -LiteralPath $manifests -Filter 'manifest-*.csv' | Sort-Object Name | Select-Object -Last 1
    if (-not $latest) { throw 'No manifest found.' }
    $bad = 0; $total = 0
    foreach ($row in (Import-Csv -LiteralPath $latest.FullName)) {
        $total++
        $path = Join-Path $current $row.relative_path
        if (-not (Test-Path -LiteralPath $path) -or (Get-Sha256 $path) -ne $row.sha256) { $bad++; Write-Warning "Failed: $($row.relative_path)" }
    }
    Write-Host "Verified $total files, $bad failed."
    if ($bad) { exit 1 }
    return
}

if (-not (Test-Path -LiteralPath $Source)) { throw "Source not found: $Source" }
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssfffZ')
$counts = @{ new = 0; appended = 0; replaced = 0; unchanged = 0; failed = 0 }

$previous = @{}
if (Test-Path -LiteralPath $manifests) {
    $latest = Get-ChildItem -LiteralPath $manifests -Filter 'manifest-*.csv' | Sort-Object Name | Select-Object -Last 1
    if ($latest) { foreach ($row in (Import-Csv -LiteralPath $latest.FullName)) { $previous[$row.relative_path] = $row } }
}

$files = @(Get-ChildItem -LiteralPath $Source -Recurse -File -Force -ErrorAction SilentlyContinue -ErrorVariable listErrors)
foreach ($f in $files) {
    $relative = $f.FullName.Substring($Source.Length).TrimStart('\', '/')
    $target = Join-Path $current $relative
    try {
        $action = 'new'
        if (Test-Path -LiteralPath $target) {
            $old = Get-Item -LiteralPath $target -Force
            if ($old.Length -eq $f.Length -and $old.LastWriteTimeUtc -eq $f.LastWriteTimeUtc) { $counts.unchanged++; continue }
            if ($f.Length -ge $old.Length -and (Get-Sha256 $f.FullName $old.Length) -eq (Get-Sha256 $target)) { $action = 'appended' }
            else { $action = 'replaced' }
        }
        if (-not $PSCmdlet.ShouldProcess($relative, "archive ($action)")) { $counts[$action]++; continue }

        New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
        $temp = $target + '.partial'
        Copy-Shared $f.FullName $temp
        $length = (Get-Item -LiteralPath $temp -Force).Length
        $hash = Get-Sha256 $temp
        # The source may have grown while copying; the copy must equal its first bytes.
        if ((Get-Sha256 $f.FullName $length) -ne $hash) { Remove-Item -LiteralPath $temp -Force; throw 'Source changed during copy; run again.' }
        if ($action -eq 'replaced') {
            $keep = Join-Path (Join-Path $Destination 'versions') (Join-Path $stamp $relative)
            New-Item -ItemType Directory -Path (Split-Path -Parent $keep) -Force | Out-Null
            Move-Item -LiteralPath $target -Destination $keep
        }
        Move-Item -LiteralPath $temp -Destination $target -Force
        (Get-Item -LiteralPath $target -Force).LastWriteTimeUtc = $f.LastWriteTimeUtc
        $previous[$relative] = [pscustomobject]@{ relative_path = $relative; bytes = $length; sha256 = $hash; archived_utc = $stamp }
        $counts[$action]++
    } catch {
        $counts.failed++
        Write-Warning "Could not archive $relative : $($_.Exception.Message)"
    }
}

if ($previous.Count -and $PSCmdlet.ShouldProcess($manifests, 'write manifest')) {
    New-Item -ItemType Directory -Path $manifests -Force | Out-Null
    $previous.Values | Sort-Object relative_path | Export-Csv -LiteralPath (Join-Path $manifests "manifest-$stamp.csv") -NoTypeInformation -Encoding UTF8
}
Write-Host ("Archive: {0}" -f $Destination)
Write-Host ("new {0}, appended {1}, replaced {2}, unchanged {3}, failed {4}, unreadable source paths {5}" -f `
    $counts.new, $counts.appended, $counts.replaced, $counts.unchanged, $counts.failed, @($listErrors).Count)
if ($counts.failed) { exit 1 }
