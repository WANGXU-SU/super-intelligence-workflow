#!/bin/sh
# 批准记录绑定的内容指纹（只读）：从标准输入读文件内容，输出指纹。
# approve.sh 批准时记下指纹，pre-commit 与 status.sh 用它判断“现在的内容是不是开发者批准的那一版”。
# 用法：sh swf/bin/approval-hash.sh feature < docs/features/F001-x.md   只取“要做什么”“验收标准”“方案”三节，勾选状态不计
#       sh swf/bin/approval-hash.sh doc < docs/project.md               全文，不含“状态：”行
# 规范化：去掉 CR、行尾空白与空行，换行符、勾选 AC 和改状态行都不会改变指纹。
# 规范化在一个 awk 里完成（Windows 上每起一个进程要几十毫秒）；结果必须与旧版逐字节一致，否则已有的批准记录会失效。
# 唯一的例外（0.13.3）：代码块（```）里以 “## ” 开头的行不再当成章节标题，只有方案里带这种示例代码的功能文件指纹会变。

set -eu

case "${1:-}" in
  feature|doc) ;;
  *)
    printf '用法：sh swf/bin/approval-hash.sh feature|doc < 文件\n' >&2
    exit 2 ;;
esac
awk -v kind="$1" '
  { gsub(/\r/, ""); sub(/[[:space:]]+$/, "") }
  kind == "doc" { if (NF && $0 !~ /^状态：/) print; next }
  /^```/ { fc = !fc }
  !fc && /^## / { f = ($0 == "## 要做什么" || $0 == "## 验收标准" || $0 == "## 方案"); if (f) print; next }
  f { sub(/^- \[[xX]\] /, "- [ ] "); if (NF) print }' | git hash-object --stdin
