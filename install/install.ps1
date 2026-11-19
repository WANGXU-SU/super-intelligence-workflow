# SWF install / upgrade wrapper for Windows: runs install.sh with the sh.exe bundled in Git for Windows.
# Usage: powershell -File install/install.ps1 <project-dir> [--tools claude,codex] [--force] [--with-standards] [--with-ui]
#        powershell -File install/install.ps1 --user [--tools claude]
# Keep this file ASCII-only: Windows PowerShell 5.1 reads BOM-less files in the system code page (e.g. GBK).
$ErrorActionPreference = 'Stop'
$git = (Get-Command git -ErrorAction Stop).Source
# git.exe may be <GitRoot>\cmd, <GitRoot>\bin or <GitRoot>\mingw64\bin: walk up until bin\sh.exe is found.
$sh = $null
$dir = Split-Path $git -Parent
for ($i = 0; $i -lt 4 -and $dir; $i++) {
  $candidate = Join-Path $dir 'bin\sh.exe'
  if (Test-Path $candidate) { $sh = $candidate; break }
  $dir = Split-Path $dir -Parent
}
if (-not $sh) { throw "sh.exe from Git for Windows not found near: $git" }
$script = Join-Path $PSScriptRoot 'install.sh'
& $sh $script @args
exit $LASTEXITCODE
