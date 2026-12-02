#!/bin/sh
# SWF 自动接入脚本：项目缺少 AGENTS.md 或 swf/ 时，自动定位 SWF 发布包并调用 install/install.sh 完成复制与初始化。
# 用法：sh <swf-1-session 目录>/scripts/onboard.sh [目标目录] [--upgrade]
# 输出以 "onboard: " 开头的状态行，供 AI 判断下一步：
#   present                      已接入，无需处理
#   installed <版本>             已自动接入（新增文件未提交）
#   version-mismatch <项目> <发布包>  已接入且发布包更新（加 --upgrade 重跑可升级）
#     随后输出 upgrade-kind <patch/minor/major>、branch <当前分支>，若干 change <变更摘要> 行，
#     以及若干 backfill <需补做的步骤> 行（新版本新增、项目在已走过的阶段需要补做的事）
#   source-older <项目> <发布包>  已接入但发布包比项目旧（Skill 附带的发布包过期，需重装 Skill；不会降级）
#   warn <说明>                  已处理，但有需要告知开发者的事项
#   blocked <原因>               不安全或无法自动处理，已停止且未改动任何文件（退出码 10）
#   failed <说明>                安装脚本执行失败（退出码 1）
# 兼容：只依赖 POSIX sh 与 git；Windows 下用 Git for Windows 自带的 sh 运行。

set -eu

SKILL_DIR=$(cd "$(dirname "$0")/.." && pwd -P)   # -P：链接安装时解析到 SWF 仓库内的真实路径
TARGET=""
UPGRADE=0
for arg in "$@"; do
  case "$arg" in
    --upgrade) UPGRADE=1 ;;
    *) TARGET=$arg ;;
  esac
done

say() { printf 'onboard: %s\n' "$*"; }
block() { say "blocked $*"; exit 10; }

# 1. 定位项目根目录：Git 仓库取仓库根，否则取目标目录本身
[ -n "$TARGET" ] || TARGET=$(pwd)
[ -d "$TARGET" ] || block "目录不存在：$TARGET"
TARGET=$(cd "$TARGET" && pwd)
IN_GIT=0
if TOP=$(cd "$TARGET" && git rev-parse --show-toplevel 2>/dev/null); then
  TARGET=$(cd "$TOP" && pwd)
  IN_GIT=1
fi

# 2. 安全检查：不在用户主目录、盘符根目录或 SWF 发布仓库本身安装
HOME_DIR=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd || echo "")
case "$TARGET" in
  /|/[A-Za-z]|[A-Za-z]:|[A-Za-z]:/) block "目标是磁盘根目录（$TARGET），请在具体项目目录中使用" ;;
esac
[ "$TARGET" != "$HOME_DIR" ] || block "目标是用户主目录（$TARGET），请在具体项目目录中使用"
if [ -f "$TARGET/install/install.sh" ] && [ -d "$TARGET/template/swf" ]; then
  block "目标是 SWF 发布仓库本身（$TARGET），不在发布仓库里安装工作流"
fi

is_swf_file() { grep -q 'Super Intelligence Workflow' "$1" 2>/dev/null; }
project_version() { tr -d '\r\n' < "$TARGET/swf/VERSION" 2>/dev/null || echo unknown; }

# 3. 定位 SWF 发布包：环境变量 SWF_HOME > Skill 附带的 swf-dist/ > 插件或发布仓库根目录 > ~/.swf
#    ~/.swf 给只复制了 skills/ 的安装方式用（npx skills add、amp skill add 等），首次接入时按提示克隆一份
SRC=""
for c in "${SWF_HOME:-}" "$SKILL_DIR/swf-dist" "$SKILL_DIR/../.." "${HOME:-/nonexistent}/.swf"; do
  [ -n "$c" ] || continue
  if [ -f "$c/install/install.sh" ] && [ -f "$c/template/swf/VERSION" ]; then
    SRC=$(cd "$c" && pwd)
    break
  fi
done
SRC_VERSION=""
[ -z "$SRC" ] || SRC_VERSION=$(tr -d '\r\n' < "$SRC/template/swf/VERSION")

# 比较版本号（按数字逐段比较）：输出 -1 / 0 / 1；无法解析的版本（如 unknown）视为最旧
ver_cmp() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    va = (a ~ /^[0-9]+(\.[0-9]+)*$/); vb = (b ~ /^[0-9]+(\.[0-9]+)*$/)
    if (!va || !vb) { print (va == vb ? 0 : (va ? 1 : -1)); exit }
    na = split(a, x, "."); nb = split(b, y, "."); n = (na > nb ? na : nb)
    for (i = 1; i <= n; i++) {
      p = (i <= na ? x[i] + 0 : 0); q = (i <= nb ? y[i] + 0 : 0)
      if (p < q) { print -1; exit }
      if (p > q) { print 1; exit }
    }
    print 0
  }'
}

