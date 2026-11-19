# SWF 安装 / 升级脚本（Windows 包装）：通过 Git for Windows 自带的 sh 调用 install.sh
# 用法：powershell -File install/install.ps1 <目标项目目录> [--tools claude,codex] [--force] [--with-standards] [--with-ui]
$ErrorActionPreference = 'Stop'
$git = (Get-Command git -ErrorAction Stop).Source
$gitRoot = Split-Path (Split-Path $git -Parent) -Parent
$sh = Join-Path $gitRoot 'bin\sh.exe'
if (-not (Test-Path $sh)) { throw "未找到 Git for Windows 的 sh.exe：$sh" }
$script = Join-Path $PSScriptRoot 'install.sh'
& $sh $script @args
exit $LASTEXITCODE
