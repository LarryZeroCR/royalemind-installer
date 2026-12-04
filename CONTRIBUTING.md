# Contributing

Thanks for helping with the RoyaleMind Windows launcher and installer. This repo holds only the installer,
download and verification scripts, the MuMu setup helper and the public updater key. The desktop app itself is
closed-source and is not in this repo.

## How to send a change

1. Fork this repo and clone your fork.
2. Make a branch: `git switch -c short-description`.
3. Make your change, then test it on Windows (see below).
4. Push to your fork and open a pull request against `main`. Fill in the PR template.
5. Two checks run on every PR, and both must pass before it can be merged:
   - **checks**: the automatic tests (script parsing, lint, config). They start within a few minutes.
   - **ai-review**: an automated first-pass code review, posted as a comment on your PR within about an hour.
     If it says "changes needed", push a fix to the same branch and it reviews the new version.
6. A maintainer makes the final call and merges.

Keep each PR to one change; small PRs get reviewed fastest.

## Testing on Windows

Customers run Windows PowerShell 5.1, so test with `powershell.exe`, not only `pwsh`:

```powershell
# Downloads and verifies the live release without running it:
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-RoyaleMind.ps1 -DownloadOnly

# Verifies a setup file you already have:
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Verify-RoyaleMindInstaller.ps1 -InstallerPath .\RoyaleMind-Setup.exe
```

To run the same lint as CI: `Install-Module PSScriptAnalyzer -Scope CurrentUser`, then
`Invoke-ScriptAnalyzer -Path scripts -Recurse -Severity Error,Warning`.

## Rules

- **Never weaken verification.** Changes must not skip or loosen the SHA-256, minisign or Authenticode checks, add
  download hosts without saying so in the README, or run anything before it is verified.
- **Don't touch `keys/`.** The updater public key is changed only by the maintainer; CI fails a PR that edits it.
- **No secrets.** Never commit tokens, private keys, signed builds (`*.exe`, `*.minisig`) or personal paths.
- **No admin rights.** The installer is per-user (`%LOCALAPPDATA%`); keep it that way.

## Questions

Open an issue, or ask in the RoyaleMind Discord.

By contributing you agree your work is released under the [MIT License](LICENSE).
