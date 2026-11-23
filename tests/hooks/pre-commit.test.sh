#!/bin/sh
. "$(dirname "$0")/../lib.sh"
enter_new_repo

backlog() {
  printf '# 功能清单\n\n状态：草稿\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 脚手架 | %s | |\n' "$1" > docs/backlog.md
}

backlog 未开始 && git add docs/backlog.md
expect_ok "backlog 合法状态放行" git commit -q -m "docs: backlog"

backlog 进行中 && git add docs/backlog.md
expect_fail "backlog 非法状态被拒" git commit -q -m "docs: backlog"
git reset -q --hard

printf '# x\n\n| 图例 | 说明 |\n|---|---|\n| a | b |\n\n状态：草稿\n\n| 编号 | 状态 |\n|---|---|\n| F001 | 未开始 |\n' > docs/backlog.md
git add docs/backlog.md
expect_ok "backlog 前有其他表格仍能正确识别" git commit -q -m "docs: backlog 加图例"

printf '# 无状态行\n' > docs/project.md && git add docs/project.md
expect_fail "核心文档缺少状态行被拒" git commit -q -m "docs: project"
git reset -q --hard

git checkout -q -b feat/F001
backlog 已完成 && git add docs/backlog.md
expect_fail "功能分支修改 backlog 被拒" git commit -q -m "docs: F001 改 backlog"
git reset -q --hard

mkdir -p docs/features
printf '# F001 甲\n\n## 进度\n- 任务：T1 完成\n- 返工：第 1 次，实现偏离方案\n' > docs/features/F001-a.md && git add docs/features/F001-a.md
expect_ok "进度中的“返工：”前缀放行" git commit -q -m "docs: F001 登记返工第 1 次"
printf '# F001 甲\n\n## 进度\n- 重做：第 1 次\n' > docs/features/F001-a.md && git add docs/features/F001-a.md
expect_fail "进度中的非法前缀被拒" git commit -q -m "docs: F001 非法进度"
git reset -q --hard

# 功能文件中的记录只能追加（AGENTS.md §1）
FF=docs/features/F001-b.md
printf '# F001 甲\n\n## 验收标准\n- [ ] AC1 导出 xlsx\n\n## 任务\n- [x] T1 实现（覆盖 AC1；验证：单测）\n\n## 进度\n只追加，不修改\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n\n## 验证记录\n（实际验证时填写）\n\n## 审查记录\n### 第 1 次审查（2026-01-01，审查到提交 abc1234）\n没有问题。\n\n## 问题\n- 本地用 H2 代替金仓\n\n## 变更记录\n- 2026-01-01 方案变更：改用驱动 A（待人确认）\n' > "$FF" && git add "$FF"
expect_ok "规范的功能文件放行" git commit -q -m "docs: F001 功能文件"
edit() { sed "$1" "$FF" > "$FF.tmp" && mv "$FF.tmp" "$FF" && git add "$FF"; }

edit '/^- 代码审查：第 1 次/d'
expect_fail "删除进度行被拒" git commit -q -m "docs: F001 删进度"
git reset -q --hard
edit 's/^- 代码审查：第 1 次，没有问题/- 代码审查：第 1 次，有 3 条必须改/'
expect_fail "改写进度行被拒" git commit -q -m "docs: F001 改进度"
git reset -q --hard
edit 's/^没有问题。$/有 3 条必须改。/'
expect_fail "改写审查记录被拒" git commit -q -m "docs: F001 改审查记录"
git reset -q --hard
edit '/^- 本地用 H2/d'
expect_fail "删除“问题”中的条目被拒" git commit -q -m "docs: F001 删问题"
git reset -q --hard

edit 's/^- 本地用 H2 代替金仓$/- 本地用 H2 代替金仓（已解决：改连真实金仓）/; s/（待人确认）$/（人确认）/; s/^（实际验证时填写）$/AC1：单测通过/'
expect_ok "问题标已解决、待人确认改为人确认、替换占位说明都放行" git commit -q -m "docs: F001 更新记录"
edit '/^- 代码审查：第 1 次/a - 任务：T2 完成'
expect_ok "追加进度行放行" git commit -q -m "docs: F001 追加进度"

