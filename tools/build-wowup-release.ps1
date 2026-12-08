param([string]$Tag, [string]$OutputDirectory = 'dist')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$projectRoot = Split-Path $PSScriptRoot -Parent
$addonRoot = Join-Path $projectRoot 'addon/DeliriumBank'
$tocPath = Join-Path $addonRoot 'DeliriumBank.toc'
$toc = Get-Content -LiteralPath $tocPath -Raw
if ($toc -match '(?m)^## Version:\s*(\d+\.\d+\.\d+\.[a-z]+)\s*$') {
    throw "Version de travail $($Matches[1]) : publication WowUp interdite. Attendre la confirmation de Mikael, puis attribuer une version publique sans suffixe."
}
$version = [regex]::Match($toc, '(?m)^## Version:\s*(\d+\.\d+\.\d+)\s*$').Groups[1].Value
$interface = [regex]::Match($toc, '(?m)^## Interface:\s*(\d+)\s*$').Groups[1].Value
if (!$version -or $interface -ne '16001') { throw 'Version ou interface Forever invalide dans le TOC.' }
if ($Tag -and $Tag -ne ('v' + $version)) { throw "Le tag $Tag ne correspond pas au TOC v$version." }
$files = @('DeliriumBank.toc', 'CLOTH-DATA-SOURCES.md')
foreach ($line in ($toc -split '\r?\n')) {
    $line = $line.Trim()
    if (!$line -or $line.StartsWith('#')) { continue }
    if ($line -notmatch '^[A-Za-z0-9_.-]+\.lua$') { throw "Chemin TOC inattendu : $line" }
    $files += $line
}
$files += @('LICENSE-DATA.txt','LICENSE-GPL.txt','LICENSE-pfQuest.txt','LICENSE-DropTables.txt','LICENSE-AllTheThings.txt') | ForEach-Object { 'licenses/' + $_ }
foreach ($relative in $files) { if (!(Test-Path -LiteralPath (Join-Path $addonRoot $relative) -PathType Leaf)) { throw "Fichier manquant : $relative" } }
if (![IO.Path]::IsPathRooted($OutputDirectory)) { $OutputDirectory = Join-Path $projectRoot $OutputDirectory }
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$OutputDirectory = (Resolve-Path -LiteralPath $OutputDirectory).Path
$filename = "DeliriumBank-$version-forever.zip"
$zipPath = Join-Path $OutputDirectory $filename
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
$zip = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($relative in $files) {
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $addonRoot $relative), ('DeliriumBank/' + $relative), [IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
} finally { $zip.Dispose() }
$check = [IO.Compression.ZipFile]::OpenRead($zipPath)
try {
    $expected = @($files | ForEach-Object { 'DeliriumBank/' + $_ })
    if ($check.Entries.Count -ne $expected.Count) { throw 'Nombre de fichiers incorrect dans le ZIP.' }
    foreach ($entry in $check.Entries) { if ($entry.FullName -notin $expected) { throw ('Fichier inattendu dans le ZIP : ' + $entry.FullName) } }
} finally { $check.Dispose() }
$metadata = @{ releases = @(@{ name='Delirium Bank'; version=$version; filename=$filename; nolib=$false; metadata=@(@{flavor='forever';interface=[int]$interface}) }) }
$utf8 = New-Object Text.UTF8Encoding($false)
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'release.json'), ($metadata | ConvertTo-Json -Depth 6), $utf8)
$hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText((Join-Path $OutputDirectory ($filename + '.sha256')), "$hash  $filename`n", $utf8)
Write-Output "Prêt pour WowUp : $zipPath ($($files.Count) fichiers), release.json et SHA-256."
