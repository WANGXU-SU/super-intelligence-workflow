#!/bin/sh
# SWF 安装 / 升级脚本（幂等）：把 template/ 复制进目标项目，并按需分发 skills/。
# 用法：sh install/install.sh <目标项目目录> [--tools claude,codex,cursor,gemini,copilot] [--forward claude,gemini|none] [--force]
#         --forward 只为在用的工具生成转发文件（claude → .claude/CLAUDE.md，gemini → .gemini/settings.json），不加时两个都生成；Codex、Cursor、Copilot 直接读 AGENTS.md
#       sh install/install.sh --user [--link] [--tools all|claude,codex,gemini,cursor,copilot]
#         用户级安装 Skill；未指定 --tools 时在终端中交互选择（可选全部），非交互环境默认全部。--link 改为链接到本仓库 skills/，之后改仓库即对所有工具生效；
#         不加 --link 时复制，并在 swf-1-session/swf-dist/ 附带发布包供自动接入项目。
#       sh install/install.sh --uninstall --user   （停用：删除各工具用户级目录中的 SWF Skill，只删 SWF 自己的条目，并提示移除会话钩子）

set -eu

SRC=$(cd "$(dirname "$0")/.." && pwd -P)
TARGET=""
TOOLS=""
FORWARD=""
FORCE=0
USER_MODE=0
LINK=0
UNINSTALL=0

is_windows() { case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) return 0 ;; esac; return 1; }

# 删除目录或链接：遇到链接（含 Windows 目录联接）只删链接本身，绝不跟随删除链接目标
remove_path() {
  if [ -L "$1" ]; then
    if is_windows; then
      MSYS2_ARG_CONV_EXCL="*" cmd /c rmdir "$(cygpath -w "$1")" >/dev/null 2>&1 || rm -f "$1"
    else
      rm -f "$1"
    fi
  elif [ -e "$1" ]; then
    rm -rf "$1"
  fi
  if [ -e "$1" ] || [ -L "$1" ]; then
    printf '[install] 无法删除 %s\n' "$1" >&2
    exit 1
  fi
}

# 建立目录链接：Windows 用目录联接（无需管理员权限），其他系统用符号链接
link_dir() {
  if is_windows; then
    MSYS2_ARG_CONV_EXCL="*" cmd /c mklink /J "$(cygpath -w "$2")" "$(cygpath -w "$1")" >/dev/null
  else
    ln -s "$1" "$2"
  fi
  if [ ! -L "$2" ] || [ ! -f "$2/SKILL.md" ]; then
    printf '[install] 建立链接失败：%s -> %s\n' "$2" "$1" >&2
    exit 1
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    --tools)
      [ $# -ge 2 ] || { printf '[install] --tools 后面要跟工具名，如 --tools claude,codex（支持 claude,codex,gemini,cursor,copilot,all）\n' >&2; exit 2; }
      TOOLS="$2"; shift 2 ;;
    --tools=*) TOOLS="${1#--tools=}"; shift ;;
    --forward)
      [ $# -ge 2 ] || { printf '[install] --forward 后面要跟工具名，如 --forward claude（支持 claude,gemini,none,all）\n' >&2; exit 2; }
      FORWARD="$2"; shift 2 ;;
    --forward=*) FORWARD="${1#--forward=}"; shift ;;
    --force) FORCE=1; shift ;;
    --user) USER_MODE=1; shift ;;
    --link) LINK=1; shift ;;
    --uninstall) UNINSTALL=1; shift ;;
    --with-standards|--with-ui) shift ;;  # 旧版参数：init.sh 现在默认建好全部目录，传了也不影响
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *)
      if [ -z "$TARGET" ]; then TARGET="$1"; shift
      else printf '[install] 未知参数：%s\n' "$1" >&2; exit 2
      fi
      ;;
  esac
done

