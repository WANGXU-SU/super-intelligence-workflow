#!/bin/sh
. "$(dirname "$0")/../lib.sh"
enter_new_repo

out() { sh swf/status.sh; }
has() { out | grep -qx "$1"; }

expect_ok "安装后钩子已启用" has "hooks: enabled"
expect_ok "输出工作流版本" has "swf_version: $(cat "$ROOT/VERSION")"
expect_ok "无材料时为阶段 A" has "stage: A 准备材料"

mkdir -p docs/inputs/ui/exact && echo png > docs/inputs/ui/exact/F001-login.png
expect_ok "深层设计图计入需求材料" has "stage: B 梳理需求"

for f in open-questions project; do printf '# %s\n\n状态：已确认\n' "$f" > "docs/$f.md"; done
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 阻塞 | 等答复 |\n| F002 | 乙 | 阻塞 | 已解除，排队待恢复 |\n| F003 | 丙 | 未开始 | |\n' > docs/backlog.md
expect_ok "多个阻塞时优先选中排队待恢复的功能" has "active_feature: F002 乙 (阻塞)"

git config --unset core.hooksPath
expect_ok "未启用钩子时输出 disabled" has "hooks: disabled"
finish
