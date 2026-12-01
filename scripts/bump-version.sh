#!/bin/sh
# 升版本号：同时改 VERSION、template/swf/VERSION 和各工具插件清单里的 version，改完运行 tests/check-version.sh 校验
# 用法：sh scripts/bump-version.sh 0.12.1    （CHANGELOG.md 的新一节仍要手写）
set -eu
[ $# -eq 1 ] || { printf '用法：sh scripts/bump-version.sh <新版本号>\n' >&2; exit 2; }
NEW=$1
printf '%s' "$NEW" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || { printf '版本号格式应为 x.y.z：%s\n' "$NEW" >&2; exit 2; }
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
printf '%s\n' "$NEW" > VERSION
printf '%s\n' "$NEW" > template/swf/VERSION
for f in .claude-plugin/plugin.json .claude-plugin/marketplace.json .grok-plugin/marketplace.json \
         .cursor-plugin/plugin.json .cursor-plugin/marketplace.json .codex-plugin/plugin.json \
         gemini-extension.json .antigravity-plugin/plugin.json .devin-plugin/plugin.json .kimi-plugin/plugin.json; do
  sed -i.bak "s/\"version\"\([ ]*\):\([ ]*\)\"[^\"]*\"/\"version\"\1:\2\"$NEW\"/" "$f" && rm -f "$f.bak"
done
sh tests/check-version.sh
