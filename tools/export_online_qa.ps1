param(
    [Parameter(Mandatory)][string]$GodotPath,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [ValidatePattern('^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$')][string]$AutoTrack,
    [string]$ChartData
)
$ErrorActionPreference = 'Stop'
if ($ChartData -and !$AutoTrack) { throw 'ChartData requires a QA control track.' }
$root = Split-Path $PSScriptRoot -Parent
$engine = (Resolve-Path $GodotPath).Path
$out = (New-Item -ItemType Directory -Force $OutputDirectory).FullName
if ($out.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { throw 'Use an output folder outside the game.' }
$stage = Join-Path $out ("stage-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory "$stage/assets" | Out-Null
foreach ($item in 'autoload','scripts','scenes','project.godot','export_presets.cfg','assets/brand','assets/icons') {
    Copy-Item -Recurse -LiteralPath "$root/$item" -Destination "$stage/$item"
}
$preset = "$stage/export_presets.cfg"
$cfg = (Get-Content $preset -Raw).Replace('com.songit.prototype','com.songit.onlineqa').Replace('package/name="Song it"','package/name="Song it QA"').Replace('architectures/x86_64=false','architectures/x86_64=true')
if (!$cfg.Contains('package/unique_name="com.songit.onlineqa"')) { throw 'QA package missing' }
Set-Content $preset $cfg -Encoding utf8
# Only the disposable QA copy skips onboarding and hides the absent test track.
$main = "$stage/scripts/Main.gd"
Set-Content $main ((Get-Content $main -Raw).Replace('call_deferred("_show_initial_screen")','call_deferred("show_song_library")')) -Encoding utf8
$library = "$stage/scripts/screens/SongLibrary.gd"
Set-Content $library ((Get-Content $library -Raw).Replace("CoreScreens.library(self)", "CoreScreens.library(self)`n`ttest_song_button.hide()")) -Encoding utf8
if ($AutoTrack) {
    $runner = Get-Content "$PSScriptRoot/tests/VerifiedRun.gd" -Raw
    $runner = $runner.Replace('var args := OS.get_cmdline_user_args()', ('var args := ["' + $AutoTrack + '", "--detail"]'))
    if ($ChartData) {
        $encoded = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path $ChartData).Path))
        $runner = $runner.Replace('const CHART_DATA := ""', ('const CHART_DATA := "' + $encoded + '"'))
    }
    Set-Content "$stage/scripts/VerifiedRun.gd" $runner -Encoding utf8
    $scene = (Get-Content "$PSScriptRoot/tests/VerifiedRun.tscn" -Raw).Replace('res://tools/tests/', 'res://scripts/')
    Set-Content "$stage/scenes/VerifiedRun.tscn" $scene -Encoding utf8
    $project = "$stage/project.godot"
    Set-Content $project ((Get-Content $project -Raw).Replace('res://scenes/Main.tscn','res://scenes/VerifiedRun.tscn')) -Encoding utf8
    Set-Content $preset ($cfg.Replace('com.songit.onlineqa','com.songit.autotest').Replace('Song it QA','Song it Auto')) -Encoding utf8
}
$apk = Join-Path $out 'SongIt-online-QA.apk'
& $engine --headless --path $stage --import
if ($LASTEXITCODE) { throw 'Godot import failed' }
& $engine --headless --path $stage --export-debug Android $apk
if ($LASTEXITCODE) { throw 'Godot export failed' }
$archive = [IO.Compression.ZipFile]::OpenRead($apk)
try {
    if ($archive.Entries.FullName -match '(?i)assets/audio/|\.(mp3|wav|ogg|keystore|jks|pem|p12)$') { throw 'Unexpected audio or key in APK' }
} finally { $archive.Dispose() }
Get-FileHash $apk