# 转发文件的工具名同样先检查；不加 --forward 或写 all 时两个都生成，none 都不生成
case "${FORWARD:-all}" in all) FORWARD="claude,gemini" ;; none) FORWARD="" ;; esac
for tool in $(printf '%s' "$FORWARD" | tr ',' ' '); do
  case "$tool" in
    claude|gemini) ;;
    *) printf '[install] --forward 不认识：%s（支持 claude,gemini,none,all）\n' "$tool" >&2; exit 2 ;;
  esac
done
fwd() { case ",$FORWARD," in *",$1,"*) return 0 ;; esac; return 1; }

# 工具名在写入任何文件之前检查：认不出的直接停止（项目级原来只提示一句、照常安装，容易漏看）
if [ -n "$TOOLS" ] && [ "$TOOLS" != "all" ]; then
  for tool in $(printf '%s' "$TOOLS" | tr ',' ' '); do
    case "$tool" in
      claude|codex|gemini|cursor|copilot) ;;
      *) printf '[install] 未知工具：%s（支持 claude,codex,gemini,cursor,copilot）\n' "$tool" >&2; exit 2 ;;
    esac
  done
fi

# 用户级安装：各工具读取的用户级 Skill 目录有重叠，只装必要的目录，避免同一工具读到两份：
#   ~/.claude/skills  Claude Code（Cursor、Copilot CLI 也读取）
#   ~/.agents/skills  Codex、Gemini CLI（Copilot CLI 也读取）
#   ~/.cursor/skills  仅当未选 claude 时为 Cursor 安装
#   ~/.copilot/skills 仅当未选 claude、codex、gemini 时为 Copilot CLI 安装
# 清理改名前的旧 Skill（0.4.0 起 swf-2-bootstrap → swf-2-plan，swf-5-ship → swf-5-deliver）；只删 SWF 自己的条目
remove_legacy() {
  for old in swf-2-bootstrap swf-5-ship; do
    if [ -L "$1/$old" ] || grep -q 'SWF 工作流' "$1/$old/SKILL.md" 2>/dev/null; then
      remove_path "$1/$old"
      printf '[install] 已移除旧名称的 Skill：%s\n' "$1/$old"
    fi
  done
}

install_user_dir() {
  udir=$1
  mkdir -p "$udir"
  remove_legacy "$udir"
  for s in "$SRC"/skills/swf-*; do
    name=$(basename "$s")
    remove_path "$udir/$name"
    if [ "$LINK" -eq 1 ]; then
      link_dir "$s" "$udir/$name"
    else
      cp -R "$s" "$udir/"
    fi
  done
  if [ "$LINK" -eq 1 ]; then
    printf '[install] 已链接 Skill 到 %s（%s；指向 %s/skills，改仓库即生效）\n' "$udir" "$2" "$SRC"
  else
    # 附带发布包（template/ + 安装脚本），使 swf-1-session 在未接入的项目里能自动复制并初始化
    dist="$udir/swf-1-session/swf-dist"
    mkdir -p "$dist/install"
    cp -R "$SRC/template" "$dist/template"
    cp "$SRC/install/install.sh" "$dist/install/install.sh"
    cp "$SRC/VERSION" "$dist/VERSION"
    [ ! -f "$SRC/CHANGELOG.md" ] || cp "$SRC/CHANGELOG.md" "$dist/CHANGELOG.md"
    printf '[install] 已复制 Skill 到 %s（%s；附带发布包 %s）\n' "$udir" "$2" "$(cat "$SRC/VERSION")"
  fi
}

ALL_TOOLS="claude,codex,gemini,cursor,copilot"

