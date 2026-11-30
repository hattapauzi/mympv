<#
.SYNOPSIS
    Install mympv configuration files (mpv.conf, input.conf, scripts/, script-opts/) on Windows.

.PARAMETER Target
    Custom mpv config directory. Defaults to "$env:APPDATA\mpv".

.PARAMETER Symlink
    Create symbolic links to this repository instead of copying files.
    Requires Administrator privileges or Windows Developer Mode.

.PARAMETER NoBackup
    Skip backing up existing files before overwriting.

.EXAMPLE
    .\install.ps1

.EXAMPLE
    .\install.ps1 -Target "C:\mpv\portable_config"

.EXAMPLE
    .\install.ps1 -Symlink
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Target = (Join-Path $env:APPDATA "mpv"),
    [switch]$Symlink,
    [switch]$NoBackup
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($Target)) {
    Write-Error "Target directory cannot be empty or whitespace."
    exit 1
}

$ScriptDir = [System.IO.Path]::GetFullPath((Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath).TrimEnd('\', '/')

# Verify required source files exist
foreach ($required in @("mpv.conf", "input.conf", "scripts", "script-opts")) {
    $reqPath = Join-Path $ScriptDir $required
    if (-not (Test-Path -LiteralPath $reqPath)) {
        Write-Error "Expected '$required' in $ScriptDir"
        exit 1
    }
}

# Resolve target path relative to PowerShell's current directory and guard against self-overwrite
$TargetResolved = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine((Get-Location).ProviderPath, $Target)).TrimEnd('\', '/')
if (Test-Path -LiteralPath $TargetResolved -PathType Leaf) {
    Write-Error "Target path exists and is not a directory: $TargetResolved"
    exit 1
}
if (Test-Path -LiteralPath $TargetResolved -PathType Container) {
    $TargetReal = [System.IO.Path]::GetFullPath((Resolve-Path -LiteralPath $TargetResolved).ProviderPath).TrimEnd('\', '/')
    if ($TargetReal -ieq $ScriptDir) {
        Write-Error "Target directory cannot be the same as the repository directory ($ScriptDir)."
        exit 1
    }
}

$Target = $TargetResolved

$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$BackupDir = Join-Path $Target "backup-$Timestamp"
$script:BackedUp = $false

function Test-SameSymlinkTarget {
    param(
        [System.IO.FileSystemInfo]$Item,
        [string]$ExpectedSrc
    )
    if ($Item.LinkType -ne "SymbolicLink") {
        return $false
    }
    $linkTarget = $Item.Target
    if ($linkTarget -is [array]) {
        $linkTarget = $linkTarget[0]
    }
    if ([string]::IsNullOrEmpty($linkTarget)) {
        return $false
    }
    $normalizedLink = [System.IO.Path]::GetFullPath($linkTarget).TrimEnd('\', '/')
    $normalizedExpected = [System.IO.Path]::GetFullPath($ExpectedSrc).TrimEnd('\', '/')
    return ($normalizedLink -ieq $normalizedExpected)
}

function Backup-IfExists {
    param(
        [string]$Dest,
        [string]$RelPath
    )
    if (-not $NoBackup -and (Test-Path -LiteralPath $Dest)) {
        $backupDest = Join-Path $BackupDir $RelPath
        $backupParent = Split-Path -Parent $backupDest
        if (-not (Test-Path -LiteralPath $backupParent)) {
            New-Item -ItemType Directory -Path $backupParent -Force | Out-Null
        }
        Copy-Item -LiteralPath $Dest -Destination $backupDest -Force
        $script:BackedUp = $true
    }
}

function Install-ConfigItem {
    param(
        [string]$Src,
        [string]$RelPath
    )
    $dest = Join-Path $Target $RelPath
    $destParent = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $destParent)) {
        New-Item -ItemType Directory -Path $destParent -Force | Out-Null
    }

    $existing = Get-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
    if ($Symlink -and $null -ne $existing -and (Test-SameSymlinkTarget -Item $existing -ExpectedSrc $Src)) {
        Write-Host "  [skip] $RelPath (already linked)"
        return
    }

    Backup-IfExists -Dest $dest -RelPath $RelPath

    if ($null -ne $existing) {
        Remove-Item -LiteralPath $dest -Force
    }

    if ($Symlink) {
        New-Item -ItemType SymbolicLink -Path $dest -Target $Src -Force | Out-Null
        Write-Host "  [link] $RelPath"
    }
    else {
        Copy-Item -LiteralPath $Src -Destination $dest -Force
        Write-Host "  [copy] $RelPath"
    }
}

Write-Host "Installing mympv configs to: $Target"

New-Item -ItemType Directory -Path (Join-Path $Target "scripts") -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $Target "script-opts") -Force | Out-Null

# Pre-flight symlink capability check before modifying any existing files
if ($Symlink) {
    $probeLink = Join-Path $Target ".mympv-symlink-test-$PID"
    try {
        New-Item -ItemType SymbolicLink -Path $probeLink -Target (Join-Path $ScriptDir "mpv.conf") -Force | Out-Null
        Remove-Item -LiteralPath $probeLink -Force
    }
    catch {
        Write-Error "Cannot create symbolic links in '$Target'. Enable Windows Developer Mode or run PowerShell as Administrator, or run without -Symlink. Error: $_"
        exit 1
    }
}

Install-ConfigItem -Src (Join-Path $ScriptDir "mpv.conf") -RelPath "mpv.conf"
Install-ConfigItem -Src (Join-Path $ScriptDir "input.conf") -RelPath "input.conf"

Get-ChildItem -LiteralPath (Join-Path $ScriptDir "scripts") -File | ForEach-Object {
    Install-ConfigItem -Src $_.FullName -RelPath (Join-Path "scripts" $_.Name)
}

Get-ChildItem -LiteralPath (Join-Path $ScriptDir "script-opts") -File | ForEach-Object {
    Install-ConfigItem -Src $_.FullName -RelPath (Join-Path "script-opts" $_.Name)
}

Write-Host ""
if ($script:BackedUp) {
    Write-Host "Existing files were backed up to: $BackupDir"
}
Write-Host "Done! mympv configs have been installed."

if (-not (Get-Command mpv -ErrorAction SilentlyContinue)) {
    Write-Host ""
    Write-Host "Note: 'mpv' was not found in your PATH."
    Write-Host "Install mpv from https://mpv.io/installation/ and add its directory to PATH."
}
