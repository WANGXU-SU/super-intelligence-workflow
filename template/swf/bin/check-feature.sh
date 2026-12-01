#!/bin/sh
# 开发前文档检查（只读，swf/guide/feature.md §4.6）：功能文件起草完成后、开发者确认（P6）前运行。
# 用法：sh swf/bin/check-feature.sh Fxxx
# 输出每行以 "check: " 开头：error（必须先修）/ warn（建议修）/ ok；存在 error 时退出码为 1。
# 只做能机械判断的部分；验收标准是否可验证、范围是否与需求一致等语义检查由 AI 按 §4.6 完成。

set -eu
# 以项目根目录（swf/bin/ 的上两级）为准，在子目录中运行也能找到功能文件
cd "$(dirname "$0")/../.." || exit 1

FID=${1:-}
case "$FID" in
  F[0-9]*) ;;
  *) printf 'check: error 用法：sh swf/bin/check-feature.sh Fxxx\n'; exit 2 ;;
esac

ERR=0
err() { printf 'check: error %s\n' "$1"; ERR=1; }
warn() { printf 'check: warn %s\n' "$1"; }

FILES=$(ls docs/features/"$FID"-*.md 2>/dev/null || true)
COUNT=$(printf '%s' "$FILES" | grep -c . || true)
if [ "$COUNT" -eq 0 ]; then
  err "未找到 docs/features/$FID-*.md"
  exit 1
fi
if [ "$COUNT" -gt 1 ]; then
  err "存在多个 $FID 功能文件：$(printf '%s' "$FILES" | tr '\n' ' ')"
  exit 1
fi
F=$FILES
CONTENT=$(LC_ALL=C tr -d '\r' < "$F")

# 取某个二级标题下的内容
section() { printf '%s\n' "$CONTENT" | awk -v h="## $1" '/^```/ { fc = !fc } !fc && $0 == h { f = 1; next } !fc && /^## / { f = 0 } f'; }

# 1. 必备章节
for h in 要做什么 验收标准 方案 任务 进度 变更记录; do
  printf '%s\n' "$CONTENT" | grep -qx "## $h" || err "缺少章节「## $h」"
done

# 2. 验收标准：至少一条，编号不重复
ACS=$(section 验收标准 | sed -n 's/^- \[[ xX]\] \(AC[0-9][0-9]*\).*/\1/p')
if [ -z "$ACS" ]; then
  err "「验收标准」中没有 “- [ ] AC1 …” 格式的条目"
else
  DUP=$(printf '%s\n' "$ACS" | sort | uniq -d | tr '\n' ' ')
  [ -z "$DUP" ] || err "验收标准编号重复：$DUP"
  # AC 写可观察的行为：版本号、源码文件路径属于“方案”（§4.6），写进 AC 后升级依赖就成了改 AC
  AC_LINES=$(section 验收标准 | grep -E '^- \[[ xX]\] AC[0-9]+' || true)
  ac_ids() { sed -n 's/^- \[[ xX]\] \(AC[0-9][0-9]*\).*/\1/p' | tr '\n' ' '; }
  VER=$(printf '%s\n' "$AC_LINES" | LC_ALL=C grep -E '[0-9]+\.[0-9]+\.[0-9]+' | ac_ids || true)
  [ -z "$VER" ] || warn "以下验收标准写了版本号（版本写在“方案”里，AC 写可观察的行为）：$VER"
  PATHS=$(printf '%s\n' "$AC_LINES" | LC_ALL=C grep -E '[A-Za-z0-9_-]+\.(java|kt|ts|tsx|js|vue|py|go|cs|xml|ya?ml|properties|sql)([^A-Za-z0-9]|$)' | ac_ids || true)
  [ -z "$PATHS" ] || warn "以下验收标准写了源码或配置文件名（实现细节写在“方案”里）：$PATHS"
  SELFTEST=$(printf '%s\n' "$AC_LINES" | grep -E '编写.*测试|测试(用例)?全部通过' | ac_ids || true)
  [ -z "$SELFTEST" ] || warn "以下验收标准以“编写测试 / 测试通过”为内容（测试是验证方式，不单独算一条 AC）：$SELFTEST"
fi

# 3. 任务：至少一条，每条写明验证方式
TASKS=$(section 任务 | grep -E '^- \[[ xX]\] T[0-9]+' || true)
if [ -z "$TASKS" ]; then
  err "「任务」中没有 “- [ ] T1 …” 格式的条目"
else
  NOVERIFY=$(printf '%s\n' "$TASKS" | grep -v '验证' | sed -n 's/^- \[[ xX]\] \(T[0-9][0-9]*\).*/\1/p' | tr '\n' ' ')
  [ -z "$NOVERIFY" ] || err "以下任务没有写明验证方式：$NOVERIFY"
fi

# 4. 每条验收标准都要被至少一个任务覆盖（任务中写出 ACx，如“覆盖 AC1”）
TASK_TEXT=$(section 任务)
for ac in $ACS; do
  printf '%s\n' "$TASK_TEXT" | LC_ALL=C grep -Eq "(^|[^A-Za-z0-9])${ac}([^A-Za-z0-9]|\$)" || err "$ac 没有对应的任务（在任务中写明“覆盖 $ac”）"
done

# 5. 模板占位符未替换（只写了编号、或以 … 占位的条目，以及 Fxxx）
if printf '%s\n' "$CONTENT" | grep -qE '^- \[ \] (AC|T)[0-9]+ *(…|$)|^# Fxxx'; then
  warn "仍有模板占位内容（只写了编号或以 … 占位的条目）"
fi

# 6. backlog 中的状态应为“设计中”或“待确认”
if [ -f docs/backlog.md ]; then
  # 按表头找到“编号”“状态”两列（与 status.sh 一致），只看状态列，不被备注里的字样误导
  ST=$(LC_ALL=C tr -d '\r' < docs/backlog.md | awk -F'|' -v t="$FID" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    {
      if (in_table) {
        if ($0 !~ /^\|/) exit
        if ($0 ~ /^\|[ \t:-]+\|/) next
        if (trim($idcol) == t) { v = trim($scol); print (v == "" ? "（空）" : v); exit }
        next
      }
      if ($0 ~ /^\|/) {
        idcol = 0; scol = 0
        for (i = 2; i < NF; i++) { h = trim($i); if (h == "编号") idcol = i; if (h == "状态") scol = i }
        if (idcol > 0 && scol > 0) in_table = 1
      }
    }')
  if [ -z "$ST" ]; then
    err "docs/backlog.md 中没有 $FID"
  else
    case "$ST" in
      设计中|待确认) ;;
      *) warn "docs/backlog.md 中 $FID 的状态不是“设计中”或“待确认”：$ST" ;;
    esac
  fi
fi

[ "$ERR" -eq 1 ] || printf 'check: ok %s 通过机械检查（共 %s 条验收标准）\n' "$FID" "$(printf '%s\n' "$ACS" | grep -c .)"
exit "$ERR"
