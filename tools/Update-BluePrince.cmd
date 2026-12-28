@echo off
setlocal
set "BLUE_PRINCE_UPDATER=%~f0"
set "BLUE_PRINCE_GAME_DIR="
set "BLUE_PRINCE_SOURCE_ZIP="
set "BLUE_PRINCE_BACKUP_DIR="
set "BLUE_PRINCE_SAVE_FILE="
set "BLUE_PRINCE_NO_PAUSE="
:parse
if "%~1"=="" goto parsed
if /I "%~1"=="-GameDir" (set "BLUE_PRINCE_GAME_DIR=%~2" & shift & shift & goto parse)
if /I "%~1"=="-SourceZip" (set "BLUE_PRINCE_SOURCE_ZIP=%~2" & shift & shift & goto parse)
if /I "%~1"=="-BackupDir" (set "BLUE_PRINCE_BACKUP_DIR=%~2" & shift & shift & goto parse)
if /I "%~1"=="-SaveFile" (set "BLUE_PRINCE_SAVE_FILE=%~2" & shift & shift & goto parse)
if /I "%~1"=="-NoPause" (set "BLUE_PRINCE_NO_PAUSE=1" & shift & goto parse)
set "BLUE_PRINCE_GAME_DIR=%~1"
shift
goto parse
:parsed
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$marker = '# POWERSHELL' + '-BEGIN'; $script = Get-Content -LiteralPath $env:BLUE_PRINCE_UPDATER -Raw; $start = $script.IndexOf($marker); if ($start -lt 0) { throw 'Updater payload missing' }; Invoke-Expression $script.Substring($start + $marker.Length)"
set "UPDATER_EXIT=%ERRORLEVEL%"
endlocal & exit /b %UPDATER_EXIT%
# POWERSHELL-BEGIN
$ErrorActionPreference = 'Stop'
$files = @('BluePrinceArchipelago.dll', 'Archipelago.MultiClient.Net.dll', 'Newtonsoft.Json.dll')
$releaseApi = 'https://api.github.com/repos/bowlercaptain/Archipelago/releases?per_page=20'
$fallbackUrl = 'https://github.com/bowlercaptain/Archipelago/releases/download/v0.2.1-spoiler-free.3/BluePrinceArchipelago-BepInEx.zip'
$temp = $null
$code = 0

function Find-GameRoots {
    $roots = @()
    $steamRoots = @(
        (Join-Path ${env:ProgramFiles(x86)} 'Steam'),
        (Join-Path $env:ProgramFiles 'Steam')
    )
    foreach ($key in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam')) {
        try {
            $props = Get-ItemProperty $key -ErrorAction Stop
            foreach ($name in @('SteamPath', 'InstallPath')) {
                if ($props.$name) { $steamRoots += $props.$name }
            }
        } catch {}
    }
    foreach ($steam in $steamRoots | Where-Object { $_ } | Select-Object -Unique) {
        $roots += (Join-Path $steam 'steamapps\common\Blue Prince')
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            $text = Get-Content -LiteralPath $vdf -Raw
            foreach ($match in [regex]::Matches($text, '(?im)^\s*"path"\s+"((?:\\.|[^"])*)"')) {
                $library = $match.Groups[1].Value.Replace('\\', '\')
                $roots += (Join-Path $library 'steamapps\common\Blue Prince')
            }
        }
    }
    foreach ($drive in [IO.DriveInfo]::GetDrives()) {
        if ($drive.DriveType -ne [IO.DriveType]::Fixed) { continue }
        foreach ($suffix in @('SteamLibrary\steamapps\common\Blue Prince', 'Steam\steamapps\common\Blue Prince', 'Program Files (x86)\Steam\steamapps\common\Blue Prince')) {
            $roots += (Join-Path $drive.RootDirectory.FullName $suffix)
        }
    }
    $roots | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'BLUE PRINCE.exe')) } |
        ForEach-Object { [IO.Path]::GetFullPath($_) } | Sort-Object -Unique
}

function Resolve-GameRoot($path) {
    if (-not $path) { return $null }
    $current = Get-Item -LiteralPath $path -ErrorAction Stop
    if (-not $current.PSIsContainer) { $current = $current.Directory }
    for ($i = 0; $i -lt 6 -and $current; $i++) {
        if (Test-Path -LiteralPath (Join-Path $current.FullName 'BLUE PRINCE.exe')) { return $current.FullName }
        $current = $current.Parent
    }
    throw "Not a Blue Prince installation: $path"
}

function Select-GameRoot {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object Windows.Forms.FolderBrowserDialog
    $dialog.Description = 'Select your Blue Prince game folder (the folder containing BLUE PRINCE.exe).'
    $dialog.ShowNewFolderButton = $false
    try {
        if ($dialog.ShowDialog() -ne [Windows.Forms.DialogResult]::OK) { throw 'Update canceled; no game folder selected.' }
        return $dialog.SelectedPath
    } finally { $dialog.Dispose() }
}