# 升级类型：主版本或次版本不同为 minor / major，否则为 patch（unknown 视为 major）
upgrade_kind() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    if (a !~ /^[0-9]+(\.[0-9]+)*$/) { print "major"; exit }
    split(a, x, "."); split(b, y, ".")
    if (x[1] + 0 != y[1] + 0) print "major"
    else if (x[2] + 0 != y[2] + 0) print "minor"
    else print "patch"
  }'
}

# 摘出 CHANGELOG 中 (项目版本, 发布包版本] 之间的条目：
#   mode=change   各条变更的首句，每个版本最多 5 条，多出的合成一行“另有 N 条”（不含“- 补做：”条目）；
#                 按版本限量而不是总量限量，跨多个版本升级时每个版本都能列出来
#   mode=backfill “- 补做：”条目的全文：新版本新增、已接入项目在已走过的阶段需要补做的步骤（全部列出）
changes_between() { log_between change "$1" "$2"; }
backfill_between() { log_between backfill "$1" "$2"; }
log_between() {
  [ -f "$SRC/CHANGELOG.md" ] || return 0
  LC_ALL=C tr -d '\r' < "$SRC/CHANGELOG.md" | awk -v mode="$1" -v lo="$2" -v hi="$3" '
    function cmp(a, b,   x, y, n, i, p, q) {
      if (a !~ /^[0-9]+(\.[0-9]+)*$/) return -1
      na = split(a, x, "."); nb = split(b, y, "."); n = (na > nb ? na : nb)
      for (i = 1; i <= n; i++) { p = x[i] + 0; q = y[i] + 0; if (p < q) return -1; if (p > q) return 1 }
      return 0
    }
    function flush() {
      if (mode == "change" && more > 0) print "[" v "] 另有 " more " 条，见 CHANGELOG"
      count = 0; more = 0
    }
    /^## / {
      flush()
      v = $2; sub(/（.*/, "", v); sub(/\(.*/, "", v)
      take = (v ~ /^[0-9]+(\.[0-9]+)*$/ && cmp(v, lo) > 0 && cmp(v, hi) <= 0)
      next
    }
    take && /^- 补做：/ {
      if (mode == "backfill") print "[" v "] " substr($0, length("- 补做：") + 1)
      next
    }
    mode == "change" && take && /^- / {
      if (count >= 5) { more++; next }
      line = substr($0, 3)
      cut = index(line, "。"); if (cut > 0) line = substr(line, 1, cut - 1)
      cut = index(line, "："); if (cut > 0 && cut < 90) line = substr(line, 1, cut - 1)
      print "[" v "] " line; count++
    }
    END { flush() }'
}

# 4. 已接入：只比较版本，不自动升级；发布包比项目旧时绝不“升级”，避免降级
if [ -f "$TARGET/AGENTS.md" ] && is_swf_file "$TARGET/AGENTS.md" && [ -d "$TARGET/swf" ]; then
  PV=$(project_version)
  CMP=0
  [ -z "$SRC_VERSION" ] || CMP=$(ver_cmp "$PV" "$SRC_VERSION")
  if [ "$CMP" = "1" ]; then
    [ "$UPGRADE" -eq 0 ] || block "项目版本 $PV 比发布包 $SRC_VERSION 新，拒绝降级；请先更新 Skill（在 SWF 仓库运行 install --user）"
    say "source-older $PV $SRC_VERSION"
    exit 0
  elif [ "$CMP" = "-1" ]; then
    if [ "$UPGRADE" -eq 0 ]; then
      say "version-mismatch $PV $SRC_VERSION"
      say "upgrade-kind $(upgrade_kind "$PV" "$SRC_VERSION")"
      say "branch $(cd "$TARGET" && git symbolic-ref --short HEAD 2>/dev/null || echo unknown)"
      changes_between "$PV" "$SRC_VERSION" | while IFS= read -r line; do say "change $line"; done
      backfill_between "$PV" "$SRC_VERSION" | while IFS= read -r line; do say "backfill $line"; done
      exit 0
    fi
  else
    say "present"
    exit 0
  fi
fi

# 5. 未接入（或确认升级）：逐项检查能否安全自动安装
[ -n "$SRC" ] || block "找不到 SWF 发布包（Skill 是单独复制安装的）。经开发者同意后运行 git clone --depth 1 https://github.com/WANGXU-SU/super-intelligence-workflow.git ~/.swf 再重试；也可设置环境变量 SWF_HOME 指向已有的 SWF 仓库"
if [ -f "$TARGET/AGENTS.md" ] && ! is_swf_file "$TARGET/AGENTS.md"; then
  block "项目已有非 SWF 的 AGENTS.md，需开发者决定手动合并或在 SWF 仓库运行 install/install.sh --force 覆盖"
fi
if [ "$IN_GIT" -eq 0 ] && [ -n "$(ls -A "$TARGET")" ]; then
  block "目标不是 Git 仓库且目录非空（$TARGET），请先确认这是项目根目录并执行 git init，或在空目录中使用"
fi

