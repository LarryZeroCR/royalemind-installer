# PowerShell 5.1. Dot-source this file; loading it performs no installation.
function Find-RoyalMindMuMu {
    $roots=New-Object 'System.Collections.Generic.List[string]'
    foreach($base in @($env:ProgramFiles,${env:ProgramFiles(x86)},$env:LOCALAPPDATA)) {
        if($base) {
            foreach($product in @('MuMuPlayer','MuMu','MuMuPlayer-12.0','MuMuPlayerGlobal-12.0','MuMu Player 12')) {
                $roots.Add((Join-Path $base ('Netease\'+$product)))
            }
        }
    }
    foreach($branch in @('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        foreach($entry in @(Get-ItemProperty -Path $branch -ErrorAction SilentlyContinue)) {
            if($entry.DisplayName -match 'MuMu' -and $entry.InstallLocation) { $roots.Add($entry.InstallLocation.Trim('"')) }
        }
    }
    foreach($root in $roots) {
        foreach($suffix in @('','nx_main','shell')) {
            $folder=$root
            if($suffix) { $folder=Join-Path $root $suffix }
            if((Test-Path -LiteralPath (Join-Path $folder 'MuMuManager.exe')) -and (Test-Path -LiteralPath (Join-Path $folder 'adb.exe'))) { return $folder }
        }
    }
    return $null
}

function Assert-RoyalMindMuMuInstaller([string]$Path) {
    $signature=Get-AuthenticodeSignature -LiteralPath $Path
    if($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '(?i)\bNetEase\b') {
        throw 'MuMu installer signature is not a valid NetEase signature. Download MuMu from https://www.mumuplayer.com/download/ instead.'
    }
}

function Install-RoyalMindMuMu([string]$DownloadFolder) {
    $directory=Find-RoyalMindMuMu
    if($directory) { Write-Host 'Found an existing MuMu installation.'; return $directory }
    New-Item -ItemType Directory -Path $DownloadFolder -Force | Out-Null
    $installer=Join-Path $DownloadFolder 'MuMuInstaller.exe'
    Write-Host 'Downloading MuMu from its official Windows download endpoint...'
    # Endpoint used by the Windows button on mumuplayer.com/download/.
    Invoke-WebRequest -Uri 'https://api.mumuplayer.com/api/dl/win?channel=gw-win-download' -OutFile $installer -UseBasicParsing -TimeoutSec 300
    Assert-RoyalMindMuMuInstaller $installer
    Write-Host 'Complete the official MuMu installer, including any Windows administrator prompt.'
    Write-Host 'Leave this window open. Setup continues once MuMu is installed.'
    # MuMu has no verified silent-install contract here. Keep its consent/UI visible.
    $process=Start-Process -FilePath $installer -PassThru
    $deadline=(Get-Date).AddMinutes(30)
    $handoffReported=$false
    do {
        Start-Sleep -Seconds 3
        $directory=Find-RoyalMindMuMu
        if($directory) { return $directory }
        $process.Refresh()
        if($process.HasExited -and -not $handoffReported) {
            # Some bootstrappers exit after handing off to their real installer.
            Write-Host 'Waiting for MuMu to finish. Press Q here to skip and install it later.'
            $handoffReported=$true
        }
        if([Environment]::UserInteractive -and -not [Console]::IsInputRedirected -and [Console]::KeyAvailable) {
            if([Console]::ReadKey($true).Key -eq 'Q') { throw 'MuMu setup was skipped. Install it later, then use Connect automatically in the app.' }
        }
    } while((Get-Date) -lt $deadline)
    throw 'MuMu was not detected yet. Finish installing it, then use Find MuMu and Connect automatically in the app.'
}
