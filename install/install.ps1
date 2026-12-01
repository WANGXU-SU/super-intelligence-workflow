# SWF install / upgrade wrapper for Windows: runs install.sh with the sh.exe bundled in Git for Windows.
# Usage: powershell -File install/install.ps1 <project-dir> [--tools claude,codex] [--force]
#        powershell -File install/install.ps1 --user [--tools claude]
# Keep this file ASCII-only: Windows PowerShell 5.1 reads BOM-less files in the system code page (e.g. GBK).
$ErrorActionPreference = 'Stop'

# Find bin\sh.exe of Git for Windows: walk up from git.exe (<GitRoot>\cmd, \bin or \mingw64\bin);
# Scoop / Chocolatey put a shim elsewhere, so fall back to `git --exec-path` (<GitRoot>/mingw64/libexec/git-core).
function Find-GitSh {
  $git = (Get-Command git -ErrorAction Stop).Source
  $starts = @(Split-Path $git -Parent)
  try { $exec = & git --exec-path 2>$null } catch { $exec = $null }
  if ($exec) { $starts += ($exec.Trim() -replace '/', '\') }
  foreach ($start in $starts) {
    $dir = $start
    for ($i = 0; $i -lt 5 -and $dir; $i++) {
      $candidate = Join-Path $dir 'bin\sh.exe'
      if (Test-Path $candidate) { return $candidate }
      $dir = Split-Path $dir -Parent
    }
  }
  throw "sh.exe from Git for Windows not found near: $git"
}
$sh = Find-GitSh

# install.sh prints UTF-8; without a console setting the encoding can throw: ignore that.
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = [System.Text.Encoding]::UTF8

# Typed in an interactive PowerShell, `--tools claude,codex` arrives as an array: join it back with commas.
$rest = @()
foreach ($a in $args) {
  if ($a -is [array]) { $rest += ($a -join ',') } else { $rest += $a }
}
$script = Join-Path $PSScriptRoot 'install.sh'
$ErrorActionPreference = 'Continue'
& $sh $script @rest
exit $LASTEXITCODE