function Find-Plugin($game) {
    $plugins = Join-Path $game 'BepInEx\plugins'
    if (-not (Test-Path -LiteralPath $plugins)) { throw "BepInEx/plugins not found in $game. This updater requires an existing BepInEx install." }
    $standard = Join-Path $plugins 'BluePrinceArchipelago'
    $found = @(Get-ChildItem -LiteralPath $plugins -Recurse -File -Filter 'BluePrinceArchipelago*.dll' -ErrorAction SilentlyContinue |
        ForEach-Object { $_.DirectoryName } | Sort-Object -Unique)
    if ($found.Count -gt 1) { throw "Multiple Blue Prince mod folders found: $($found -join ', '). Remove the duplicate before updating." }
    if ($found.Count -eq 1) { return $found[0] }
    if (Test-Path -LiteralPath $standard) { return $standard }
    throw "No existing BluePrinceArchipelago mod was found under $plugins."
}

function Get-UpdateZip($destination) {
    if ($env:BLUE_PRINCE_SOURCE_ZIP) {
        if (-not (Test-Path -LiteralPath $env:BLUE_PRINCE_SOURCE_ZIP)) { throw "ZIP not found: $env:BLUE_PRINCE_SOURCE_ZIP" }
        return $env:BLUE_PRINCE_SOURCE_ZIP
    }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $url = $fallbackUrl
    $digest = $null
    try {
        $releases = Invoke-RestMethod -Uri $releaseApi -Headers @{ 'User-Agent' = 'BluePrince-Updater' } -TimeoutSec 15
        foreach ($release in $releases) {
            if ($release.draft) { continue }
            $asset = $release.assets | Where-Object { $_.name -eq 'BluePrinceArchipelago-BepInEx.zip' } | Select-Object -First 1
            if ($asset) { $url = $asset.browser_download_url; $digest = $asset.digest; break }
        }
    } catch { Write-Host 'Release lookup unavailable; using the published fallback URL.' }
    $zip = Join-Path $destination 'BluePrinceArchipelago-BepInEx.zip'
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -TimeoutSec 60
    if ($digest -and $digest.StartsWith('sha256:')) {
        $actual = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $digest.Substring(7).ToLowerInvariant()) { throw 'Downloaded ZIP checksum did not match GitHub.' }
    }
    return $zip
}

try {
    $running = @(Get-Process -Name 'BLUE PRINCE', 'BluePrince' -ErrorAction SilentlyContinue)
    if ($running.Count) { throw 'Close Blue Prince before updating, then run this again.' }
    $game = $null
    if ($env:BLUE_PRINCE_GAME_DIR) { $game = Resolve-GameRoot $env:BLUE_PRINCE_GAME_DIR }
    else {
        $candidates = @(Find-GameRoots)
        if ($candidates.Count -eq 1) { $game = $candidates[0] }
        else { $game = Resolve-GameRoot (Select-GameRoot) }
    }
    $plugin = Find-Plugin $game
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = if ($env:BLUE_PRINCE_BACKUP_DIR) { $env:BLUE_PRINCE_BACKUP_DIR } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BluePrince-AP-Backups' }
    New-Item -ItemType Directory -Force -Path $backup | Out-Null
    $save = if ($env:BLUE_PRINCE_SAVE_FILE) { $env:BLUE_PRINCE_SAVE_FILE } else { Join-Path $env:USERPROFILE 'AppData\LocalLow\Dogubomb\BLUE PRINCE\storage\MtHollyBlueprint.es3' }
    if (Test-Path -LiteralPath $save) { Copy-Item -LiteralPath $save -Destination (Join-Path $backup "MtHollyBlueprint-$stamp.es3") -ErrorAction Stop }
    $temp = Join-Path ([IO.Path]::GetTempPath()) ("BluePrinceUpdate-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $temp | Out-Null
    $zip = Get-UpdateZip $temp
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        foreach ($name in $files) {
            $entry = $archive.GetEntry("BluePrinceArchipelago/$name")
            if (-not $entry) { $entry = $archive.GetEntry($name) }
            if (-not $entry -or $entry.Length -eq 0) { throw "ZIP is missing $name; nothing was changed." }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $temp $name), $true)
        }
    } finally { $archive.Dispose() }
    $old = Join-Path $temp 'old'
    New-Item -ItemType Directory -Force -Path $old | Out-Null
    foreach ($name in $files) {
        $target = Join-Path $plugin $name
        if (Test-Path -LiteralPath $target) { Copy-Item -LiteralPath $target -Destination (Join-Path $old $name) -ErrorAction Stop }
    }
    $changed = @()
    try {
        foreach ($name in $files) {
            $target = Join-Path $plugin $name
            $changed += $name
            Copy-Item -LiteralPath (Join-Path $temp $name) -Destination $target -Force -ErrorAction Stop
        }
    } catch {
        foreach ($name in $changed) {
            $target = Join-Path $plugin $name
            $previous = Join-Path $old $name
            if (Test-Path -LiteralPath $previous) { Copy-Item -LiteralPath $previous -Destination $target -Force }
            else { Remove-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue }
        }
        throw
    }
    Write-Host "Updated Blue Prince mod in $plugin."
    Write-Host 'SessionData was preserved. Reopen Blue Prince and reconnect to the same slot.'
} catch {
    $code = 1
    Write-Host "Update failed: $($_.Exception.Message)"
} finally {
    if ($temp -and (Test-Path -LiteralPath $temp)) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
    if ($env:BLUE_PRINCE_NO_PAUSE -ne '1') { Read-Host 'Press Enter to close' | Out-Null }
}
exit $code
