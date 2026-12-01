# Run an SWF shell script from Windows PowerShell with the sh.exe bundled in Git for Windows.
# Use this when PowerShell cannot find `sh` (Git's sh is usually not on PATH, and `bash` may be WSL).
# Usage: powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/status.sh
#        powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/doctor.sh
# Keep this file ASCII-only: Windows PowerShell 5.1 reads BOM-less files in the system code page.
$ErrorActionPreference = 'Stop'
if ($args.Count -lt 1) { throw 'usage: sh.ps1 <script.sh> [args...]' }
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
# Scripts print UTF-8; make the console decode it as UTF-8 so Chinese output is not garbled.
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$rest = @()
if ($args.Count -gt 1) { $rest = $args[1..($args.Count - 1)] }
& $sh $args[0] @rest
exit $LASTEXITCODE
