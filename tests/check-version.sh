#!/bin/sh
# 校验三处版本号一致：VERSION、template/swf/VERSION、.claude-plugin/plugin.json
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
V=$(tr -d '\r\n' < "$ROOT/VERSION")
T=$(tr -d '\r\n' < "$ROOT/template/swf/VERSION")
P=$(sed -n 's/.*"version"[ ]*:[ ]*"\([^"]*\)".*/\1/p' "$ROOT/.claude-plugin/plugin.json" | head -n 1)
if [ "$V" = "$T" ] && [ "$V" = "$P" ]; then
  printf '版本一致：%s\n' "$V"
else
  printf '版本不一致：VERSION=%s template=%s plugin=%s\n' "$V" "$T" "$P" >&2
  exit 1
fi
