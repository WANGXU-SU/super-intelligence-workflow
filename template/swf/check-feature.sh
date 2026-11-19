#!/bin/sh
# 动工前一致性检查（只读，swf/guide/feature.md §4.6）：功能文件起草完成后、开发者确认（P6）前运行。
# 用法：sh swf/check-feature.sh Fxxx
# 输出每行以 "check: " 开头：error（必须先修）/ warn（建议修）/ ok；存在 error 时退出码为 1。
# 只做能机械判断的部分；验收标准是否可验证、范围是否与需求一致等语义检查由 AI 按 §4.6 完成。

set -eu

FID=${1:-}
case "$FID" in
  F[0-9]*) ;;
  *) printf 'check: error 用法：sh swf/check-feature.sh Fxxx\n'; exit 2 ;;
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
section() { printf '%s\n' "$CONTENT" | awk -v h="## $1" '$0 == h { f = 1; next } /^## / { f = 0 } f'; }

# 1. 必备章节
for h in 要做什么 验收标准 方案 任务 进度 变更记录; do
  printf '%s\n' "$CONTENT" | grep -qx "## $h" || err "缺少章节「## $h」"
done

# 2. 验收标准：至少一条，编号不重复
ACS=$(section 验收标准 | sed -n 's/^- \[[ x]\] \(AC[0-9][0-9]*\).*/\1/p')
if [ -z "$ACS" ]; then
  err "「验收标准」中没有 “- [ ] AC1 …” 格式的条目"
else
  DUP=$(printf '%s\n' "$ACS" | sort | uniq -d | tr '\n' ' ')
  [ -z "$DUP" ] || err "验收标准编号重复：$DUP"
fi

# 3. 任务：至少一条，每条写明验证方式
TASKS=$(section 任务 | grep -E '^- \[[ x]\] T[0-9]+' || true)
if [ -z "$TASKS" ]; then
  err "「任务」中没有 “- [ ] T1 …” 格式的条目"
else
  NOVERIFY=$(printf '%s\n' "$TASKS" | grep -v '验证' | sed -n 's/^- \[[ x]\] \(T[0-9][0-9]*\).*/\1/p' | tr '\n' ' ')
  [ -z "$NOVERIFY" ] || err "以下任务没有写明验证方式：$NOVERIFY"
fi

# 4. 每条验收标准都要被至少一个任务覆盖（任务中写出 ACx，如“覆盖 AC1”）
TASK_TEXT=$(section 任务)
for ac in $ACS; do
  printf '%s\n' "$TASK_TEXT" | LC_ALL=C grep -Eq "(^|[^A-Za-z0-9])${ac}([^0-9]|\$)" || err "$ac 没有对应的任务（在任务中写明“覆盖 $ac”）"
done

# 5. 模板占位符未替换（只写了编号、或以 … 占位的条目，以及 Fxxx）
if printf '%s\n' "$CONTENT" | grep -qE '^- \[ \] (AC|T)[0-9]+ *(…|$)|^# Fxxx'; then
  warn "仍有模板占位内容（只写了编号或以 … 占位的条目）"
fi

# 6. backlog 中的状态应为“设计中”或“待确认”
if [ -f docs/backlog.md ]; then
  ROW=$(LC_ALL=C tr -d '\r' < docs/backlog.md | grep -E "^\|[ \t]*$FID[ \t]*\|" | head -n 1 || true)
  if [ -z "$ROW" ]; then
    err "docs/backlog.md 中没有 $FID"
  else
    case "$ROW" in
      *设计中*|*待确认*) ;;
      *) warn "docs/backlog.md 中 $FID 的状态不是“设计中”或“待确认”：$ROW" ;;
    esac
  fi
fi

[ "$ERR" -eq 1 ] || printf 'check: ok %s 通过机械检查（共 %s 条验收标准）\n' "$FID" "$(printf '%s\n' "$ACS" | grep -c .)"
exit "$ERR"