# 交互选择工具：可多选（逗号或空格分隔，序号或名称均可），a 或直接回车为全部
choose_tools() {
  tries=0
  while [ "$tries" -lt 3 ]; do
    tries=$((tries + 1))
    {
      printf '请选择要安装 Skill 的工具（可多选，用逗号或空格分隔；直接回车 = 全部）：\n'
      printf '  1) Claude Code\n  2) Codex\n  3) Gemini CLI\n  4) Cursor\n  5) Copilot CLI\n  a) 全部\n'
      printf '选择：'
    } >&2
    IFS= read -r ans || ans=""
    picked=""
    bad=""
    for x in $(printf '%s' "$ans" | tr ',，' '  '); do
      case "$x" in
        a|A|all|全部) picked=$ALL_TOOLS; break ;;
        1|claude) t=claude ;;
        2|codex) t=codex ;;
        3|gemini) t=gemini ;;
        4|cursor) t=cursor ;;
        5|copilot) t=copilot ;;
        *) bad="$bad $x"; continue ;;
      esac
      case ",$picked," in *",$t,"*) ;; *) picked="${picked:+$picked,}$t" ;; esac
    done
    [ -n "$(printf '%s' "$ans" | tr -d ' ,，')" ] || picked=$ALL_TOOLS
    if [ -z "$bad" ] && [ -n "$picked" ]; then
      TOOLS=$picked
      return 0
    fi
    printf '[install] 无法识别：%s，请重新选择\n' "${bad:-（空）}" >&2
  done
  printf '[install] 多次未能识别选择，已退出；也可用 --tools 指定，如 --tools all\n' >&2
  exit 2
}

# 停用：只删除 SWF 自己的 Skill 条目（链接只删链接本身），不动同目录下的其他 Skill
if [ "$UNINSTALL" -eq 1 ]; then
  [ "$USER_MODE" -eq 1 ] || { printf '[install] --uninstall 目前只支持用户级，请加 --user\n' >&2; exit 2; }
  [ -n "${HOME:-}" ] || { printf '[install] 未设置 HOME，无法定位用户目录\n' >&2; exit 2; }
  REMOVED=0
  for udir in "$HOME/.claude/skills" "$HOME/.agents/skills" "$HOME/.cursor/skills" "$HOME/.copilot/skills"; do
    for s in "$udir"/swf-[1-6]-*; do
      [ -e "$s" ] || [ -L "$s" ] || continue
      if [ -L "$s" ] || grep -q 'SWF 工作流' "$s/SKILL.md" 2>/dev/null; then
        remove_path "$s"
        REMOVED=$((REMOVED + 1))
      fi
    done
  done
  printf '[install] 已删除 %s 个 SWF Skill 条目（各工具目录中的其他 Skill 未改动）\n' "$REMOVED"
  if grep -q 'session-start.sh' "$HOME/.claude/settings.json" 2>/dev/null; then
    printf '[install] 提示：~/.claude/settings.json 中仍有 SWF 会话启动钩子（session-start.sh），请手动删除对应的 SessionStart 条目\n'
  fi
  printf '[install] 已接入项目中的 swf/、AGENTS.md 等文件属于项目，未改动\n'
  exit 0
fi

