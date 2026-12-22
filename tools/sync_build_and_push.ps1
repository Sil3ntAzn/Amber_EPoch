<#
.SYNOPSIS
    End-to-end sync, audit, Windows release build, and GitHub deploy pipeline for Amber Epoch.
.EXAMPLE
    .\tools\sync_build_and_push.ps1
    .\tools\sync_build_and_push.ps1 -CommitMessage "Release v1.0.1" -ReleaseTag "v1.0.1"
    .\tools\sync_build_and_push.ps1 -SkipPush
#>

param(
    [string]$CommitMessage = "Auto-update: sync assets, canon domains, audio & build",
    [string]$ReleaseTag    = "", # Optional: e.g. "v1.0.1" to also upload AmberEpoch.exe to GitHub Releases
    [string]$GodotBin      = "godot",
    [string]$DexIds        = "",
    [string]$PifDir        = "",
    [switch]$SkipBuild,
    [switch]$SkipPush
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $ProjectRoot

function Invoke-Native([string]$Exe, [string[]]$CmdArgs, [string]$StepLabel) {
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $Exe @CmdArgs
        $code = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prevPref
    }
    if ($code -ne 0) {
        Write-Host "[ABORTED] $StepLabel failed with exit code $code." -ForegroundColor Red
        exit $code
    }
}

