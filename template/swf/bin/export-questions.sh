#!/bin/sh
# 导出待需求方答复的清单（只读 docs/open-questions.md）：把“答复状态”为“待答复”的事项整理成可直接发给需求方的文档。
# 用法：sh swf/bin/export-questions.sh [输出文件]     默认 docs/exports/open-questions-YYYY-MM-DD.md；输出文件为 - 时打印到屏幕
# 需求方回复后，把回复贴给 AI，按 swf/prompts/P15.md 逐条登记回 docs/open-questions.md。

set -eu

# 指定的输出文件按运行时所在目录解析；其余路径以项目根目录（swf/bin/ 的上两级）为准
OUT=${1:-}
case "$OUT" in
  ""|-|/*|[A-Za-z]:*) ;;
  *) OUT="$(pwd)/$OUT" ;;
esac
cd "$(dirname "$0")/../.." || exit 1

SRC=docs/open-questions.md
[ -f "$SRC" ] || { printf '[export] 未找到 %s\n' "$SRC" >&2; exit 1; }
TODAY=$(date +%Y-%m-%d)
[ -n "$OUT" ] || OUT=docs/exports/open-questions-$TODAY.md
PROJECT=$(basename "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")
# 字段分隔符用 \037（单元分隔符）：Tab 属于 IFS 空白字符，连续的 Tab 会被 read 合并，某列为空时后面的列会错位
SEP=$(printf '\037')

# 解析首个同时含“编号 / 事项 / 答复状态”列的表格，输出：优先标记 SEP 编号 SEP 事项 SEP 必要性 SEP 临时方案
ROWS=$(LC_ALL=C tr -d '\r' < "$SRC" | awk -F'|' -v sep="$SEP" '
  function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
  {
    if (in_table) {
      if ($0 !~ /^\|/) exit
      if ($0 ~ /^\|[ \t:-]+\|/) next
      if (trim($scol) != "待答复") next
      pri = (pcol > 0 && trim($pcol) == "是") ? "1" : "0"
      printf "%s%s%s%s%s%s%s%s%s\n", pri, sep, trim($idcol), sep, trim($icol), sep, (ncol ? trim($ncol) : ""), sep, (tcol ? trim($tcol) : "")
      next
    }
    if ($0 ~ /^\|/) {
      idcol = icol = scol = pcol = ncol = tcol = 0
      for (i = 2; i < NF; i++) {
        h = trim($i)
        if (h == "编号") idcol = i
        if (h == "事项") icol = i
        if (h == "答复状态") scol = i
        if (h == "优先") pcol = i
        if (index(h, "必要性") > 0) ncol = i
        if (index(h, "临时方案") > 0) tcol = i
      }
      if (idcol && icol && scol) in_table = 1
    }
  }' | LC_ALL=C sort -t "$SEP" -k1,1r -s)

if [ -z "$ROWS" ]; then
  printf '[export] 没有“待答复”的事项，无需导出\n'
  exit 0
fi
TOTAL=$(printf '%s\n' "$ROWS" | grep -c .)
PRI=$(printf '%s\n' "$ROWS" | grep -c '^1' || true)

render() {
  printf '# %s 待确认事项（请贵方答复）\n\n' "$PROJECT"
  printf '日期：%s　共 %s 项，其中优先 %s 项（排在前面）\n\n' "$TODAY" "$TOTAL" "$PRI"
  printf '以下事项需要贵方确认。每项附我方当前的临时处理方式：同意请直接回复“同意”，否则请在“贵方答复”处写明。\n'
  n=0
  printf '%s\n' "$ROWS" | while IFS="$SEP" read -r pri id item need temp; do
    n=$((n + 1))
    tag=""
    [ "$pri" = "1" ] && tag="（优先）"
    printf '\n## %s. %s%s\n\n' "$n" "$item" "$tag"
    printf -- '- 编号：%s\n' "$id"
    [ -z "$need" ] || printf -- '- 为什么需要确认：%s\n' "$need"
    [ -z "$temp" ] || printf -- '- 我方临时方案：%s\n' "$temp"
    printf -- '- 贵方答复：\n'
  done
}

if [ "$OUT" = "-" ]; then
  render
else
  mkdir -p "$(dirname "$OUT")"
  render > "$OUT"
  printf '[export] 已导出 %s 项（优先 %s 项）到 %s\n' "$TOTAL" "$PRI" "$OUT"
fi
