param([Parameter(Mandatory)][string]$Apk)
$ErrorActionPreference = 'Stop'
$bt = "$env:ANDROID_HOME/build-tools/36.0.0"
$jar = "$env:ANDROID_HOME/platforms/android-35/android.jar"
$ks = "$env:APPDATA/Godot/keystores/debug.keystore"
$work = Join-Path (Split-Path $Apk) ([guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory "$work/classes","$work/dex" | Out-Null
& "$env:JAVA_HOME/bin/javac.exe" --release 8 -classpath $jar -d "$work/classes" "$PSScriptRoot/EmbeddedPlayer.java"
if ($LASTEXITCODE) { throw 'Player compile failed' }
& "$bt/d8.bat" --lib $jar --min-api 26 --output "$work/dex" (Get-ChildItem "$work/classes" -Recurse -Filter *.class).FullName
if ($LASTEXITCODE) { throw 'Player DEX failed' }
Copy-Item $Apk "$work/video.apk"
$archive = [IO.Compression.ZipFile]::Open("$work/video.apk", [IO.Compression.ZipArchiveMode]::Update)
try {
    $next = 1 + @($archive.Entries.FullName -match '^classes[0-9]*\.dex$').Count
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, "$work/dex/classes.dex", "classes$next.dex", [IO.Compression.CompressionLevel]::NoCompression) | Out-Null
} finally { $archive.Dispose() }
& "$bt/zipalign.exe" -f -P 16 4 "$work/video.apk" "$work/aligned.apk"
if ($LASTEXITCODE) { throw 'Alignment failed' }
& "$bt/apksigner.bat" sign --ks $ks --ks-pass pass:android --out $Apk "$work/aligned.apk"
if ($LASTEXITCODE) { throw 'QA signature failed' }
