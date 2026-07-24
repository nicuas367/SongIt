param(
    [string]$GodotPath = ""
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$BuildDir = Join-Path $ProjectRoot "builds\android"
$DistDir = Join-Path $ProjectRoot "dist"
$ApkPath = Join-Path $BuildDir "SongIt.apk"
$DistApk = Join-Path $DistDir "SongIt-android.apk"

New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
New-Item -ItemType Directory -Force -Path $DistDir | Out-Null

$Godot = $GodotPath
if (-not $Godot) {
    $GodotCommand = Get-Command godot -ErrorAction SilentlyContinue
    if (-not $GodotCommand) {
        $GodotCommand = Get-Command godot4 -ErrorAction SilentlyContinue
    }
    if ($GodotCommand) {
        $Godot = $GodotCommand.Source
    }
}
if (-not $Godot) {
    Write-Host "Godot not found"
    exit 1
}

Push-Location $ProjectRoot
try {
    & $Godot --headless --path . --export-release "Android" $ApkPath
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $ApkPath)) {
        & $Godot --headless --path . --export-debug "Android" $ApkPath
    }
}
finally {
    Pop-Location
}

if (-not (Test-Path $ApkPath)) {
    Write-Host "Export failed"
    exit 1
}
Copy-Item $ApkPath $DistApk -Force
Write-Host "Android export successful"
Write-Host "Android APK copied"
