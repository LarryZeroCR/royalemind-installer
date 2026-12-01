# Filled with the payload hash by build_windows_installer.py.
param([switch]$ExtractOnly)
$ErrorActionPreference='Stop'
$expectedHash='__PAYLOAD_SHA256__'
$appRoot=Join-Path $env:LOCALAPPDATA ('RoyalMind\versions\'+$expectedHash.Substring(0,16)+'\RoyalMind')
try {
    if(-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64' -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { throw 'This preview requires Windows x64 (Intel or AMD).' }
    $payload=Join-Path $PSScriptRoot 'payload.zip'
    if((Get-FileHash -LiteralPath $payload -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedHash) { throw 'The download is damaged. Download RoyalMind again.' }
    Write-Host 'Installing the RoyalMind Windows preview...'
    Write-Host ('App folder: '+$appRoot)
    Write-Host 'Internet is required. Python, app dependencies and MuMu download during setup.'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::OpenRead($payload)
    $versionRoot=Split-Path -Parent $appRoot
    $versionPrefix=[IO.Path]::GetFullPath($versionRoot)+[IO.Path]::DirectorySeparatorChar
    New-Item -ItemType Directory -Path $versionRoot -Force | Out-Null
    $lockStream=[IO.File]::Open((Join-Path $versionRoot '.installer.lock'),'OpenOrCreate','ReadWrite','None')
    try {
        foreach($entry in $archive.Entries) {
            $target=[IO.Path]::GetFullPath((Join-Path $versionRoot $entry.FullName))
            if(-not $target.StartsWith($versionPrefix,[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid archive path.' }
            if($entry.Name) {
                New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$target,$true)
            }
        }
    } finally { $archive.Dispose(); $lockStream.Dispose() }
    if($ExtractOnly) { Write-Host 'Payload verified and extracted. No dependencies, shortcuts or emulator changes were made.'; exit 0 }
    $shell=New-Object -ComObject WScript.Shell
    foreach($shortcutFolder in @([Environment]::GetFolderPath('Desktop'),[Environment]::GetFolderPath('Programs'))) {
        if(-not $shortcutFolder) { continue }
        $shortcut=$shell.CreateShortcut((Join-Path $shortcutFolder 'RoyalMind.lnk'))
        $shortcut.TargetPath=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $shortcut.Arguments='-NoProfile -ExecutionPolicy Bypass -File "'+(Join-Path $appRoot 'scripts\launch_app.ps1')+'"'
        $shortcut.WorkingDirectory=$appRoot
        $shortcut.Description='RoyalMind LarryZero Windows preview'
        $shortcut.Save()
    }
    if((Test-Path -LiteralPath (Join-Path $appRoot 'runtime\app-installed.json')) -and (Test-Path -LiteralPath (Join-Path $appRoot '.venv\Scripts\pythonw.exe'))) {
        & (Join-Path $appRoot 'scripts\launch_app.ps1')
    } else {
        & (Join-Path $appRoot 'Setup-RoyalMind.ps1')
        if($LASTEXITCODE) { throw 'App setup did not finish. Use the RoyalMind shortcut to retry.' }
    }
} catch {
    Write-Host ('Setup stopped: '+$_.Exception.Message) -ForegroundColor Red
    Write-Host ('App folder: '+$appRoot)
    Write-Host 'Run this installer again to retry. Existing game accounts stay in MuMu.'
    Read-Host 'Press Enter to close'
    exit 1
}
