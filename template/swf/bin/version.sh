#!/bin/sh
# 快速查看 SWF 版本（只读）：项目版本、各工具用户级 Skill 附带的发布包版本、是否需要升级，以及可升级版本的更新要点。
# 用法：sh swf/bin/version.sh        Windows PowerShell：powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/version.sh

set -u

TOP=$(git rev-parse --show-toplevel 2>/dev/null) || TOP=$(pwd)
cd "$TOP" || exit 1

PV=$(tr -d '\r\n' < swf/VERSION 2>/dev/null || echo "")
[ -n "$PV" ] || PV=unknown

# 按数字逐段比较版本号：输出 -1 / 0 / 1；无法解析的版本视为最旧
ver_cmp() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    va = (a ~ /^[0-9]+(\.[0-9]+)*$/); vb = (b ~ /^[0-9]+(\.[0-9]+)*$/)
    if (!va || !vb) { print (va == vb ? 0 : (va ? 1 : -1)); exit }
    na = split(a, x, "."); nb = split(b, y, "."); n = (na > nb ? na : nb)
    for (i = 1; i <= n; i++) { p = x[i] + 0; q = y[i] + 0; if (p < q) { print -1; exit } if (p > q) { print 1; exit } }
    print 0
  }'
}

# 链接安装读仓库的 VERSION，复制安装读附带发布包的 VERSION（与 doctor.sh 一致）
skill_version() {
  d=$1
  if [ -f "$d/swf-dist/VERSION" ]; then tr -d '\r\n' < "$d/swf-dist/VERSION"; return; fi
  real=$(cd "$d" 2>/dev/null && pwd -P) || return
  [ -f "$real/../../VERSION" ] && tr -d '\r\n' < "$real/../../VERSION"
}
skill_changelog() {
  d=$1
  if [ -f "$d/swf-dist/CHANGELOG.md" ]; then printf '%s\n' "$d/swf-dist/CHANGELOG.md"; return; fi
  real=$(cd "$d" 2>/dev/null && pwd -P) || return
  [ -f "$real/../../CHANGELOG.md" ] && printf '%s\n' "$real/../../CHANGELOG.md"
}

printf 'SWF 版本\n'
printf '  项目（swf/VERSION）：%s\n' "$PV"

NEWEST=""
NEWEST_LOG=""
OLDEST=""
FOUND=0
if [ -n "${HOME:-}" ]; then
  for pair in "$HOME/.claude/skills|Claude Code、Cursor、Copilot CLI" \
              "$HOME/.agents/skills|Codex、Gemini CLI、Antigravity" \
              "$HOME/.cursor/skills|Cursor" \
              "$HOME/.copilot/skills|Copilot CLI"; do
    udir=${pair%%|*}
    tools=${pair#*|}
    [ -d "$udir/swf-1-session" ] || continue
    FOUND=1
    SV=$(skill_version "$udir/swf-1-session")
    [ -n "$SV" ] || SV=unknown
    MODE=复制
    [ -L "$udir/swf-1-session" ] && MODE=链接
    printf '  Skill（%s，%s，%s）：%s\n' "$udir" "$tools" "$MODE" "$SV"
    if [ -z "$NEWEST" ] || [ "$(ver_cmp "$SV" "$NEWEST")" = 1 ]; then
      NEWEST=$SV
      NEWEST_LOG=$(skill_changelog "$udir/swf-1-session")
    fi
    if [ -z "$OLDEST" ] || [ "$(ver_cmp "$SV" "$OLDEST")" = -1 ]; then
      OLDEST=$SV
    fi
  done
fi
[ "$FOUND" -eq 1 ] || printf '  Skill：未在用户级目录找到（项目级或插件安装可忽略）\n'

printf '结论：'
if [ "$PV" = unknown ]; then
  printf '项目还没接入 SWF → 调用 swf-1-session 自动接入\n'
elif [ "$FOUND" -eq 0 ]; then
  printf '无法比较（没有找到用户级 Skill）\n'
else
  CMP=$(ver_cmp "$PV" "$NEWEST")
  if [ "$CMP" = -1 ]; then
    printf '项目 %s 落后于 Skill 发布包 %s → 调用 swf-1-session 按提示升级\n' "$PV" "$NEWEST"
  elif [ "$CMP" = 1 ]; then
    printf '项目 %s 比 Skill 发布包 %s 新 → 在 SWF 仓库运行 install --user 更新 Skill\n' "$PV" "$NEWEST"
  elif [ "$(ver_cmp "$OLDEST" "$NEWEST")" = -1 ]; then
    printf '项目已是 %s，但部分工具的 Skill 仍是 %s → 在 SWF 仓库运行 install --user 更新 Skill\n' "$PV" "$OLDEST"
  else
    printf '已是最新（%s）\n' "$PV"
  fi
fi

# 项目落后时，列出可升级版本的更新要点（每版只列加粗的标题）
if [ "$PV" != unknown ] && [ -n "$NEWEST" ] && [ "$(ver_cmp "$PV" "$NEWEST")" = -1 ] && [ -n "$NEWEST_LOG" ]; then
  printf '升级后的变化（%s → %s）：\n' "$PV" "$NEWEST"
  LC_ALL=C tr -d '\r' < "$NEWEST_LOG" | awk -v pv="$PV" '
    function newer(a, b,   x, y, na, nb, n, i, p, q) {
      na = split(a, x, "."); nb = split(b, y, "."); n = (na > nb ? na : nb)
      for (i = 1; i <= n; i++) { p = x[i] + 0; q = y[i] + 0; if (p != q) return p > q }
      return 0
    }
    /^## [0-9]/ { v = $2; sub(/（.*/, "", v); sub(/\(.*/, "", v); show = newer(v, pv); if (show) printf "  %s\n", v; next }
    show && /^- \*\*/ { t = $0; sub(/^- \*\*/, "", t); sub(/\*\*.*/, "", t); printf "    - %s\n", t }
  '
fi
exit 0