if [ "$USER_MODE" -eq 1 ]; then
  [ -n "${HOME:-}" ] || { printf '[install] 未设置 HOME，无法定位用户目录\n' >&2; exit 2; }
  # 未指定 --tools：在终端中交互选择；非交互环境（脚本、CI）默认全部
  if [ -z "$TOOLS" ]; then
    if [ -t 0 ] || [ "${SWF_INSTALL_PROMPT:-0}" = "1" ]; then
      choose_tools
    else
      TOOLS=$ALL_TOOLS
      printf '[install] 非交互环境且未指定 --tools，默认安装到全部工具\n'
    fi
  fi
  [ "$TOOLS" != "all" ] || TOOLS=$ALL_TOOLS
  printf '[install] 安装到：%s（%s）\n' "$TOOLS" "$([ "$LINK" -eq 1 ] && echo 链接模式 || echo 复制模式)"
  SEL=",$TOOLS,"
  for tool in $(printf '%s' "$TOOLS" | tr ',' ' '); do
    case "$tool" in
      claude|codex|gemini|cursor|copilot) ;;
      *) printf '[install] 未知工具：%s（支持 claude,codex,gemini,cursor,copilot）\n' "$tool" >&2; exit 2 ;;
    esac
  done
  sel() { case "$SEL" in *",$1,"*) return 0 ;; esac; return 1; }
  U_CLAUDE=0; U_AGENTS=0
  if sel claude; then U_CLAUDE=1; install_user_dir "$HOME/.claude/skills" "Claude Code，Cursor、Copilot CLI 也读取"; fi
  if sel codex || sel gemini; then U_AGENTS=1; install_user_dir "$HOME/.agents/skills" "Codex、Gemini CLI，Copilot CLI 也读取"; fi
  if sel cursor && [ "$U_CLAUDE" -eq 0 ]; then install_user_dir "$HOME/.cursor/skills" "Cursor"; fi
  if sel copilot && [ "$U_CLAUDE" -eq 0 ] && [ "$U_AGENTS" -eq 0 ]; then install_user_dir "$HOME/.copilot/skills" "Copilot CLI"; fi
  if sel gemini; then
    printf '[install] 提示：Gemini CLI 的 Agent Skills 如尚未启用，需在其设置中开启\n'
  fi
  [ -n "$TARGET" ] || exit 0
  TOOLS=""
fi

[ -n "$TARGET" ] || { printf '[install] 请指定目标项目目录\n' >&2; exit 2; }
[ -d "$TARGET" ] || { printf '[install] 目录不存在：%s\n' "$TARGET" >&2; exit 2; }
TARGET=$(cd "$TARGET" && pwd)

# 0. 安全检查（与 onboard.sh 一致，任何文件写入之前完成；不满足时停止，不改动任何文件）
stop() { printf '[install] %s\n' "$1" >&2; exit 2; }
HOME_DIR=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd || echo "")
case "$TARGET" in
  /|/[A-Za-z]|[A-Za-z]:|[A-Za-z]:/) stop "目标是磁盘根目录（$TARGET），请指定具体的项目目录" ;;
esac
[ "$TARGET" != "$HOME_DIR" ] || stop "目标是用户主目录（$TARGET），请指定具体的项目目录"
if [ "$TARGET" = "$SRC" ] || { [ -f "$TARGET/install/install.sh" ] && [ -d "$TARGET/template/swf" ]; }; then
  stop "目标是 SWF 发布仓库本身（$TARGET），不在发布仓库里安装工作流"
fi
if ! (cd "$TARGET" && git rev-parse --is-inside-work-tree >/dev/null 2>&1) && [ -n "$(ls -A "$TARGET")" ]; then
  stop "目标不是 Git 仓库且目录非空（$TARGET），请先确认这是项目根目录并执行 git init，或在空目录中安装"
fi
# swf/ 会被整体替换：已有的 swf/ 不是 SWF 生成的（缺少 swf/VERSION，或者 swf/bin/status.sh 与 0.13.0 之前的 swf/status.sh 都没有）时停止；
# 加 --force 时先改名备份为 swf.swf-bak/，备份已存在则停止，绝不覆盖旧备份
SWF_BAK=""
if [ -e "$TARGET/swf" ] || [ -L "$TARGET/swf" ]; then
  if [ ! -f "$TARGET/swf/VERSION" ] || { [ ! -f "$TARGET/swf/bin/status.sh" ] && [ ! -f "$TARGET/swf/status.sh" ]; }; then
    [ "$FORCE" -eq 1 ] || stop "已有 swf/ 但不是 SWF 生成的（缺少 swf/VERSION 或 swf/bin/status.sh），未改动任何文件；请先改名或移走，确需替换加 --force（会先备份为 swf.swf-bak/）"
    [ ! -e "$TARGET/swf.swf-bak" ] && [ ! -L "$TARGET/swf.swf-bak" ] || stop "已有 swf.swf-bak，为免覆盖旧备份已停止，请先处理它"
    SWF_BAK=1
  fi
