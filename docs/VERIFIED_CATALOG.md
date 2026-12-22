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
