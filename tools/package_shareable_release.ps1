<#
.SYNOPSIS
    Compiles Amber Epoch's native Windows Auto-Updater Launcher, Installer, and Uninstaller,
    then builds a ready-to-share installable ZIP and update_manifest.json in D:\Amber Epoch\release\.
.EXAMPLE
    .\tools\package_shareable_release.ps1 -Version "v1.6.9"
    .\tools\package_shareable_release.ps1 -Version "v1.7.0" -Notes "New update notes" -UpdateFolder "\\MYPC\AmberEpochUpdates"
#>

param(
    [string]$Version       = "v1.6.9",
    [string]$Notes         = "Amber Epoch Windows release with 1-click Installer and Auto-Updater Launcher.",
    [string]$GitHubRepo    = "Sil3ntAzn/Amber_EPoch",
    [string]$UpdateFolder  = "",
    [string]$ManifestUrl   = "",
    [string]$SourceMode    = "auto",
    [string]$ExePath       = "",
    [string]$ReleaseOutDir = "",
    [string]$SpritePakPath = ""
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$WorkspaceRoot = Split-Path -Parent $ProjectRoot
if ([string]::IsNullOrWhiteSpace($ExePath)) {
    $ExePath = Join-Path $ProjectRoot "build\windows\AmberEpoch.exe"
}
if ([string]::IsNullOrWhiteSpace($ReleaseOutDir)) {
    $ReleaseOutDir = Join-Path $WorkspaceRoot "release"
}

if (-not (Test-Path $ExePath)) {
    Write-Host "[ERROR] Built game executable not found at: $ExePath" -ForegroundColor Red
    exit 1
}

$LauncherSrcDir = Join-Path $ProjectRoot "tools\launcher"
$IconPath       = Join-Path $ProjectRoot "assets\ui\paleo_tech\app_icon.ico"
$ReadmeSrc      = Join-Path $ProjectRoot "docs\README_WINDOWS.txt"
$BuildWinDir    = Join-Path $ProjectRoot "build\windows"
$StageRoot      = Join-Path $ProjectRoot "build\package_staging"
$PackageFolder  = "AmberEpoch_$Version"
$StageGameDir   = Join-Path $StageRoot $PackageFolder

$FwDir = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319"
$Csc   = Join-Path $FwDir "csc.exe"
if (-not (Test-Path $Csc)) {
    Write-Host "[ERROR] .NET Framework 4.x csc.exe not found at: $Csc" -ForegroundColor Red
    exit 1
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  AMBER EPOCH - SHAREABLE INSTALLER & AUTO-UPDATER BUILDER" -ForegroundColor Cyan
Write-Host "  Version : $Version" -ForegroundColor DarkCyan
Write-Host "  Game EXE: $ExePath" -ForegroundColor DarkCyan
Write-Host "  Output  : $ReleaseOutDir" -ForegroundColor DarkCyan
Write-Host "==========================================================" -ForegroundColor Cyan

New-Item -ItemType Directory -Force -Path $ReleaseOutDir | Out-Null
New-Item -ItemType Directory -Force -Path $BuildWinDir   | Out-Null
if (Test-Path $StageRoot) { Remove-Item -Recurse -Force $StageRoot }
New-Item -ItemType Directory -Force -Path $StageGameDir  | Out-Null

function Compile-WinExe([string]$CsFile, [string]$OutExe, [string[]]$ExtraRefs) {
    $args = @(
        "/nologo",
        "/optimize+",
        "/target:winexe",
        "/platform:anycpu",
        "/out:$OutExe",
        "/r:System.dll",
        "/r:System.Core.dll",
        "/r:System.Drawing.dll",
        "/r:System.Windows.Forms.dll"
    )
    foreach ($r in $ExtraRefs) { $args += "/r:$r" }
    if (Test-Path $IconPath) {
        $args += "/win32icon:$IconPath"
    }
    $args += $CsFile

    Write-Host "  Compiling $(Split-Path -Leaf $OutExe)..." -ForegroundColor Yellow
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    & $Csc @args
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0 -or -not (Test-Path $OutExe)) {
        Write-Host "[ERROR] Failed to compile $CsFile (exit=$code)" -ForegroundColor Red
        exit 1
    }
}

$LauncherExe  = Join-Path $StageGameDir "AmberEpochLauncher.exe"
$InstallerExe = Join-Path $StageGameDir "Install_AmberEpoch.exe"
$UninstallExe = Join-Path $StageGameDir "Uninstall_AmberEpoch.exe"

Compile-WinExe (Join-Path $LauncherSrcDir "AmberEpochLauncher.cs") $LauncherExe @(
    "System.Web.Extensions.dll",
    "System.IO.Compression.dll",
    "System.IO.Compression.FileSystem.dll"
)
Compile-WinExe (Join-Path $LauncherSrcDir "Install_AmberEpoch.cs") $InstallerExe @(
    "System.Web.Extensions.dll"
)
Compile-WinExe (Join-Path $LauncherSrcDir "Uninstall_AmberEpoch.cs") $UninstallExe @()

Write-Host "  Staging game payload & metadata..." -ForegroundColor Yellow
Copy-Item -Force $ExePath (Join-Path $StageGameDir "AmberEpoch.exe")
if (Test-Path $IconPath)  { Copy-Item -Force $IconPath  (Join-Path $StageGameDir "app_icon.ico") }
if (Test-Path $ReadmeSrc) { Copy-Item -Force $ReadmeSrc (Join-Path $StageGameDir "README.txt") }

# Resolve & stage bundled 244k sprite archive (ported_dex_sprites.pak) directly alongside AmberEpoch.exe!
if ([string]::IsNullOrWhiteSpace($SpritePakPath)) {
    $SpritePakPath = Join-Path $ReleaseOutDir "ported_dex_sprites.pak"
}
$StagedPak = ""
$PakHash   = ""
if (Test-Path $SpritePakPath) {
    $pakSizeMB = [math]::Round((Get-Item $SpritePakPath).Length / 1MB, 2)
    Write-Host "  Bundling 244k sprite archive: $SpritePakPath ($pakSizeMB MB)..." -ForegroundColor Yellow
    $StagedPak = Join-Path $StageGameDir "ported_dex_sprites.pak"
    Copy-Item -Force $SpritePakPath $StagedPak
    $PakHash = (Get-FileHash -Algorithm SHA256 $StagedPak).Hash
} else {
    Write-Host "  [WARN] Sprite archive not found at '$SpritePakPath' — building without bundled .pak." -ForegroundColor Yellow
}

# Write version.txt
Set-Content -Path (Join-Path $StageGameDir "version.txt") -Value $Version -Encoding UTF8

# Write default updater_config.json (never embeds private secrets!)
$cfgObj = [ordered]@{
    source_mode               = $SourceMode
    github_repo               = $GitHubRepo
    github_token              = ""
    update_folder             = $UpdateFolder
    manifest_url              = $ManifestUrl
    auto_check_on_launch      = $true
    auto_download_and_install = $true
    auto_launch_after_update  = $false
}
$cfgJson = $cfgObj | ConvertTo-Json -Depth 4
Set-Content -Path (Join-Path $StageGameDir "updater_config.json") -Value $cfgJson -Encoding UTF8

# Mirror launcher + metadata into local build\windows\ so local builds stay launchable via Launcher too
foreach ($f in @("AmberEpochLauncher.exe", "Install_AmberEpoch.exe", "Uninstall_AmberEpoch.exe", "app_icon.ico", "version.txt", "README.txt")) {
    $srcF = Join-Path $StageGameDir $f
    if (Test-Path $srcF) { Copy-Item -Force $srcF (Join-Path $BuildWinDir $f) }
}
$localCfgPath = Join-Path $BuildWinDir "updater_config.json"
if (-not (Test-Path $localCfgPath)) {
    Copy-Item -Force (Join-Path $StageGameDir "updater_config.json") $localCfgPath
}

# Build shareable installable ZIP using .NET ZipFile (fast & Explorer-standard)
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$ZipName = "AmberEpoch_${Version}_Installer_Windows.zip"
$ZipPath = Join-Path $ReleaseOutDir $ZipName
if (Test-Path $ZipPath) { Remove-Item -Force $ZipPath }

Write-Host "  Compressing shareable ZIP: $ZipPath ..." -ForegroundColor Yellow
$zipStream = [System.IO.File]::Open($ZipPath, [System.IO.FileMode]::Create)
try {
    $zipArchive = New-Object System.IO.Compression.ZipArchive($zipStream, [System.IO.Compression.ZipArchiveMode]::Create, $false)
    try {
        $stageFiles = Get-ChildItem -Path $StageRoot -File -Recurse
        foreach ($sf in $stageFiles) {
            $relEntry = $sf.FullName.Substring($StageRoot.Length).TrimStart('\', '/').Replace('\', '/')
            # Store already-compressed PNG .pak with NoCompression for instant 4-second pack & extract; Optimal for EXEs/docs
            $compLevel = if ($sf.Extension -ieq ".pak") {
                [System.IO.Compression.CompressionLevel]::NoCompression
            } else {
                [System.IO.Compression.CompressionLevel]::Optimal
            }
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zipArchive, $sf.FullName, $relEntry, $compLevel) | Out-Null
        }
    } finally {
        $zipArchive.Dispose()
    }
} finally {
    $zipStream.Dispose()
}

$ExeHash = (Get-FileHash -Algorithm SHA256 (Join-Path $StageGameDir "AmberEpoch.exe")).Hash
$ZipHash = (Get-FileHash -Algorithm SHA256 $ZipPath).Hash
$ZipSize = (Get-Item $ZipPath).Length

# Write update_manifest.json alongside the ZIP (works for BOTH GitHub Releases and Shared/Local/URL update folders!)
$ManifestPath = Join-Path $ReleaseOutDir "update_manifest.json"
$manObj = [ordered]@{
    version        = $Version
    file           = $ZipName
    installer_file = $ZipName
    sha256         = $ZipHash
    exe_sha256     = $ExeHash
    pak_sha256     = $PakHash
    size           = $ZipSize
    published_utc  = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    notes          = $Notes
}
$manJson = $manObj | ConvertTo-Json -Depth 4
Set-Content -Path $ManifestPath -Value $manJson -Encoding UTF8

# Clean staging folder
Remove-Item -Recurse -Force $StageRoot

$ZipMB = [math]::Round($ZipSize / 1MB, 2)
Write-Host ""
Write-Host "==========================================================" -ForegroundColor Green
Write-Host "  SHAREABLE INSTALLER ZIP READY!" -ForegroundColor Green
Write-Host "  ZIP      : $ZipPath ($ZipMB MB)" -ForegroundColor Green
Write-Host "  Manifest : $ManifestPath" -ForegroundColor Green
Write-Host "  ZIP SHA  : $ZipHash" -ForegroundColor DarkCyan
Write-Host "  EXE SHA  : $ExeHash" -ForegroundColor DarkCyan
Write-Host "==========================================================" -ForegroundColor Green
exit 0
