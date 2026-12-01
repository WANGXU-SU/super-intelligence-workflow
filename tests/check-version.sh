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

# AGENTS.md 每个会话都常驻在上下文里，给它设上限：新增规则时先删掉或挪走旧的（细则放 swf/guide/），而不是一直加长
MAX=20480
SIZE=$(wc -c < "$ROOT/template/AGENTS.md" | tr -d ' ')
if [ "$SIZE" -gt "$MAX" ]; then
  printf 'template/AGENTS.md 有 %s 字节，超过上限 %s：把细则移到 swf/guide/、删掉已到退场条件的规则，再提交\n' "$SIZE" "$MAX" >&2
  exit 1
fi
printf 'AGENTS.md 体积：%s / %s 字节\n' "$SIZE" "$MAX"