# 旧版模板留下的示例行与说明句可以替换为真实内容
FC=docs/features/F001-c.md
printf '# F001 丙\n\n## 问题\n开发过程中暴露的问题、阻塞原因与待决的疑问。\n\n## 变更记录\n- 2026-01-01 需求变更 / 方案变更 / 缺陷修复 / 返工：……（待人确认 / 人确认）\n' > "$FC" && git add "$FC" && git commit -q -m "docs: F001 旧模板功能文件" || abort "提交失败"
printf '# F001 丙\n\n## 问题\n- 驱动缺失\n\n## 变更记录\n- 2026-01-02 方案变更：改用驱动 A（待人确认）\n' > "$FC" && git add "$FC"
expect_ok "替换旧模板的示例行与说明句放行" git commit -q -m "docs: F001 填写真实内容"

# AC 原文只能经变更记录修改（功能分支上）
edit 's/^- \[ \] AC1 导出 xlsx$/- [x] AC1 导出 xlsx/'
expect_ok "只勾选 AC 放行" git commit -q -m "docs: F001 勾选 AC1"
edit 's/^- \[x\] AC1 导出 xlsx$/- [x] AC1 导出 xlsx（已在真实环境通过）/'
expect_fail "改写 AC 原文且没有新增变更记录被拒" git commit -q -m "docs: F001 改 AC"
printf -- '- 2026-01-02 方案变更：AC1 补充真实环境（待人确认）\n' >> "$FF" && git add "$FF"
expect_ok "改写 AC 原文并新增变更记录放行" git commit -q -m "docs: F001 改 AC 并记录"

# 登记实际验证或验收报告的提交里不能夹带代码
edit '/^- 任务：T2 完成/a - 实际验证：第 1 次，全部通过'
echo 'code' > app.txt && git add app.txt
expect_fail "登记实际验证时夹带代码被拒" git commit -q -m "feat: F001 验证并改代码"
git reset -q app.txt && rm -f app.txt
expect_ok "只登记实际验证放行" git commit -q -m "docs: F001 第 1 次实际验证"

# 已提交的记录不得用 reset / amend 撤回（AGENTS.md §1）：被撤回又改过功能文件的提交，要先在功能文件中登记
DROP=$(git rev-parse HEAD | cut -c1-7)
git reset -q --hard HEAD~1
edit '/^- 任务：T2 完成/a - 实际验证：第 1 次，中断（后端中途退出）'
expect_fail "撤回改过功能文件的提交后再提交被拒" git commit -q -m "docs: F001 第 1 次实际验证中断"
edit "/^- 本地用 H2/a - 撤回了提交 $DROP（第 1 次实际验证记录），原因：后端中途退出"
expect_ok "在“问题”中登记被撤回的提交号后放行" git commit -q -m "docs: F001 第 1 次实际验证中断"
echo code > app.txt && git add app.txt && git commit -q -m "feat: F001 临时代码" || abort "提交失败"
git reset -q --hard HEAD~1
edit '/^- 实际验证：第 1 次，中断/a - 实际验证：第 2 次，全部通过'
expect_ok "撤回没改过功能文件的提交不影响登记" git commit -q -m "docs: F001 第 2 次实际验证"
edit 's/^- 实际验证：第 2 次，全部通过$/- 实际验证：第 2 次，全部通过（含 AC1）/'
git commit -q --amend --no-edit >/dev/null 2>&1 || abort "amend 失败"
edit '/^- 实际验证：第 2 次/a - 验收报告：已提交，等人确认'
expect_fail "commit --amend 改写过的记录提交也被查出" git commit -q -m "docs: F001 验收报告"
git reset -q --hard
git checkout -q main

# 一次只做一个功能：设计中 / 待确认 / 开发中 合计不超过 1 个（先以 F001 已在开发中为起点，状态流转的批准见 approval.test.sh）
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 开发中 | |\n' > docs/backlog.md && git add docs/backlog.md && git commit --no-verify -q -m "docs: 起点" || abort "提交失败"
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 开发中 | |\n| F002 | 乙 | 待确认 | |\n| F003 | 丙 | 阻塞 | |\n' > docs/backlog.md && git add docs/backlog.md
expect_fail "两个功能同时在进行中被拒" git commit -q -m "docs: 两个进行中"
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 开发中 | |\n| F002 | 乙 | 阻塞 | |\n| F003 | 丙 | 阻塞 | |\n' > docs/backlog.md && git add docs/backlog.md
expect_ok "一个进行中、其余阻塞放行" git commit -q -m "docs: 一个进行中"

mkdir -p spike && echo x > spike/a.txt && git add -f spike/a.txt
expect_fail "提交 spike/ 被拒" git commit -q -m "chore: F001 spike"
finish
