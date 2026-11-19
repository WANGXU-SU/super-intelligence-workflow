#!/bin/sh
# SWF 安装 / 升级脚本（幂等）：把 template/ 复制进目标项目，并按需分发 skills/。
# 用法：sh install/install.sh <目标项目目录> [--tools claude,codex,cursor,gemini,copilot] [--force] [--with-standards] [--with-ui]

set -eu

SRC=$(cd "$(dirname "$0")/.." && pwd)
TARGET=""
TOOLS=""
FORCE=0
INIT_ARGS=""

while [ $# -gt 0 ]; do
  case "$1" in
    --tools) TOOLS="$2"; shift 2 ;;
    --tools=*) TOOLS="${1#--tools=}"; shift ;;
    --force) FORCE=1; shift ;;
    --with-standards|--with-ui) INIT_ARGS="$INIT_ARGS $1"; shift ;;
    -h|--help) sed -n '2,3p' "$0"; exit 0 ;;
    *)
      if [ -z "$TARGET" ]; then TARGET="$1"; shift
      else printf '[install] 未知参数：%s\n' "$1" >&2; exit 2
      fi
      ;;
  esac
done

[ -n "$TARGET" ] || { printf '[install] 请指定目标项目目录\n' >&2; exit 2; }
[ -d "$TARGET" ] || { printf '[install] 目录不存在：%s\n' "$TARGET" >&2; exit 2; }
TARGET=$(cd "$TARGET" && pwd)

# 1. 旧版目录提示（不自动删除，交给开发者确认）
if [ -d "$TARGET/.workflow" ]; then
  printf '[install] 提示：发现旧版 .workflow/ 目录，确认无本地改动后请手动删除；.workflow.local.md 可改名为 .swf.local.md\n'
fi

# 2. swf/ 为纯通用只读资产包，整包替换
rm -rf "$TARGET/swf"
cp -R "$SRC/template/swf" "$TARGET/swf"
printf '[install] 已安装 swf/（版本 %s）\n' "$(cat "$SRC/VERSION")"

# 3. 根目录入口文件：不存在则复制；属于 SWF 的旧版本则覆盖；其他内容默认跳过（--force 强制覆盖）
for f in AGENTS.md CLAUDE.md GEMINI.md; do
  if [ ! -f "$TARGET/$f" ]; then
    cp "$SRC/template/$f" "$TARGET/$f"
    printf '[install] 已生成 %s\n' "$f"
  elif [ "$FORCE" -eq 1 ] || grep -q 'Super Intelligence Workflow\|@AGENTS.md' "$TARGET/$f"; then
    cp "$SRC/template/$f" "$TARGET/$f"
    printf '[install] 已更新 %s\n' "$f"
  else
    printf '[install] 跳过 %s：已存在且不是 SWF 生成的文件（如需覆盖加 --force，或手动合并）\n' "$f"
  fi
done

# 4. 分发 Skill 到各工具读取目录
#    注意：各工具的项目级 Skill 目录以其官方文档为准，下表为初始约定，发布前须逐一核实。
skill_dir() {
  case "$1" in
    claude) echo ".claude/skills" ;;
    codex) echo ".agents/skills" ;;
    cursor) echo ".cursor/skills" ;;
    gemini) echo ".gemini/skills" ;;
    copilot) echo ".github/skills" ;;
    *) echo "" ;;
  esac
}
if [ -n "$TOOLS" ]; then
  OLD_IFS=$IFS; IFS=','
  for tool in $TOOLS; do
    dir=$(skill_dir "$tool")
    if [ -z "$dir" ]; then
      printf '[install] 未知工具：%s（支持 claude,codex,cursor,gemini,copilot）\n' "$tool" >&2
      continue
    fi
    mkdir -p "$TARGET/$dir"
    for s in "$SRC"/skills/swf-*; do
      rm -rf "$TARGET/$dir/$(basename "$s")"
      cp -R "$s" "$TARGET/$dir/"
    done
    printf '[install] 已分发 Skill 到 %s\n' "$dir"
  done
  IFS=$OLD_IFS
fi

# 5. 运行项目初始化（生成 docs/、scripts/project-checks.sh、.swf.local.md 并启用钩子）
# shellcheck disable=SC2086
(cd "$TARGET" && sh swf/init.sh $INIT_ARGS)
printf '[install] 完成。下一步：在项目中让 AI 运行 sh swf/status.sh（或调用 swf-1-session）。\n'
