param(
    [Parameter(Mandatory = $true)][string]$GodotPath,
    [switch]$Visual,
    [switch]$BottomNav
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
    if ($Visual -or $BottomNav) {
        $scene = if ($BottomNav) { 'res://tools/tests/BottomNavTests.tscn' } else { 'res://tools/tests/UIVisualTests.tscn' }
        $process = Start-Process -FilePath $GodotPath -ArgumentList '--path', $root, '--scene', $scene, '--log-file', "$root/builds/ui-tests.log" -WindowStyle Hidden -Wait -PassThru
        if ($process.ExitCode -ne 0) { throw "Visual tests failed (exit $($process.ExitCode))." }
    } else {
        & $GodotPath --headless --path $root --scene res://tools/tests/MusicAnalysisTests.tscn
        if ($LASTEXITCODE -ne 0) { throw "Music regression tests failed (exit $LASTEXITCODE)." }
    }
} finally {
    Remove-Item -LiteralPath $override -ErrorAction SilentlyContinue
}
