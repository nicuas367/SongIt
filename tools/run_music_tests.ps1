param(
    [Parameter(Mandatory = $true)][string]$GodotPath,
    [switch]$Visual,
    [switch]$BottomNav,
    [switch]$Online,
    [switch]$OnlineLive,
    [switch]$OnlineVisual
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$override = Join-Path $root "override.cfg"
if (Test-Path -LiteralPath $override) {
    throw "Refusing to replace an existing override.cfg. Remove it before running tests."
}
if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw "Godot executable not found: $GodotPath"
}
try {
    # Keep destructive reset tests separate from the player's real user directory.
    [System.IO.File]::WriteAllText($override, "[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=`"SongItAnalysisTests`"`n")
    if ($Visual -or $BottomNav -or $OnlineVisual) {
        $scene = if ($BottomNav) { 'res://tools/tests/BottomNavTests.tscn' } elseif ($OnlineVisual) { 'res://tools/tests/OnlineMusicVisualTests.tscn' } else { 'res://tools/tests/UIVisualTests.tscn' }
        $process = Start-Process -FilePath $GodotPath -ArgumentList '--path', $root, '--scene', $scene, '--log-file', "$root/builds/ui-tests.log" -WindowStyle Hidden -Wait -PassThru
        if ($process.ExitCode -ne 0) { throw "Visual tests failed (exit $($process.ExitCode))." }
    } elseif ($Online -or $OnlineLive) {
        $scene = if ($OnlineLive) { 'res://tools/tests/OnlineMusicLiveTests.tscn' } else { 'res://tools/tests/OnlineMusicTests.tscn' }
        & $GodotPath --headless --path $root --scene $scene
        if ($LASTEXITCODE -ne 0) { throw "Online music tests failed (exit $LASTEXITCODE)." }
    } else {
        & $GodotPath --headless --path $root --scene res://tools/tests/MusicAnalysisTests.tscn
        if ($LASTEXITCODE -ne 0) { throw "Music regression tests failed (exit $LASTEXITCODE)." }
    }
} finally {
    Remove-Item -LiteralPath $override -ErrorAction SilentlyContinue
}
