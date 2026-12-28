$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ('BluePrinceUpdaterTest-' + [guid]::NewGuid().ToString('N'))
$game = Join-Path $root 'Blue Prince'
$plugin = Join-Path $game 'BepInEx\plugins\BluePrinceArchipelago'
$backup = Join-Path $root 'backup'
$save = Join-Path $root 'save.es3'
$zip = Join-Path $root 'update.zip'
$badZip = Join-Path $root 'bad.zip'
$source = Join-Path $root 'source'
$updater = Join-Path $PSScriptRoot 'Update-BluePrince.cmd'
try {
    New-Item -ItemType Directory -Force -Path $plugin, $source, (Join-Path $plugin 'SessionData') | Out-Null
    Set-Content -LiteralPath (Join-Path $game 'BLUE PRINCE.exe') -Value 'fake game'
    Set-Content -LiteralPath (Join-Path $plugin 'SessionData\keep.txt') -Value 'keep'
    Set-Content -LiteralPath $save -Value 'save data'
    $files = @('BluePrinceArchipelago.dll', 'Archipelago.MultiClient.Net.dll', 'Newtonsoft.Json.dll')
    foreach ($name in $files) {
        Set-Content -LiteralPath (Join-Path $plugin $name) -Value 'old'
        Set-Content -LiteralPath (Join-Path $source $name) -Value 'new'
    }
    Compress-Archive -Path (Join-Path $source '*') -DestinationPath $zip
    Compress-Archive -Path (Join-Path $source $files[0]) -DestinationPath $badZip
    $process = Start-Process -FilePath $updater -ArgumentList @('-GameDir', "`"$game`"", '-SourceZip', "`"$zip`"", '-BackupDir', "`"$backup`"", '-SaveFile', "`"$save`"", '-NoPause') -Wait -PassThru -NoNewWindow
    if ($process.ExitCode -ne 0) { throw "Updater exited $($process.ExitCode)" }
    foreach ($name in $files) {
        if ((Get-Content -LiteralPath (Join-Path $plugin $name)) -ne 'new') { throw "$name was not updated" }
    }
    if ((Get-Content -LiteralPath (Join-Path $plugin 'SessionData\keep.txt')) -ne 'keep') { throw 'SessionData was changed' }
    if (@(Get-ChildItem -LiteralPath $backup -File).Count -ne 1) { throw 'Save was not backed up' }
    $process = Start-Process -FilePath $updater -ArgumentList @('-GameDir', "`"$game`"", '-SourceZip', "`"$badZip`"", '-BackupDir', "`"$backup`"", '-SaveFile', "`"$save`"", '-NoPause') -Wait -PassThru -NoNewWindow
    if ($process.ExitCode -eq 0) { throw 'Invalid ZIP was accepted' }
    foreach ($name in $files) {
        if ((Get-Content -LiteralPath (Join-Path $plugin $name)) -ne 'new') { throw "$name changed after invalid ZIP" }
    }
    Write-Host 'Updater tests passed.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
