<#
.SYNOPSIS
    Verifies a local RoyaleMind Windows installer EXE against the published SHA-256 and Ed25519 signature.
.PARAMETER InstallerPath
    Path to a downloaded RoyaleMind-Setup.exe (or versioned RoyaleMind-*-Customer-Setup.exe).
.PARAMETER PublisherThumbprint
    Optional 40-character hex Authenticode certificate thumbprint if verifying a code-signed build.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$InstallerPath,
    [ValidatePattern('^[0-9A-Fa-f]{40}$')][string]$PublisherThumbprint
)

$ErrorActionPreference = 'Stop'

$file = Get-Item -LiteralPath $InstallerPath
if ($file.PSIsContainer -or $file.Extension -ine '.exe') {
    throw 'Select a Windows installer .exe file.'
}

$ManifestUrl = 'https://download.royalemind.com/latest.json'
$ChecksumUrl = 'https://download.royalemind.com/RoyaleMind-Setup.exe.sha256'
$PubKeyPath  = Join-Path (Split-Path -Parent $PSScriptRoot) 'keys\updater.pub'

$actualHash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
$checksumLine = (Invoke-RestMethod -Uri $ChecksumUrl -UseBasicParsing -TimeoutSec 30).Trim()
$expectedHash = ($checksumLine -split '\s+')[0].ToLowerInvariant()
$shaMatches = ($actualHash -eq $expectedHash)

$manifest = Invoke-RestMethod -Uri $ManifestUrl -UseBasicParsing -TimeoutSec 30
$minisignVerified = $null
$minisign = Get-Command minisign -ErrorAction SilentlyContinue
if ($minisign -and $manifest.platforms.'windows-x86_64'.signature -and (Test-Path -LiteralPath $PubKeyPath)) {
    $sigPath = Join-Path $env:TEMP ("rm-verify-" + [Guid]::NewGuid().ToString('N') + ".minisig")
    try {
        $sigBytes = [System.Convert]::FromBase64String([string]$manifest.platforms.'windows-x86_64'.signature)
        [System.IO.File]::WriteAllBytes($sigPath, $sigBytes)
        & $minisign.Source -Vm $file.FullName -p $PubKeyPath -x $sigPath *> $null
        $minisignVerified = ($LASTEXITCODE -eq 0)
    } finally {
        Remove-Item -LiteralPath $sigPath -Force -ErrorAction SilentlyContinue
    }
}

$authSig = Get-AuthenticodeSignature -LiteralPath $file.FullName
$authenticodeValid = ($authSig.Status -eq 'Valid' -and $authSig.SignatureType -eq 'Authenticode')
if ($PublisherThumbprint) {
    if (-not $authenticodeValid) { throw ("Installer Authenticode signature is not valid: " + $authSig.Status) }
    if ($authSig.SignerCertificate.Thumbprint -ine $PublisherThumbprint) { throw 'Unexpected publisher certificate thumbprint.' }
    if (-not $authSig.TimeStamperCertificate) { throw 'A trusted Authenticode timestamp is required.' }
}

$result = [ordered]@{
    installer          = $file.Name
    bytes              = $file.Length
    sha256             = $actualHash
    published_version  = $manifest.version
    published_sha256   = $expectedHash
    sha256_matches     = $shaMatches
    minisign_verified  = $minisignVerified
    authenticode_state = [string]$authSig.Status
}

$result | ConvertTo-Json -Depth 4
if (-not $shaMatches) {
    throw 'Installer SHA-256 does not match the currently published RoyaleMind-Setup.exe.sha256.'
}
if ($minisignVerified -eq $false) {
    throw 'Ed25519 minisign signature verification failed.'
}
