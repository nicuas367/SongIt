param(
    [string]$GodotPath = ""
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$WindowsBuildDir = Join-Path $ProjectRoot "builds\windows"
$AndroidBuildDir = Join-Path $ProjectRoot "builds\android"
$DistDir = Join-Path $ProjectRoot "dist"
$ReadmePlay = Join-Path $DistDir "README_PLAY.txt"

function Find-Godot {
    param([string]$PreferredPath)
    if ($PreferredPath -and (Test-Path $PreferredPath)) {
        return (Resolve-Path $PreferredPath).Path
    }
    $commands = @("godot", "godot4", "godot4_console")
    foreach ($command in $commands) {
        $found = Get-Command $command -ErrorAction SilentlyContinue
        if ($found) {
            return $found.Source
        }
    }
    $searchRoots = @(
        "C:\Program Files\Godot",
        "C:\Program Files (x86)\Godot",
        "$env:USERPROFILE\Desktop",
        "$env:USERPROFILE\Downloads"
    )
    foreach ($root in $searchRoots) {
        if (-not (Test-Path $root)) {
            continue
        }
        $found = Get-ChildItem -Path $root -Recurse -File -Include "Godot*_console.exe","godot*_console.exe","Godot*.exe","godot*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) {
            return $found.FullName
        }
    }
    return ""
}

function Run-GodotExport {
    param(
        [string]$GodotExe,
        [string]$Preset,
        [string]$OutputPath
    )
    Push-Location $ProjectRoot
    try {
        & $GodotExe --headless --path . --export-release $Preset $OutputPath
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $OutputPath)) {
            & $GodotExe --headless --path . --export-debug $Preset $OutputPath
        }
    }
    finally {
        Pop-Location
    }
}

New-Item -ItemType Directory -Force -Path $WindowsBuildDir | Out-Null
New-Item -ItemType Directory -Force -Path $AndroidBuildDir | Out-Null
New-Item -ItemType Directory -Force -Path $DistDir | Out-Null

$ResolvedGodot = Find-Godot $GodotPath
if (-not $ResolvedGodot) {
    Write-Host "Godot not found"
    exit 1
}

Write-Host "Godot found: $ResolvedGodot"

$WindowsExe = Join-Path $WindowsBuildDir "SongIt.exe"
$WindowsPck = Join-Path $WindowsBuildDir "SongIt.pck"
$AndroidApk = Join-Path $AndroidBuildDir "SongIt.apk"
$WindowsZip = Join-Path $DistDir "SongIt-windows.zip"
$DistApk = Join-Path $DistDir "SongIt-android.apk"

try {
    Run-GodotExport $ResolvedGodot "Windows Desktop" $WindowsExe
    if (Test-Path $WindowsExe) {
        Write-Host "Windows export successful"
        if (Test-Path $WindowsZip) {
            Remove-Item $WindowsZip -Force
        }
        $WindowsPackageFiles = @($WindowsExe, $ReadmePlay)
        if (Test-Path $WindowsPck) {
            $WindowsPackageFiles += $WindowsPck
        }
        Compress-Archive -LiteralPath $WindowsPackageFiles -DestinationPath $WindowsZip -Force
        Write-Host "Windows zip created"
    }
    else {
        Write-Host "Export failed: Windows executable missing"
    }
}
catch {
    Write-Host "Export failed: Windows"
    Write-Host $_.Exception.Message
}

try {
    Run-GodotExport $ResolvedGodot "Android" $AndroidApk
    if (Test-Path $AndroidApk) {
        Copy-Item $AndroidApk $DistApk -Force
        Write-Host "Android export successful"
        Write-Host "Android APK copied"
    }
    else {
        Write-Host "Export failed: Android APK missing"
    }
}
catch {
    Write-Host "Export failed: Android"
    Write-Host $_.Exception.Message
}

Write-Host ""
Write-Host "Final report"
Write-Host "Windows EXE: $(Test-Path $WindowsExe) $WindowsExe"
Write-Host "Windows ZIP: $(Test-Path $WindowsZip) $WindowsZip"
Write-Host "Android APK: $(Test-Path $AndroidApk) $AndroidApk"
Write-Host "Dist APK: $(Test-Path $DistApk) $DistApk"
