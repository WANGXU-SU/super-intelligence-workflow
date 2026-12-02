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
MAX=14848
# 按 LF 计算：Windows 上 core.autocrlf 检出的 CRLF 不算进体积，各平台结果一致
SIZE=$(LC_ALL=C tr -d '\r' < "$ROOT/template/AGENTS.md" | wc -c | tr -d ' ')
if [ "$SIZE" -gt "$MAX" ]; then
  printf 'template/AGENTS.md 有 %s 字节，超过上限 %s：把细则移到 swf/guide/、删掉已到退场条件的规则，再提交\n' "$SIZE" "$MAX" >&2
  exit 1
fi
printf 'AGENTS.md 体积：%s / %s 字节\n' "$SIZE" "$MAX"

# 插件清单必须是合法的 JSON（清单写坏了工具会直接跳过这个插件）。用本机有的 python 或 node 解析，都没有时跳过并说明
JSON_TOOL=""
for t in python3 python node; do
  if command -v "$t" >/dev/null 2>&1 && "$t" --version >/dev/null 2>&1; then JSON_TOOL=$t; break; fi
done
JBAD=""
if [ -n "$JSON_TOOL" ]; then
  for f in "$ROOT"/.*-plugin/*.json "$ROOT"/.agents/plugins/*.json "$ROOT"/gemini-extension.json "$ROOT"/hooks/hooks.json "$ROOT"/template/.gemini/settings.json; do
    [ -f "$f" ] || continue
    case "$JSON_TOOL" in
      node) node -e 'JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))' "$f" 2>/dev/null || JBAD="$JBAD ${f#"$ROOT"/}" ;;
      *) "$JSON_TOOL" -c 'import json,sys; json.load(open(sys.argv[1], encoding="utf-8"))' "$f" 2>/dev/null || JBAD="$JBAD ${f#"$ROOT"/}" ;;
    esac
  done
  [ -z "$JBAD" ] || { printf '插件清单不是合法的 JSON：%s\n' "$JBAD" >&2; exit 1; }
  printf '插件清单都是合法的 JSON\n'
else
  printf '跳过插件清单的 JSON 检查：本机没有 python 或 node\n'
fi

# 文档里的相对链接必须指向存在的文件：Markdown 的 ](路径)，以及 flow.html 的 href。
# 跳过代码块里的示例、网址、页内锚点；模板里指向项目运行时才有的 docs/ 的链接不查
LBAD=""
for f in "$ROOT"/README.md "$ROOT"/CHANGELOG.md $(find "$ROOT/template" "$ROOT/skills" -name '*.md' -not -path '*/swf-dist/*') "$ROOT/template/swf/flow.html"; do
  [ -f "$f" ] || continue
  d=$(dirname "$f")
  for l in $(LC_ALL=C tr -d '\r' < "$f" | awk '/^```/ { fc = !fc; next } !fc' \
      | grep -oE '\]\([^)[:space:]]+\)|href="[^"]+"' | sed -e 's/^](//' -e 's/)$//' -e 's/^href="//' -e 's/"$//'); do
    case "$l" in http:*|https:*|mailto:*|\#*) continue ;; esac
    p=${l%%#*}
    [ -n "$p" ] || continue
    case "$f:$p" in "$ROOT"/template/*:docs/*|"$ROOT"/template/*:*/docs/*) continue ;; esac
    [ -e "$d/$p" ] || LBAD="$LBAD ${f#"$ROOT"/} → $l;"
  done
done
[ -z "$LBAD" ] || { printf '文档里有指向不存在文件的链接：%s\n' "$LBAD" >&2; exit 1; }
printf '文档里的相对链接都能找到文件\n'
