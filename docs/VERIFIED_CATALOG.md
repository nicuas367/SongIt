# Catàleg online verificat

A Música, filtra per títol, artista o ISRC i prem Carrega. La selecció canvia després de rebre i verificar la gravació. Els resultats externs de cerca continuen sent informatius.

|Gravació de Kevin MacLeod|ISRC i llicència publicada per l’autor|
|---|---|
|Monkeys Spinning Monkeys|[USUAN1400011](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1400011)|
|Sneaky Snitch|[USUAN1100772](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100772)|

[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Àudio íntegre d’incompetech.com amb notes sincronitzades generades pel joc. El repositori no necessita incorporar aquests MP3. Revisa la llicència i la gravació abans d’actualitzar qualsevol hash a VerifiedCatalog.gd. Els filtres d’exportació exclouen els MP3 heretats. Audita el paquet final i els altres recursos abans de distribuir-lo.

## Prova reproduïble

Godot 4.7, des de l’arrel del repositori, amb perfil de QA aïllat. A Windows assigna APPDATA a una carpeta temporal buida en una sessió PowerShell independent. Substitueix godot pel camí de l’executable de consola.

~~~powershell
godot --headless --path . --import
godot --headless --path . --scene res://tools/tests/OnlineMusicTests.tscn
godot --headless --path . --scene res://tools/tests/VerifiedRun.tscn -- USUAN1400011
godot --headless --path . --scene res://tools/tests/VerifiedRun.tscn -- USUAN1100772
~~~

VerifiedRun requereix xarxa. Filtra la biblioteca, sol·licita el MP3, fixa Normal, envia pulsacions automàtiques a Gameplay i espera el senyal de resultats. Codi 0 exigeix puntuació i arribar a menys d’un segon del final. El controlador de prova no obre la pantalla de resultats. MusicAnalysisTests comprova aquesta pantalla i la persistència amb dades aïllades. Cal escolta, joc manual i mesura de latència en Android abans de certificar una cançó.

## Ampliació de proves Android

|Títol|Fitxa de l’autor i ISRC|Durada descodificada|Notes en Normal|
|---|---|---:|---:|
|Pixelland|[USUAN1500076](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1500076)|233,80 s|200|
|Exit the Premises|[USUAN1500029](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1500029)|210,08 s|176|
|RetroFuture Clean|[USUAN1200040](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1200040)|206,21 s|179|

Kevin MacLeod, incompetech.com, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Música sense retalls i notes generades automàticament. Les tres proves han arribat al senyal de resultats en mode headless amb pausa i represa. La prova passa per DifficultySelect i prem Normal per codi. El límit de descàrrega és de 10.000.000 bytes i 180 segons.

### APK de proves

Amb PowerShell 7, Godot 4.7, plantilla android_debug.apk, OpenJDK 17 i Android SDK configurats a l’editor, executa des de Game en una sessió de QA amb perfil propi.

~~~powershell
./tools/export_online_qa.ps1 -GodotPath (Get-Command godot).Source -OutputDirectory ../.qa/android
~~~

El paquet com.songit.onlineqa obre Música directament, amaga la cançó de prova i omet la carpeta d’àudio. Els canvis d’arrencada només s’apliquen a la còpia temporal. El paquet de depuració queda fora del repositori. Comprova la signatura amb apksigner verify i l’identificador amb aapt dump badging abans de la instal·lació. Per certificar una cançó cal validar en un telèfon la reproducció, la sincronització, els controls, la pausa, la represa, el final i el rècord.

### Contrast de metadades

tools/compare_chart_candidates.ps1 rep Chart, MetadataDirectory i OutputCsv. Espera fitxers per ID de pista a mb i deezer. Les files de MusicBrainz contenen title, length en ms, artist-credit i isrcs. Les de Deezer contenen title, artist, duration en segons i isrc. Una resposta buida es diferencia d’una consulta fallida. Coincidir en títol, artista principal i durada amb marge de dos segons només proposa candidats. El resultat mai habilita la reproducció.

Per executar una partida instrumental a Android en un paquet separat, indica -AutoTrack USUAN1200040 i un directori de sortida diferent. El paquet com.songit.autotest inicia VerifiedRun, registra el progrés, prova una pausa i mostra els resultats durant 15 segons. Revisa el temps final, els encerts i QA record a logcat. No instal·lis aquest paquet com a versió per a jugadors.

En AOSP API 30 x86_64 amb Android Emulator 37.4.4 s’ha necessitat -gpu host -feature GLESDynamicVersion. Comprova amb adb shell getprop ro.opengles.version que el dispositiu exposa OpenGL ES 3.0 o posterior. El valor 131072 correspon a ES 2.0 i 196608 a ES 3.0.

## Connexió del cercador amb el catàleg
OnlineTrackDetail ara sol·licita la font revisada a SongLibrary. L’antic flux experimental de resolució es conserva per diagnòstic. Un enllaç temporal resolt no activava mai la dificultat i la pantalla mostrava una confirmació enganyosa. La fitxa mostra Només metadades quan no hi ha una font compatible. El catàleg exigeix artista i títol coincidents, durada amb marge de dos segons i un ISRC compatible quan existeix. El contingut es comprova sempre amb SHA-256. Si manca ISRC només es pot oferir l’entrada explícita i única del catàleg. Aquest suggeriment no certifica que la pista d’un altre servei sigui idèntica.

Proves amb perfil aïllat des de Game. La primera utilitza una fitxa sintètica i una descàrrega HTTPS real. La segona només comprova la cobertura prèvia a una descàrrega, amb una captura local externa al repositori.

~~~powershell
godot --headless --path . --scene res://tools/tests/VerifiedRun.tscn -- USUAN1400011 --detail
godot --headless --path . --script res://tools/tests/ChartAudit.gd -- (Resolve-Path ../Top50.csv).Path
~~~