fi

# 1. 旧版目录提示（不自动删除，交给开发者确认）
if [ -d "$TARGET/.workflow" ]; then
  printf '[install] 提示：发现旧版 .workflow/ 目录，确认无本地改动后请手动删除；.workflow.local.md 可改名为 .swf.local.md\n'
fi

# 2. swf/ 是通用的只读文件，整体替换（非 SWF 的 swf/ 已在上面拦下或备份）
if [ -n "$SWF_BAK" ]; then
  mv "$TARGET/swf" "$TARGET/swf.swf-bak"
  printf '[install] 原 swf/ 不是 SWF 生成的，已备份为 swf.swf-bak/\n'
else
  remove_path "$TARGET/swf"
fi
cp -R "$SRC/template/swf" "$TARGET/swf"
# 给人看的流程说明与演示页留在 SWF 仓库，不放进每个项目（AI 不读；升级时随 swf/ 整体替换一并去掉）
rm -f "$TARGET/swf/README.md" "$TARGET/swf/flow.html"
printf '[install] 已安装 swf/（版本 %s）\n' "$(cat "$SRC/VERSION")"

# 3. 入口文件：根目录只放 AGENTS.md，各工具的转发放在自己的目录里
#    （Claude Code 读 .claude/CLAUDE.md，Gemini CLI 按 .gemini/settings.json 读 AGENTS.md；Codex、Cursor、Copilot 直接读 AGENTS.md）
#    - 不存在则复制；与模板一致时不动；
#    - AGENTS.md 是 SWF 只读资产（含 SWF 标题）时整体更新；
#    - .claude/CLAUDE.md、.gemini/settings.json 开发者可能改过，已经转发 AGENTS.md 的保留，否则跳过并提示；
#    - --force 覆盖前先备份为 <文件名>.swf-bak。
#    0.13.1 之前放在根目录的 CLAUDE.md / GEMINI.md：内容与旧模板完全一样的删掉（换成上面的新位置），改过的保留不动。
same_content() { [ "$(LC_ALL=C tr -d '\r' < "$1")" = "$(LC_ALL=C tr -d '\r' < "$2")" ]; }
OLD_FWD='本项目通用开发规范见 `AGENTS.md`，开始任何任务前须先完整阅读并严格遵守；项目级技术约定见 `docs/project.md`（阶段 C 生成，按需加载）。请勿在本文件内追加额外规范。

@AGENTS.md'
ROOT_CLAUDE_FWD=""
for f in CLAUDE.md GEMINI.md; do
  dst="$TARGET/$f"
  [ -f "$dst" ] || continue
  # 不为该工具生成新转发文件时，旧文件保留不动（删了就没有地方加载 AGENTS.md）
  if [ "$f" = CLAUDE.md ]; then fwd claude || continue; else fwd gemini || continue; fi
  if [ "$(LC_ALL=C tr -d '\r' < "$dst")" = "$OLD_FWD" ]; then
    rm -f "$dst"
    printf '[install] 已删除根目录的旧转发文件 %s（改由 %s 加载 AGENTS.md）\n' "$f" "$([ "$f" = CLAUDE.md ] && echo .claude/CLAUDE.md || echo .gemini/settings.json)"
  elif [ "$f" = CLAUDE.md ] && grep -q '@AGENTS.md' "$dst"; then
    ROOT_CLAUDE_FWD=1
    printf '[install] 保留根目录的 CLAUDE.md：含自定义内容，且已转发 AGENTS.md（不再生成 .claude/CLAUDE.md，免得加载两遍）\n'
  else
    printf '[install] 保留根目录的 %s：含自定义内容\n' "$f"
  fi
