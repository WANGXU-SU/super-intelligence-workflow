#!/bin/sh
# 只取配套手册（swf/guide/）中的一节（只读）：不必为了一节读完整个文件。
# 用法：sh swf/bin/guide.sh 4.8        也可以写 §4.8；章节号与所在文件的对照见 swf/guide/README.md
#       sh swf/bin/guide.sh 4          整章（到下一个同级或更高级标题为止）
# Windows PowerShell：powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/guide.sh 9.5

set -eu
cd "$(dirname "$0")/../.." || exit 1

N=${1:-}
N=${N#§}
case "$N" in
  ""|*[!0-9.]*|.*|*.) printf '用法：sh swf/bin/guide.sh <章节号>，如 sh swf/bin/guide.sh 4.8（章节号见 swf/guide/README.md）\n' >&2; exit 2 ;;
esac

for f in swf/guide/*.md; do
  [ -f "$f" ] || continue
  # 标题形如“## 4. 标题”或“### 4.8 标题”；代码块（```）里的 # 行是示例，不算标题
  OUT=$(LC_ALL=C tr -d '\r' < "$f" | awk -v n="$N" '
    /^```/ { fence = !fence; if (on) print; next }
    !fence && /^##+ / {
      lvl = index($0, " ") - 1
      num = $2; sub(/\.$/, "", num)
      if (on && lvl <= on) exit
      if (!on && (num "") == (n "")) on = lvl
    }
    on { print }')
  if [ -n "$OUT" ]; then
    printf '（%s）\n%s\n' "$f" "$OUT"
    exit 0
  fi
done
printf '没有找到第 %s 节（章节号见 swf/guide/README.md）\n' "$N" >&2
exit 1
