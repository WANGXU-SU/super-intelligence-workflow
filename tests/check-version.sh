#!/bin/sh
# 校验版本号一致：VERSION、template/swf/VERSION，以及各工具插件清单里的 version
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
V=$(tr -d '\r\n' < "$ROOT/VERSION")
T=$(tr -d '\r\n' < "$ROOT/template/swf/VERSION")
BAD=""
[ "$V" = "$T" ] || BAD="$BAD template/swf/VERSION=$T"
for f in .claude-plugin/plugin.json .claude-plugin/marketplace.json .grok-plugin/marketplace.json \
         .cursor-plugin/plugin.json .cursor-plugin/marketplace.json .codex-plugin/plugin.json \
         gemini-extension.json .antigravity-plugin/plugin.json .devin-plugin/plugin.json .kimi-plugin/plugin.json; do
  [ -f "$ROOT/$f" ] || { BAD="$BAD $f=缺失"; continue; }
  P=$(sed -n 's/.*"version"[ ]*:[ ]*"\([^"]*\)".*/\1/p' "$ROOT/$f" | head -n 1)
  [ "$V" = "$P" ] || BAD="$BAD $f=${P:-无}"
done
if [ -z "$BAD" ]; then
  printf '版本一致：%s\n' "$V"
else
  printf '版本不一致：VERSION=%s，以下不同：%s\n' "$V" "$BAD" >&2
  exit 1
fi

# AGENTS.md 每个会话都常驻在上下文里，给它设上限：新增规则时先删掉或挪走旧的（细则放 swf/guide/），而不是一直加长
MAX=20480
# 按 LF 计算：Windows 上 core.autocrlf 检出的 CRLF 不算进体积，各平台结果一致
SIZE=$(LC_ALL=C tr -d '\r' < "$ROOT/template/AGENTS.md" | wc -c | tr -d ' ')
if [ "$SIZE" -gt "$MAX" ]; then
  printf 'template/AGENTS.md 有 %s 字节，超过上限 %s：把细则移到 swf/guide/、删掉已到退场条件的规则，再提交\n' "$SIZE" "$MAX" >&2
  exit 1
fi
printf 'AGENTS.md 体积：%s / %s 字节\n' "$SIZE" "$MAX"
