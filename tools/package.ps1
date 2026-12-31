# Make both distribution archives from an existing Windows x64 export.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$builds = Join-Path $project 'builds'
$windows = Join-Path $builds 'windows'
$client = Join-Path $windows 'Ghillie Hunt.exe'
if (!(Test-Path -LiteralPath $client -PathType Leaf)) {throw 'Export the Windows game first.'}
foreach ($dir in @('documentation','assets')) {
    [System.IO.Directory]::CreateDirectory((Join-Path $windows $dir)) | Out-Null
}
foreach ($relative in @('README.md', 'documentation\PROGRESS.md','documentation\ASSETS.md','documentation\Godot-Notices.txt','assets\Barlow-OFL.txt')) {
    Copy-Item -LiteralPath (Join-Path $project $relative) -Destination (Join-Path $windows $relative) -Force
}
$winZip = Join-Path $builds 'Ghillie-Hunt-Windows-x64.zip'
$sourceZip = Join-Path $builds 'Ghillie-Hunt-Source.zip'
function Write-DistributionZip([string]$destination, [System.Collections.IDictionary]$items) {
    $file = [System.IO.File]::Open($destination, [System.IO.FileMode]::Create)
    $zip = [System.IO.Compression.ZipArchive]::new($file,[System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($entry in $items.GetEnumerator()) {
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $entry.Value, $entry.Key.Replace('\','/'), [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
        }
    } finally {
        $zip.Dispose()
        $file.Dispose()
    }
    Get-Item -LiteralPath $destination | Select-Object Name, Length
}
$gameFiles = [ordered]@{}
foreach ($file in Get-ChildItem -LiteralPath $windows -File -Recurse) {
    $gameFiles['Ghillie Hunt/' + $file.FullName.Substring($windows.Length+1)] = $file.FullName
}
Write-DistributionZip $winZip $gameFiles
$source = [ordered]@{}
foreach ($dir in @('assets','documentation','resources','scenes','scripts','shaders','tests','tools')) {
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $project $dir) -File -Recurse -Force) {
        $source['GhillieHunt/' + $file.FullName.Substring($project.Length+1)] = $file.FullName
    }
}
foreach ($file in @('project.godot','export_presets.cfg','.gitignore','README.md','builds\.gdignore','builds\windows\Start Dedicated Server.cmd')) {
    $source['GhillieHunt/' + $file] = Join-Path $project $file
}
$templates = Join-Path $project '..\GodotTools\templates.mjs'
if (Test-Path -LiteralPath $templates) {$source['GodotTools/templates.mjs'] = $templates}
Write-DistributionZip $sourceZip $source
