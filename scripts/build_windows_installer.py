"""Build a single EXE with Windows IExpress; no installed runtime required to start."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]


def build(bundle_zip, destination):
    bundle_zip=Path(bundle_zip).resolve()
    destination=Path(destination).resolve()
    if destination.exists():raise ValueError('Choose a new output filename; releases are never overwritten.')
    destination.parent.mkdir(parents=True,exist_ok=True)
    payload_hash=hashlib.sha256(bundle_zip.read_bytes()).hexdigest()
    iexpress=Path(os.environ['WINDIR'])/'System32/iexpress.exe'
    with tempfile.TemporaryDirectory(prefix='royalmind-installer-') as temporary:
        stage=Path(temporary)
        shutil.copyfile(bundle_zip,stage/'payload.zip')
        bootstrap=(ROOT/'scripts/installer/Bootstrap.ps1').read_text(encoding='utf-8').replace('__PAYLOAD_SHA256__',payload_hash)
        (stage/'Bootstrap.ps1').write_text(bootstrap,encoding='utf-8-sig')
        (stage/'Install.cmd').write_bytes(b'@echo off\r\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Bootstrap.ps1"\r\nexit /b %errorlevel%\r\n')
        # IExpress produces an unsigned self-extractor. It waits for Install.cmd,
        # which keeps extraction files alive until the setup process finishes.
        sed=f'''[Version]
Class=IEXPRESS
SEDVersion=3
[Options]
PackagePurpose=InstallApp
ShowInstallProgramWindow=1
HideExtractAnimation=0
UseLongFileName=1
InsideCompressed=0
CAB_FixedSize=0
CAB_ResvCodeSigning=0
RebootMode=N
InstallPrompt=Install RoyalMind? Setup downloads Python, app dependencies, and MuMu if needed. Complete MuMu installation and sign in inside the emulator.
DisplayLicense=
FinishMessage=
TargetName={stage / 'RoyalMind-Setup.exe'}
FriendlyName=RoyalMind Windows Preview Setup
AppLaunched=cmd.exe /d /c Install.cmd
PostInstallCmd=<None>
AdminQuietInstCmd=
UserQuietInstCmd=
SourceFiles=SourceFiles
[Strings]
FILE0="payload.zip"
FILE1="Bootstrap.ps1"
FILE2="Install.cmd"
[SourceFiles]
SourceFiles0={stage}{os.sep}
[SourceFiles0]
%FILE0%=
%FILE1%=
%FILE2%=
'''
        (stage/'installer.sed').write_text(sed,encoding='ascii')
        subprocess.run([str(iexpress),'/N','/Q',str(stage/'installer.sed')],check=True,timeout=180,cwd=stage)
        built=stage/'RoyalMind-Setup.exe'
        if not built.exists() or built.stat().st_size<bundle_zip.stat().st_size//2:
            raise RuntimeError('IExpress did not produce a complete installer.')
        shutil.copyfile(built,destination)
    checksum=hashlib.sha256(destination.read_bytes()).hexdigest()
    destination.with_suffix('.exe.sha256').write_text(checksum+'  '+destination.name+'\n',encoding='ascii')
    result=dict(exe=str(destination),bytes=destination.stat().st_size,sha256=checksum,payload_sha256=payload_hash,signed=False)
    destination.with_suffix('.release.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    print(json.dumps(result))
    return destination


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--bundle',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    args=parser.parse_args()
    build(args.bundle,args.out)