function Resolve-GodotConsoleBinary([string]$RequestedBin) {
    if (Get-Command $RequestedBin -ErrorAction SilentlyContinue) {
        $src = (Get-Command $RequestedBin).Source
        if ($src -match "_win64\.exe$" -and $src -notmatch "_console\.exe$") {
            $sibling = $src -replace "_win64\.exe$", "_win64_console.exe"
            if (Test-Path $sibling) { return $sibling }
        }
        return $src
    }
    if ($RequestedBin -eq "godot") {
        $wingetPattern = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_*_win64_console.exe"
        $detected = Get-Item -Path $wingetPattern -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($null -ne $detected) {
            return $detected.FullName
        }
    }
    Write-Host "[ABORTED] Godot console binary '$RequestedBin' not found. Pass -GodotBin `"C:\path\to\Godot_v4.x_win64_console.exe`" or add Godot to PATH." -ForegroundColor Red
    exit 1
}

$GodotExe = Resolve-GodotConsoleBinary $GodotBin
Write-Host "Using Godot binary: $GodotExe" -ForegroundColor DarkCyan

Write-Host "=== 1. SYNCING POKEMON DATA, DOMAINS & OFFICIAL AUDIO ===" -ForegroundColor Cyan
if (Test-Path "tools/sync_pokemon_assets.py") {
    $syncArgs = @("tools/sync_pokemon_assets.py")
    if ($DexIds -ne "") { $syncArgs += @("--dex-ids", $DexIds) }
    if ($PifDir -ne "") { $syncArgs += @("--pif-dir", $PifDir) }
    Invoke-Native "python" $syncArgs "sync_pokemon_assets.py"
}
if (Test-Path "tools/distribute_encounters.py")  { Invoke-Native "python" @("tools/distribute_encounters.py") "distribute_encounters.py" }
if (Test-Path "tools/generate_canon_domains.py") { Invoke-Native "python" @("tools/generate_canon_domains.py") "generate_canon_domains.py" }
if (Test-Path "tools/fetch_official_audio.py") {
    Invoke-Native "python" @("tools/fetch_official_audio.py") "fetch_official_audio.py"
} elseif (Test-Path "tools/sync_official_audio.py") {
    Invoke-Native "python" @("tools/sync_official_audio.py") "sync_official_audio.py"
}

Write-Host "=== 2. RUNNING AUTOMATED AUDITS ===" -ForegroundColor Cyan
if (Test-Path "tools/audit_pokemon_coverage.py") { Invoke-Native "python" @("tools/audit_pokemon_coverage.py") "audit_pokemon_coverage.py" }
Invoke-Native $GodotExe @("--headless", "--path", $ProjectRoot, "--script", "res://tools/story_npc_audit.gd") "story_npc_audit.gd"
if (Test-Path "tools/verify_canon_legendary_domains.tscn") {
    Invoke-Native $GodotExe @("--headless", "--path", $ProjectRoot, "res://tools/verify_canon_legendary_domains.tscn") "verify_canon_legendary_domains.tscn"
}

if (-not $SkipBuild) {
    Write-Host "=== 3. REBUILDING LOCAL WINDOWS GAME (AmberEpoch.exe) ===" -ForegroundColor Cyan
    & .\tools\build_windows.ps1 -GodotBin $GodotExe
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ABORTED] build_windows.ps1 failed with exit code $LASTEXITCODE." -ForegroundColor Red
        exit $LASTEXITCODE
    }
} else {
    Write-Host "=== 3. SKIPPED WINDOWS BUILD (-SkipBuild) ===" -ForegroundColor Yellow
}

if (-not $SkipPush) {
    Write-Host "=== 4. PUSHING UPDATES TO GITHUB ===" -ForegroundColor Cyan
    Invoke-Native "git" @("add", "-A") "git add"
    $status = git status --porcelain
    if ($status) {
        Invoke-Native "git" @("commit", "-m", $CommitMessage) "git commit"
        Invoke-Native "git" @("push", "origin", "HEAD") "git push"
        Write-Host "GitHub repository updated." -ForegroundColor Green
    } else {
        Write-Host "No git changes to commit." -ForegroundColor Yellow
    }

    # Optional: Package shareable Installer + Auto-Updater ZIP and publish to GitHub Releases
    if ($ReleaseTag -ne "" -and (Get-Command gh -ErrorAction SilentlyContinue)) {
        Write-Host "=== 5. PACKAGING SHAREABLE INSTALLER & UPLOADING TO GITHUB RELEASE ($ReleaseTag) ===" -ForegroundColor Cyan
        $WorkspaceRoot = Split-Path -Parent $ProjectRoot
        $ReleaseDir    = Join-Path $WorkspaceRoot "release"
        & .\tools\package_shareable_release.ps1 -Version $ReleaseTag -Notes $CommitMessage -ReleaseOutDir $ReleaseDir
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[ABORTED] package_shareable_release.ps1 failed with exit code $LASTEXITCODE." -ForegroundColor Red
            exit $LASTEXITCODE
        }
        $zipPath      = Join-Path $ReleaseDir "AmberEpoch_${ReleaseTag}_Installer_Windows.zip"
        $manifestPath = Join-Path $ReleaseDir "update_manifest.json"
        $prevPref = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        & gh release view $ReleaseTag *> $null
        $exists = ($LASTEXITCODE -eq 0)
        $ErrorActionPreference = $prevPref
        if ($exists) {
            Invoke-Native "gh" @("release", "upload", $ReleaseTag, $zipPath, $manifestPath, "--clobber") "gh release upload"
            Invoke-Native "gh" @("release", "edit", $ReleaseTag, "--notes", $CommitMessage) "gh release edit"
            Write-Host "Existing GitHub Release $ReleaseTag updated!" -ForegroundColor Green
        } else {
            Invoke-Native "gh" @("release", "create", $ReleaseTag, $zipPath, $manifestPath, "--title", "Amber Epoch $ReleaseTag", "--notes", $CommitMessage) "gh release create"
            Write-Host "GitHub Release $ReleaseTag published!" -ForegroundColor Green
        }
    } elseif ($ReleaseTag -ne "") {
        Write-Host "[WARN] -ReleaseTag '$ReleaseTag' specified, but GitHub CLI ('gh') was not found on PATH." -ForegroundColor Yellow
    }
} else {
    Write-Host "=== 4. SKIPPED GITHUB PUSH & RELEASE (-SkipPush) ===" -ForegroundColor Yellow
}

Write-Host "=== ALL DONE: LOCAL GAME & GITHUB ARE UP TO DATE ===" -ForegroundColor Green
exit 0

