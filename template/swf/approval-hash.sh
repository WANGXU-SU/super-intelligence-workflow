#!/bin/sh
# 批准记录绑定的内容指纹（只读）：从标准输入读文件内容，输出指纹。
# approve.sh 批准时记下指纹，pre-commit 与 status.sh 用它判断“现在的内容是不是开发者批准的那一版”。
# 用法：sh swf/approval-hash.sh feature < docs/features/F001-x.md   只取“要做什么”“验收标准”“方案”三节，勾选状态不计
#       sh swf/approval-hash.sh doc < docs/project.md               全文，不含“状态：”行
# 规范化：去掉 CR、行尾空白与空行，换行符、勾选 AC 和改状态行都不会改变指纹。

set -eu

norm() { LC_ALL=C tr -d '\r' | sed 's/[[:space:]]*$//'; }

case "${1:-}" in
  feature)
    norm | awk '/^## / { f = ($0 == "## 要做什么" || $0 == "## 验收标准" || $0 == "## 方案"); if (f) print; next } f' \
      | sed 's/^- \[[xX]\] /- [ ] /' | awk 'NF' | git hash-object --stdin ;;
  doc)
    norm | awk 'NF && $0 !~ /^状态：/' | git hash-object --stdin ;;
  *)
    printf '用法：sh swf/approval-hash.sh feature|doc < 文件\n' >&2
    exit 2 ;;
esac
