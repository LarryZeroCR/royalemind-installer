# RoyaleMind Windows Installer

Open-source Windows download, verification, and bootstrapper scripts for **RoyaleMind** (`RoyaleMind-Setup.exe`).

This repository exists so anyone can read every line of how the Windows installer is downloaded, verified, and packaged before running it.

> **Scope:** This repository contains **only** the Windows installer, download/verification scripts, public updater key, and MuMu setup helper. The core RoyaleMind desktop application and remote inference service are closed-source.

---

## Why Windows SmartScreen may show a warning

`RoyaleMind-Setup.exe` is an indie Windows desktop app and is not yet signed with a paid Extended Validation (EV) Authenticode certificate, so Microsoft Defender SmartScreen shows **"Windows protected your PC"** on new releases until enough downloads build reputation.

Every release **is** cryptographically signed with our Ed25519 **minisign** key ([`keys/updater.pub`](keys/updater.pub)) and published alongside a SHA-256 checksum (`RoyaleMind-Setup.exe.sha256`).

---

## What the installer downloads and touches

When downloading and installing RoyaleMind on Windows:

1. **Release manifest & checksum** — `https://download.royalemind.com/latest.json` and `https://download.royalemind.com/RoyaleMind-Setup.exe.sha256`
2. **Windows NSIS installer** — `https://download.royalemind.com/RoyaleMind-Setup.exe` (and versioned `RoyaleMind-<version>-Customer-Setup.exe`)
   - Standard [Tauri v2 NSIS](https://v2.tauri.app/distribute/windows-installer/) **current-user** installer (`installMode: currentUser` — see [`config/tauri-installer.json`](config/tauri-installer.json)).
   - Installs into `%LOCALAPPDATA%\RoyaleMind`. Does **not** require administrator privileges.
   - Uninstallable anytime from **Windows Settings → Apps → Installed apps**.
3. **Microsoft Edge WebView2** — standard Tauri Windows runtime bootstrapper, downloaded automatically by the NSIS installer only if WebView2 is not already installed on your PC.
4. **MuMu Player (optional, only if not already installed)** — [`scripts/MuMu-Setup.ps1`](scripts/MuMu-Setup.ps1) downloads the official MuMu Windows installer from `https://api.mumuplayer.com/api/dl/win?channel=gw-win-download`, checks that its Authenticode signature is a valid **NetEase** signature, and opens the official installer UI so you stay in control.

---

## Verify before you run

### Option 1: Download + verify with PowerShell (recommended)

Clone or download this repo, inspect [`scripts/Install-RoyaleMind.ps1`](scripts/Install-RoyaleMind.ps1), and run:

```powershell
# Download and verify SHA-256 (and minisign signature if minisign is installed) WITHOUT running the installer:
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-RoyaleMind.ps1 -DownloadOnly

# Or download, verify, and launch the installer:
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-RoyaleMind.ps1
```

### Option 2: Verify an already-downloaded `RoyaleMind-Setup.exe`

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Verify-RoyaleMindInstaller.ps1 -InstallerPath "$env:USERPROFILE\Downloads\RoyaleMind-Setup.exe"
```

Or check the SHA-256 manually in any PowerShell window:

```powershell
(Get-FileHash "$env:USERPROFILE\Downloads\RoyaleMind-Setup.exe" -Algorithm SHA256).Hash.ToLower()
(Invoke-RestMethod "https://download.royalemind.com/RoyaleMind-Setup.exe.sha256").Trim()
```

### Option 3: Verify the Ed25519 minisign signature directly

If you have [`minisign`](https://jedisct1.github.io/minisign/) installed:

```bash
curl -fsSL https://download.royalemind.com/latest.json -o latest.json
URL=$(jq -r '.platforms["windows-x86_64"].url' latest.json)
jq -r '.platforms["windows-x86_64"].signature' latest.json | base64 -d > installer.exe.minisig
curl -fsSL "$URL" -o installer.exe
minisign -Vm installer.exe -p keys/updater.pub -x installer.exe.minisig
```

### Option 4: Check automated GitHub Actions verification

The workflow [`.github/workflows/verify-live-release.yml`](.github/workflows/verify-live-release.yml) runs on GitHub-hosted runners to download the live `latest.json`, `RoyaleMind-Setup.exe`, and `RoyaleMind-Setup.exe.sha256` from `download.royalemind.com` and verify both the SHA-256 checksum and the Ed25519 minisign signature against [`keys/updater.pub`](keys/updater.pub).

---

## Repository layout

| Path | Purpose |
| --- | --- |
| [`scripts/Install-RoyaleMind.ps1`](scripts/Install-RoyaleMind.ps1) | Transparent downloader that fetches `latest.json`, verifies SHA-256 + optional minisign signature, and launches the installer (`-DownloadOnly` supported). |
| [`scripts/Verify-RoyaleMindInstaller.ps1`](scripts/Verify-RoyaleMindInstaller.ps1) | Standalone SHA-256, minisign, and Authenticode verifier for a local `RoyaleMind-Setup.exe`. |
| [`scripts/MuMu-Setup.ps1`](scripts/MuMu-Setup.ps1) | Locates an existing MuMu Player installation or downloads the official NetEase installer after verifying its Authenticode signature. |
| [`scripts/installer/Bootstrap.ps1`](scripts/installer/Bootstrap.ps1) | Self-extracting bootstrapper script (verifies payload SHA-256, prevents archive path traversal, extracts to `%LOCALAPPDATA%`, creates shortcuts). |
| [`scripts/build_windows_installer.py`](scripts/build_windows_installer.py) | Packager script for building a Windows IExpress self-extractor around `Bootstrap.ps1` and outputting `.exe.sha256`. |
| [`config/tauri-installer.json`](config/tauri-installer.json) | Public Tauri v2 NSIS installer and updater configuration (`installMode: currentUser`, updater endpoint, and public key). |
| [`keys/updater.pub`](keys/updater.pub) | Public Ed25519 minisign key used to verify `latest.json` installer signatures. |
| [`.github/workflows/verify-live-release.yml`](.github/workflows/verify-live-release.yml) | Automated GitHub Actions check verifying live download hashes and signatures. |

---

## License

MIT License — see [`LICENSE`](LICENSE).
