#!/bin/sh
# 只取配套手册（swf/guide/）中的一节（只读）：不必为了一节读完整个文件。
# 用法：sh swf/bin/guide.sh 9.5        也可以写 §9.5；章节号与所在文件的对照见 swf/guide/README.md
#       sh swf/bin/guide.sh 10         整章（到下一个同级或更高级标题为止）
# Windows PowerShell：powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/guide.sh 9.5

set -eu
cd "$(dirname "$0")/../.." || exit 1

N=${1:-}
N=${N#§}
case "$N" in
  ""|*[!0-9.]*|.*|*.) printf '用法：sh swf/bin/guide.sh <章节号>，如 sh swf/bin/guide.sh 9.5（章节号见 swf/guide/README.md）\n' >&2; exit 2 ;;
esac

# swf/guide/ 不存在或为空时，通配符不会展开，awk 会报“打不开文件”，先挡住
set -- swf/guide/*.md
[ -f "$1" ] || { printf '找不到 swf/guide/ 中的手册：重新安装或升级 SWF 后再试\n' >&2; exit 1; }

# 一个 awk 依次读完 swf/guide/*.md（原来每个文件要起 tr 和 awk 两个进程）：
# 标题形如“## 4. 标题”或“### 4.8 标题”；代码块（```）里的 # 行是示例，不算标题。找到后先输出所在文件，到下一个同级或更高级标题为止
if awk -v n="$N" '
  # 空行先攒着，后面还有内容才输出：结尾的空行不输出（与原来用 $(...) 取输出的结果一致）
  function out(l) { if (l == "") { blank++; return } while (blank) { print ""; blank-- } print l }
  FNR == 1 { if (on) exit; fence = 0 }
  { sub(/\r$/, "") }
  /^```/ { fence = !fence; if (on) out($0); next }
  !fence && /^##+ / {
    lvl = index($0, " ") - 1
    num = $2; sub(/\.$/, "", num)
    if (on && lvl <= on) exit
    if (!on && (num "") == (n "")) { on = lvl; printf "（%s）\n", FILENAME }
  }
  on { out($0) }
  END { exit (on ? 0 : 1) }' "$@"; then
  exit 0
fi
printf '没有找到第 %s 节（章节号见 swf/guide/README.md）\n' "$N" >&2
exit 1
