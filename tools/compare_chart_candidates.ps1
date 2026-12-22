param(
    [Parameter(Mandatory)][string]$Chart,
    [Parameter(Mandatory)][string]$MetadataDirectory,
    [Parameter(Mandatory)][string]$OutputCsv
)
$ErrorActionPreference = 'Stop'
if ([IO.Path]::GetFullPath($Chart) -eq [IO.Path]::GetFullPath($OutputCsv)) { throw 'Keep the original snapshot.' }
$catalog = Get-Content "$PSScriptRoot/../scripts/music/VerifiedCatalog.gd" -Raw
$ids = [regex]::Matches($catalog, '(?m)^\s*"([A-Z]{2}[A-Z0-9]{3}[0-9]{7})":') | ForEach-Object { $_.Groups[1].Value }
if (!$ids) { throw 'No reviewed recordings found.' }
$rows = foreach ($song in Import-Csv $Chart) {
    $id = $song.id.Split(':')[-1]
    if ($id -notmatch '^[A-Za-z0-9]{22}$') { throw 'Invalid track identifier' }
    $mb = "$MetadataDirectory/mb/$id.json"
    $dz = "$MetadataDirectory/deezer/$id.json"
    $artist = $song.artista.Split(',')[0].Trim()
    $mbCodes = @()
    $dzCodes = @()
    if (Test-Path $mb) {
        foreach ($r in (Get-Content $mb -Raw | ConvertFrom-Json)) {
            if ($r.title -eq $song.titol -and $r.'artist-credit'[0].name -eq $artist -and [math]::Abs($r.length - [int]$song.ms) -le 2000) {
                $mbCodes += @($r.isrcs | Where-Object { $_ -match '^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$' })
            }
        }
    }
    if (Test-Path $dz) {
        $d = Get-Content $dz -Raw | ConvertFrom-Json
        if ($d.title -eq $song.titol -and $d.artist -eq $artist -and [math]::Abs($d.duration*1000 - [int]$song.ms) -le 2000 -and $d.isrc -match '^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$') {
            $dzCodes += $d.isrc
        }
    }
    $allCodes = @(($mbCodes + $dzCodes) | Sort-Object -Unique)
    [pscustomobject]@{
        llista=$song.llista; posicio=$song.posicio; spotify=$song.id; titol=$song.titol; artista=$song.artista
        resposta_MB=(Test-Path $mb); resposta_DZ=(Test-Path $dz)
        candidats_MB=(($mbCodes | Sort-Object -Unique) -join '|'); candidats_DZ=($dzCodes -join '|')
        acord=(($allCodes | Where-Object {$_ -in $mbCodes -and $_ -in $dzCodes}) -join '|')
        revisar_drets=(($allCodes | Where-Object {$_ -in $ids}) -join '|')
    }
}
$rows | Export-Csv $OutputCsv -Encoding utf8 -NoTypeInformation
foreach ($group in $rows | Group-Object llista) {
    $g = $group.Group
    [pscustomobject]@{ chart=$group.Name; rows=$group.Count; MB=@($g | Where-Object resposta_MB).Count; DZ=@($g | Where-Object resposta_DZ).Count; candidates=@($g | Where-Object {$_.candidats_MB -or $_.candidats_DZ}).Count; overlap=@($g | Where-Object acord).Count; review=@($g | Where-Object revisar_drets).Count }
}
