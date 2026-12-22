param(
    [Parameter(Mandatory)][string]$GodotPath,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [ValidatePattern('^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$')][string]$AutoTrack,
    [string]$ChartData,
    [switch]$VideoTest,
    [ValidatePattern('^[a-zA-Z0-9_-]{11}$')][string]$VideoId = 'ljAH6jNaApU',
    [switch]$VideoPlayer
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
if ($AutoTrack -or $VideoTest) {
    if ($VideoTest -and ($AutoTrack -or $ChartData)) { throw 'Choose one test mode.' }
    $runner = Get-Content "$PSScriptRoot/tests/VerifiedRun.gd" -Raw
    if ($VideoTest) { $runner = $runner.Replace('const VIDEO_TEST := false','const VIDEO_TEST := true') }
    if ($VideoTest) { $runner = $runner.Replace('const VIDEO_ID := "ljAH6jNaApU"', ('const VIDEO_ID := "' + $VideoId + '"')) }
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
    $package = if ($VideoTest) { 'com.songit.videoqa' } else { 'com.songit.autotest' }
    Set-Content $preset ($cfg.Replace('com.songit.onlineqa',$package).Replace('Song it QA','Song it Auto')) -Encoding utf8
}
$apk = Join-Path $out 'SongIt-online-QA.apk'
if ($VideoTest -or $VideoPlayer) {
    Add-Content "$stage/project.godot" "`n[songit]`nvideo_player=true"
}
& $engine --headless --path $stage --import
if ($LASTEXITCODE) { throw 'Godot import failed' }
& $engine --headless --path $stage --export-debug Android $apk
if ($LASTEXITCODE) { throw 'Godot export failed' }
if ($VideoTest -or $VideoPlayer) {
    & "$PSScriptRoot/video/package.ps1" -Apk $apk
}
$archive = [IO.Compression.ZipFile]::OpenRead($apk)
try {
    if ($archive.Entries.FullName -match '(?i)assets/audio/|\.(mp3|wav|ogg|keystore|jks|pem|p12)$') { throw 'Unexpected audio or key in APK' }
} finally { $archive.Dispose() }
Get-FileHash $apk