done
for f in AGENTS.md .claude/CLAUDE.md .gemini/settings.json; do
  [ "$f" != .claude/CLAUDE.md ] || [ -z "$ROOT_CLAUDE_FWD" ] || continue
  # 只处理在用工具的转发文件：没选的不生成，已有的也不动
  [ "$f" != .claude/CLAUDE.md ] || fwd claude || continue
  [ "$f" != .gemini/settings.json ] || fwd gemini || continue
  dst="$TARGET/$f"
  case "$f" in
    AGENTS.md) mark='Super Intelligence Workflow'; how='手动合并' ;;
    .claude/CLAUDE.md) mark='@../AGENTS.md'; how='在其中加一行 @../AGENTS.md' ;;
    *) mark='AGENTS.md'; how='在 context.fileName 中加入 "AGENTS.md"' ;;
  esac
  if [ ! -f "$dst" ]; then
    mkdir -p "$(dirname "$dst")"
    cp "$SRC/template/$f" "$dst"
    printf '[install] 已生成 %s\n' "$f"
  elif same_content "$dst" "$SRC/template/$f"; then
    printf '[install] %s 已是最新\n' "$f"
  elif [ "$FORCE" -eq 1 ]; then
    cp "$dst" "$dst.swf-bak"
    cp "$SRC/template/$f" "$dst"
    printf '[install] 已覆盖 %s（原文件备份为 %s.swf-bak）\n' "$f" "$f"
  elif [ "$f" = "AGENTS.md" ] && grep -q "$mark" "$dst"; then
    cp "$SRC/template/$f" "$dst"
    printf '[install] 已更新 %s\n' "$f"
  elif [ "$f" != "AGENTS.md" ] && grep -qF "$mark" "$dst"; then
    printf '[install] 保留 %s：含自定义内容，且已加载 AGENTS.md\n' "$f"
  else
    printf '[install] 跳过 %s：已存在且不是 SWF 生成的文件（需%s；确需覆盖加 --force，会先备份）\n' "$f" "$how"
  fi
done

# 4. 分发 Skill 到各工具读取的项目级目录。目录有重叠，只装必要的目录，避免同一工具读到两份：
#    .claude/skills（Claude Code；Cursor、Copilot 也读取）、.agents/skills（Codex、Gemini CLI；Copilot 也读取）、
#    .cursor/skills（仅未选 claude 时）、.github/skills（仅未选 claude、codex、gemini 时）
copy_project_skills() {
  mkdir -p "$TARGET/$1"
  remove_legacy "$TARGET/$1"
  for s in "$SRC"/skills/swf-*; do
    remove_path "$TARGET/$1/$(basename "$s")"
    cp -R "$s" "$TARGET/$1/"
  done
  printf '[install] 已分发 Skill 到 %s（%s）\n' "$1" "$2"
}
if [ -n "$TOOLS" ]; then
  [ "$TOOLS" != "all" ] || TOOLS=$ALL_TOOLS
  PSEL=",$TOOLS,"
  psel() { case "$PSEL" in *",$1,"*) return 0 ;; esac; return 1; }
  P_CLAUDE=0; P_AGENTS=0
  if psel claude; then P_CLAUDE=1; copy_project_skills .claude/skills "Claude Code，Cursor、Copilot 也读取"; fi
  if psel codex || psel gemini; then P_AGENTS=1; copy_project_skills .agents/skills "Codex、Gemini CLI，Copilot 也读取"; fi
  if psel cursor && [ "$P_CLAUDE" -eq 0 ]; then copy_project_skills .cursor/skills "Cursor"; fi
  if psel copilot && [ "$P_CLAUDE" -eq 0 ] && [ "$P_AGENTS" -eq 0 ]; then copy_project_skills .github/skills "Copilot"; fi
fi

# 5. 运行项目初始化（生成 docs/、scripts/project-checks.sh、.swf.local.md 并启用钩子）
# shellcheck disable=SC2086
(cd "$TARGET" && sh swf/bin/init.sh)
printf '[install] 完成。下一步：在项目中让 AI 运行 sh swf/bin/status.sh（或调用 swf-1-session）。\n'
