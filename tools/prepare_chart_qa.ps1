param(
    [Parameter(Mandatory)][string]$Chart,
    [Parameter(Mandatory)][string]$MetadataDirectory,
    [Parameter(Mandatory)][string]$OutputJson
)
$ErrorActionPreference = 'Stop'
if (Test-Path $OutputJson) { throw 'Choose a new QA output file.' }
$rows = foreach ($song in Import-Csv $Chart) {
    $key = $song.id.Split(':')[-1]
    if ($key -notmatch '^[A-Za-z0-9]{22}$') { throw 'Invalid track ID.' }
    $items = foreach ($provider in 'deezer','audius') {
        $file = Join-Path $MetadataDirectory "$provider/$key.json"
        if (!(Test-Path $file)) { continue }
        foreach ($candidate in (Get-Content $file -Raw | ConvertFrom-Json)) {
            if (!$candidate.title) { continue }
            [ordered]@{
                provider=$provider; source_id=[string]$candidate.id; title=[string]$candidate.title
                artist=[string]$candidate.artist; duration_seconds=[double]$candidate.duration
                isrc=[string]$candidate.isrc
            }
        }
    }
    [ordered]@{
        chart=$song.llista; rank=[int]$song.posicio; id=$key; title=$song.titol
        artist=$song.artista.Split(',')[0].Trim(); seconds=[double]$song.ms / 1000
        candidates=@($items | Where-Object { $_ })
    }
}
if ($rows.Count -ne 100) { throw 'Expected two complete charts.' }
[IO.File]::WriteAllText($OutputJson, (ConvertTo-Json -InputObject $rows -Depth 5 -Compress))
