<#
.SYNOPSIS
    Pre-export QA gate and Windows release builder for Amber Epoch (Godot 4).
.EXAMPLE
    .\tools\build_windows.ps1
    .\tools\build_windows.ps1 -GodotBin "C:\Tools\Godot_v4.3\Godot_v4.3-stable_win64_console.exe" -PresetName "Windows Desktop"
#>

param(
    [string]$GodotBin   = "godot",
    [string]$PresetName = "Windows Desktop",
    [string]$OutputDir  = "build\windows",
    [string]$ExeName    = "AmberEpoch.exe"
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$LogDir      = Join-Path $ProjectRoot "build\logs"
$ExportDir   = Join-Path $ProjectRoot $OutputDir
$ExePath     = Join-Path $ExportDir $ExeName

New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

function Fail-Build([string]$Message) {
    Write-Host ""
    Write-Host "[BUILD ABORTED] $Message" -ForegroundColor Red
    exit 1
}

function Invoke-GodotLogged([string[]]$GodotArgs, [string]$LogPath) {
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $GodotBin @GodotArgs *> $LogPath
        return $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prevPref
    }
}

Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "  AMBER EPOCH - WINDOWS RELEASE PIPELINE" -ForegroundColor Cyan
Write-Host "  Project: $ProjectRoot" -ForegroundColor DarkCyan
Write-Host "==================================================" -ForegroundColor Cyan

# Verify Godot binary is reachable (with WinGet console binary fallback if default 'godot' is not on PATH)
if (-not (Get-Command $GodotBin -ErrorAction SilentlyContinue)) {
    if ($GodotBin -eq "godot") {
        $wingetPattern = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_*_win64_console.exe"
        $detected = Get-Item -Path $wingetPattern -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($null -ne $detected) {
            $GodotBin = $detected.FullName
            Write-Host "Auto-detected Godot console binary: $GodotBin" -ForegroundColor DarkCyan
        }
    }
}
if (-not (Get-Command $GodotBin -ErrorAction SilentlyContinue)) {
    Fail-Build "Godot executable '$GodotBin' not found. Pass -GodotBin `"C:\path\to\Godot_v4.x_win64_console.exe`" or add Godot to PATH."
}

# Prefer sibling *_console.exe if the caller pointed at a GUI *_win64.exe so stdout flushes cleanly
$ResolvedCmd = (Get-Command $GodotBin).Source
if ($ResolvedCmd -match "_win64\.exe$" -and $ResolvedCmd -notmatch "_console\.exe$") {
    $SiblingConsole = $ResolvedCmd -replace "_win64\.exe$", "_win64_console.exe"
    if (Test-Path $SiblingConsole) {
        Write-Host "Switching from GUI binary to console binary for clean log flushing: $SiblingConsole" -ForegroundColor DarkCyan
        $GodotBin = $SiblingConsole
    } else {
        Write-Host "[WARN] '$ResolvedCmd' appears to be a GUI Godot binary; pass *_win64_console.exe if logs appear blank." -ForegroundColor Yellow
    }
}

# Pre-flight check for installed Godot export templates
$TemplatesRoot = Join-Path $env:APPDATA "Godot\export_templates"
if (-not (Test-Path $TemplatesRoot) -or (Get-ChildItem $TemplatesRoot -Directory -ErrorAction SilentlyContinue).Count -eq 0) {
    Fail-Build "Godot export templates not found in '$TemplatesRoot'. Open Godot Editor -> Editor -> Manage Export Templates -> Download and Install."
}

# --------------------------------------------------
# GATE 1: Story, NPC & Soft-Lock Audit
# --------------------------------------------------
Write-Host ""
Write-Host "[1/3] Running Story & NPC Audit (tools/story_npc_audit.gd)..." -ForegroundColor Yellow
$AuditLog = Join-Path $LogDir "story_npc_audit.log"

$AuditExit = Invoke-GodotLogged @("--headless", "--path", $ProjectRoot, "--script", "res://tools/story_npc_audit.gd") $AuditLog
Get-Content $AuditLog

if ($AuditExit -ne 0) {
    Fail-Build "Story/NPC audit failed with exit code $AuditExit. See $AuditLog"
}
Write-Host "[PASS] Story & NPC Audit passed." -ForegroundColor Green

# --------------------------------------------------
# GATE 2: Headless E2E Smoke Test (BootValidator + Save/Load + BattleArena)
# --------------------------------------------------
Write-Host ""
Write-Host "[2/3] Running Headless E2E Smoke Test (tools/e2e_smoke_test.tscn)..." -ForegroundColor Yellow
$SmokeLog = Join-Path $LogDir "e2e_smoke_test.log"

$SmokeExit = Invoke-GodotLogged @("--headless", "--path", $ProjectRoot, "res://tools/e2e_smoke_test.tscn") $SmokeLog
Get-Content $SmokeLog

$EngineErrors = Select-String -Path $SmokeLog -Pattern "SCRIPT ERROR|^ERROR:"
if ($SmokeExit -ne 0 -or $null -ne $EngineErrors) {
    if ($null -ne $EngineErrors) {
        Write-Host ""
        Write-Host "Detected engine/script errors in smoke test log:" -ForegroundColor Red
        $EngineErrors | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
    }
    Fail-Build "E2E smoke test failed (Exit Code: $SmokeExit). See $SmokeLog"
}
Write-Host "[PASS] Headless E2E Smoke Test passed with 0 errors." -ForegroundColor Green

# --------------------------------------------------
# STEP 3: Export Windows Release (AmberEpoch.exe)
# --------------------------------------------------
Write-Host ""
Write-Host "[3/3] Exporting Windows Release ($PresetName -> $ExePath)..." -ForegroundColor Yellow
New-Item -ItemType Directory -Force -Path $ExportDir | Out-Null
$ExportLog = Join-Path $LogDir "export_windows.log"

$ExportExit = Invoke-GodotLogged @("--headless", "--path", $ProjectRoot, "--export-release", $PresetName, $ExePath) $ExportLog
Get-Content $ExportLog

if ($ExportExit -ne 0 -or -not (Test-Path $ExePath)) {
    Fail-Build "Godot export failed (Exit Code: $ExportExit). Confirm preset '$PresetName' exists in export_presets.cfg and export templates are installed."
}

$FileInfo = Get-Item $ExePath
$SizeMB   = [math]::Round($FileInfo.Length / 1MB, 2)

# Copy player-facing Windows README.txt into the release folder
$ReadmeSrc = Join-Path $ProjectRoot "docs\README_WINDOWS.txt"
$ReadmeDst = Join-Path $ExportDir "README.txt"
if (Test-Path $ReadmeSrc) {
    Copy-Item -Path $ReadmeSrc -Destination $ReadmeDst -Force
}

Write-Host ""
Write-Host "==================================================" -ForegroundColor Green
Write-Host "  BUILD SUCCEEDED!" -ForegroundColor Green
Write-Host "  Output: $ExePath ($SizeMB MB)" -ForegroundColor Green
if (Test-Path $ReadmeDst) {
    Write-Host "  Readme: $ReadmeDst" -ForegroundColor Green
}
Write-Host "==================================================" -ForegroundColor Green
exit 0
