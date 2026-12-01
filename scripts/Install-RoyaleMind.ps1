<#
.SYNOPSIS
    Downloads, verifies, and optionally launches the official RoyaleMind Windows installer.
.DESCRIPTION
    Fetches https://download.royalemind.com/latest.json and RoyaleMind-Setup.exe.sha256,
    downloads the Windows x64 NSIS installer, verifies its SHA-256 checksum (and its
    Ed25519 minisign signature when minisign.exe is installed), and launches the installer
    unless -DownloadOnly is specified.
.PARAMETER Destination
    Optional folder where the verified installer EXE will be saved. Defaults to %TEMP%\RoyaleMind-Download.
.PARAMETER DownloadOnly
    Download and verify the installer without running it.
.PARAMETER RequireSignature
    Fail if minisign.exe is not installed to verify the Ed25519 signature from latest.json.
#>
[CmdletBinding()]
param(
    [string]$Destination = (Join-Path $env:TEMP 'RoyaleMind-Download'),
    [switch]$DownloadOnly,
    [switch]$RequireSignature
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$ManifestUrl = 'https://download.royalemind.com/latest.json'
$ChecksumUrl = 'https://download.royalemind.com/RoyaleMind-Setup.exe.sha256'
$PubKeyPath  = Join-Path (Split-Path -Parent $PSScriptRoot) 'keys\updater.pub'

if (-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64' -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64') {
    throw 'RoyaleMind requires 64-bit Windows (x64 Intel or AMD).'
}

New-Item -ItemType Directory -Path $Destination -Force | Out-Null

Write-Host "Fetching release manifest from $ManifestUrl ..."
$manifest = Invoke-RestMethod -Uri $ManifestUrl -UseBasicParsing -TimeoutSec 30
$platform = $manifest.platforms.'windows-x86_64'
if (-not $platform -or -not $platform.url) {
    throw 'Release manifest did not include a windows-x86_64 installer URL.'
}

$installerUrl = [string]$platform.url
if (-not $installerUrl.StartsWith('https://download.royalemind.com/', [StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing unexpected download host: $installerUrl"
}

Write-Host "Fetching published SHA-256 from $ChecksumUrl ..."
$checksumLine = (Invoke-RestMethod -Uri $ChecksumUrl -UseBasicParsing -TimeoutSec 30).Trim()
$expectedHash = ($checksumLine -split '\s+')[0].ToLowerInvariant()
if ($expectedHash -notmatch '^[0-9a-f]{64}$') {
    throw "Invalid SHA-256 format returned by $ChecksumUrl"
}

$fileName = [System.IO.Path]::GetFileName(([System.Uri]$installerUrl).AbsolutePath)
if (-not $fileName -or -not $fileName.EndsWith('.exe', [StringComparison]::OrdinalIgnoreCase)) {
    $fileName = "RoyaleMind-$($manifest.version)-Setup.exe"
}
$installerPath = Join-Path $Destination $fileName

Write-Host "Downloading RoyaleMind v$($manifest.version) ($installerUrl) ..."
Invoke-WebRequest -Uri $installerUrl -OutFile $installerPath -UseBasicParsing -TimeoutSec 300

$actualHash = (Get-FileHash -LiteralPath $installerPath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actualHash -ne $expectedHash) {
    Remove-Item -LiteralPath $installerPath -Force -ErrorAction SilentlyContinue
    throw "SHA-256 mismatch!`nExpected: $expectedHash`nActual:   $actualHash"
}
Write-Host "SHA-256 verified: $actualHash" -ForegroundColor Green

$minisign = Get-Command minisign -ErrorAction SilentlyContinue
if ($minisign -and $platform.signature -and (Test-Path -LiteralPath $PubKeyPath)) {
    $sigPath = "$installerPath.minisig"
    try {
        $sigBytes = [System.Convert]::FromBase64String([string]$platform.signature)
        [System.IO.File]::WriteAllBytes($sigPath, $sigBytes)
        & $minisign.Source -Vm $installerPath -p $PubKeyPath -x $sigPath
        if ($LASTEXITCODE -ne 0) {
            Remove-Item -LiteralPath $installerPath -Force -ErrorAction SilentlyContinue
            throw 'Ed25519 minisign signature verification failed.'
        }
        Write-Host 'Ed25519 minisign signature verified.' -ForegroundColor Green
    } finally {
        Remove-Item -LiteralPath $sigPath -Force -ErrorAction SilentlyContinue
    }
} elseif ($RequireSignature) {
    throw 'minisign.exe was not found on PATH (required by -RequireSignature). Install minisign from https://jedisct1.github.io/minisign/.'
} else {
    Write-Host 'Note: minisign.exe not found on PATH; skipped optional Ed25519 signature check (SHA-256 verified).'
}

if ($DownloadOnly) {
    Write-Host "Verified installer saved to: $installerPath"
    exit 0
}

Write-Host "Launching $installerPath ..."
Start-Process -FilePath $installerPath
