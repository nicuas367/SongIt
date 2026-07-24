param(
    [string]$GodotPath = ""
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$BuildDir = Join-Path $ProjectRoot "builds\windows"
$DistDir = Join-Path $ProjectRoot "dist"
$ReadmePlay = Join-Path $DistDir "README_PLAY.txt"
$ExePath = Join-Path $BuildDir "SongIt.exe"
$ZipPath = Join-Path $DistDir "SongIt-windows.zip"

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
    & $Godot --headless --path . --export-release "Windows Desktop" $ExePath
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $ExePath)) {
        & $Godot --headless --path . --export-debug "Windows Desktop" $ExePath
    }
}
finally {
    Pop-Location
}

if (-not (Test-Path $ExePath)) {
    Write-Host "Export failed"
    exit 1
}
if (Test-Path $ZipPath) {
    Remove-Item $ZipPath -Force
}
Compress-Archive -Path (Join-Path $BuildDir "*"), $ReadmePlay -DestinationPath $ZipPath -Force
Write-Host "Windows export successful"
Write-Host "Windows zip created"