# 0.13.1 之前根目录的 CLAUDE.md / GEMINI.md：安装脚本会删掉没改过的那份，记下来告诉 AI 一并提交删除
HAD_ROOT=""
for f in CLAUDE.md GEMINI.md; do [ ! -f "$TARGET/$f" ] || HAD_ROOT="$HAD_ROOT $f"; done
# 只为当前在用的 AI 工具生成转发文件：先看工具给子进程设的环境变量（Claude Code：CLAUDECODE=1，Gemini CLI：GEMINI_CLI=1，Codex：CODEX_THREAD_ID/CODEX_CI/CODEX_SANDBOX），
# 再看 Skill 装在哪个目录；Codex、Cursor、Copilot 直接读 AGENTS.md，不需要转发文件；判断不出时两个都生成并提示。
# 几个工具共用的目录不作判断：~/.claude/skills 有 Cursor、Copilot 读，~/.agents/skills 有 Codex、Gemini CLI、Copilot 读
# （Claude Code 总会设 CLAUDECODE，但 Gemini CLI 没设 GEMINI_CLI 时，判成 none 会漏掉它要的 .gemini/settings.json）
FORWARD=""
if [ "${CLAUDECODE:-}" = 1 ]; then FORWARD=claude
elif [ "${GEMINI_CLI:-}" = 1 ]; then FORWARD=gemini
elif [ -n "${CODEX_THREAD_ID:-}${CODEX_CI:-}${CODEX_SANDBOX:-}" ]; then FORWARD=none
else
  case "$(cd "$(dirname "$0")/.." && pwd)" in
    */.claude/*|*/.agents/skills/*) ;;
    */.gemini/*) FORWARD=gemini ;;
    */.codex/*|*/.cursor/*|*/.copilot/*|*/.github/skills/*) FORWARD=none ;;
  esac
fi
# 升级时不重新生成开发者删掉的转发文件：只更新项目里已有的（含 0.13.1 之前放在根目录的），再加上当前在用工具的
GUESSED=1
[ -n "$FORWARD" ] || GUESSED=0
if [ "$UPGRADE" -eq 1 ]; then
  KEEP=""
  if [ -f "$TARGET/.claude/CLAUDE.md" ] || [ -f "$TARGET/CLAUDE.md" ] || [ "$FORWARD" = claude ]; then KEEP=claude; fi
  if [ -f "$TARGET/.gemini/settings.json" ] || [ -f "$TARGET/GEMINI.md" ] || [ "$FORWARD" = gemini ]; then KEEP="${KEEP:+$KEEP,}gemini"; fi
  FORWARD=${KEEP:-none}
  GUESSED=1
fi
fwd_has() { case ",${FORWARD:-claude,gemini}," in *",$1,"*) return 0 ;; esac; return 1; }
if ! sh "$SRC/install/install.sh" "$TARGET" ${FORWARD:+--forward "$FORWARD"} >&2; then
  say "failed install/install.sh 执行失败，可能已有部分文件写入，详见上方输出"
  exit 1
fi
if fwd_has claude && ! grep -qF '@../AGENTS.md' "$TARGET/.claude/CLAUDE.md" 2>/dev/null && ! grep -qF '@AGENTS.md' "$TARGET/CLAUDE.md" 2>/dev/null; then
  say "warn .claude/CLAUDE.md 已存在且未转发 AGENTS.md，已保留原文件；请在其中加一行 @../AGENTS.md，否则 Claude Code 新会话不会加载工作流规则"
fi
if fwd_has gemini && ! grep -qF 'AGENTS.md' "$TARGET/.gemini/settings.json" 2>/dev/null; then
  say "warn .gemini/settings.json 已存在且没有加载 AGENTS.md，已保留原文件；请在 context.fileName 中加入 \"AGENTS.md\"，否则 Gemini CLI 新会话不会加载工作流规则"
fi
[ "$GUESSED" -eq 1 ] || say "warn 没能判断当前用的 AI 工具，.claude/CLAUDE.md 和 .gemini/settings.json 都已生成；用不到的那个可以删掉"
for f in $HAD_ROOT; do
  [ -f "$TARGET/$f" ] || say "removed $f"
done
say "installed $(project_version)"
if [ "$UPGRADE" -eq 1 ]; then
  say "next 已按开发者确认完成 SWF 升级：先读 references/onboard.md，只提交 SWF 文件并在 git add 后执行 git add --chmod=+x swf/hooks/pre-commit swf/hooks/commit-msg swf/bin/*.sh（feat/Fxxx 分支提交说明须含功能编号），不夹带其他改动"
else
  say "next 停止本轮，先读 references/onboard.md 并用编号选项请开发者选择：1. 提交（推荐）/ 2. 我先看看（开发者选定前禁止提交也禁止继续 P1 或后续步骤；选 1 后只提交接入文件，git add 后须执行 git add --chmod=+x swf/hooks/pre-commit swf/hooks/commit-msg swf/bin/*.sh scripts/project-checks.sh，提交说明用中文 chore: 初始化工作流与项目目录，提交后重跑 status.sh）"
fi
