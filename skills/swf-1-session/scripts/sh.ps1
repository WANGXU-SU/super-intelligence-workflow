# Run an SWF shell script from Windows PowerShell with the sh.exe bundled in Git for Windows.
# Use this when PowerShell cannot find `sh` (Git's sh is usually not on PATH, and `bash` may be WSL).
# Usage: powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/status.sh
#        powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/doctor.sh
# Keep this file ASCII-only: Windows PowerShell 5.1 reads BOM-less files in the system code page.
$ErrorActionPreference = 'Stop'
if ($args.Count -lt 1) { throw 'usage: sh.ps1 <script.sh> [args...]' }

# Find bin\sh.exe of Git for Windows: walk up from git.exe (<GitRoot>\cmd, \bin or \mingw64\bin);
# Scoop / Chocolatey put a shim elsewhere, so fall back to `git --exec-path` (<GitRoot>/mingw64/libexec/git-core).
function Find-GitSh {
  $git = (Get-Command git -ErrorAction Stop).Source
  # Look for bin\sh.exe in the given directory and up to 4 parents
  $search = {
    param($start)
    $dir = $start
    for ($i = 0; $i -lt 5 -and $dir; $i++) {
      $candidate = Join-Path $dir 'bin\sh.exe'
      if (Test-Path $candidate) { return $candidate }
      $dir = Split-Path $dir -Parent
    }
  }
  # Try the directory of git.exe first (works for normal installs); only ask git --exec-path when that fails, to save a process
  $found = & $search (Split-Path $git -Parent)
  if ($found) { return $found }
  try { $exec = & git --exec-path 2>$null | Select-Object -First 1 } catch { $exec = $null }
  if ($exec) {
    $found = & $search (([string]$exec).Trim() -replace '/', '\')
    if ($found) { return $found }
  }
  throw "sh.exe from Git for Windows not found near: $git"
}
$sh = Find-GitSh

# Scripts print UTF-8; make the console decode it as UTF-8 so Chinese output is not garbled.
# Without a console (output redirected by an AI tool) setting it can throw: ignore that.
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = [System.Text.Encoding]::UTF8

$rest = @()
if ($args.Count -gt 1) { $rest = $args[1..($args.Count - 1)] }
# Text on stderr must not stop the run (Windows PowerShell 5.1 turns it into errors when redirected).
$ErrorActionPreference = 'Continue'
& $sh $args[0] @rest
exit $LASTEXITCODE
