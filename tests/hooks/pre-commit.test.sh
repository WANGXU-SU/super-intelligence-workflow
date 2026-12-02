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
printf '# F001 甲\n\n## 验收标准\n- [ ] AC1 导出 xlsx\n\n## 任务\n- [x] T1 实现（覆盖 AC1；验证：单测）\n\n## 进度\n只追加，不修改\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n\n## 验证记录\n（实际验证时填写）\n\n## 审查记录\n### 第 1 次审查（2026-01-01，审查到提交 abc1234）\n没有问题。\n\n## 问题\n- 本地用内存数据库代替 PostgreSQL\n\n## 变更记录\n- 2026-01-01 方案变更：改用驱动 A（待确认）\n' > "$FF" && git add "$FF"
expect_ok "规范的功能文件放行" git commit -q -m "docs: F001 功能文件"
edit() { sed "$1" "$FF" > "$FF.tmp" && mv "$FF.tmp" "$FF" && git add "$FF"; }
edit_after() { after_line "$1" "$2" "$FF" && git add "$FF"; }

edit '/^- 代码审查：第 1 次/d'
expect_fail "删除进度行被拒" git commit -q -m "docs: F001 删进度"
git reset -q --hard
edit 's/^- 代码审查：第 1 次，没有问题/- 代码审查：第 1 次，有 3 条必须改/'
expect_fail "改写进度行被拒" git commit -q -m "docs: F001 改进度"
git reset -q --hard
edit 's/^没有问题。$/有 3 条必须改。/'
expect_fail "改写审查记录被拒" git commit -q -m "docs: F001 改审查记录"
git reset -q --hard
edit '/^- 本地用内存数据库/d'
expect_fail "删除“问题”中的条目被拒" git commit -q -m "docs: F001 删问题"
git reset -q --hard

edit 's/^- 本地用内存数据库代替 PostgreSQL$/- 本地用内存数据库代替 PostgreSQL（已解决：改连真实 PostgreSQL）/; s/（待确认）$/（已确认）/; s/^（实际验证时填写）$/AC1：单测通过/'
expect_ok "问题标已解决、待确认改为已确认、替换占位说明都放行" git commit -q -m "docs: F001 更新记录"
edit_after '- 代码审查：第 1 次' '- 任务：T2 完成'
expect_ok "追加进度行放行" git commit -q -m "docs: F001 追加进度"
edit_after '只追加，不修改' '## 临时'
expect_fail "在进度中间插入标题（把原有记录划出进度一节）被拒" git commit -q -m "docs: F001 插标题"
git reset -q --hard
git config color.diff always
edit '/^- 代码审查：第 1 次/d'
expect_fail "开了 color.diff=always 时删除进度行仍被拒" git commit -q -m "docs: F001 删进度"
git reset -q --hard
git config --unset color.diff

# 旧版模板留下的示例行与说明句可以替换为真实内容
FC=docs/features/F001-c.md
printf '# F001 丙\n\n## 问题\n开发过程中暴露的问题、阻塞原因与待决的疑问。\n\n## 变更记录\n- 2026-01-01 需求变更 / 方案变更 / 缺陷修复 / 返工：……（待确认 / 已确认）\n' > "$FC" && git add "$FC" && git commit -q -m "docs: F001 旧模板功能文件" || abort "提交失败"
printf '# F001 丙\n\n## 问题\n- 驱动缺失\n\n## 变更记录\n- 2026-01-02 方案变更：改用驱动 A（待确认）\n' > "$FC" && git add "$FC"
expect_ok "替换旧模板的示例行与说明句放行" git commit -q -m "docs: F001 填写真实内容"

# 新模板（0.16.0 起）变更记录一节是占位说明：批准后追加第一条变更时可以替换掉它；占位说明本身不算待确认的变更
FN=docs/features/F001-n.md
printf '# F001 新\n\n## 变更记录\n（批准后有修改时追加，每条写日期、类别（需求变更 / 方案变更 / 缺陷修复 / 返工）与内容，末尾加待确认标记；起草时保持本占位）\n' > "$FN" && git add "$FN" && git commit -q -m "docs: F001 新模板功能文件" || abort "提交失败"
expect_fail "新模板的变更记录占位不含待确认标记" grep -q '（待确认）' "$FN"
printf '# F001 新\n\n## 变更记录\n- 2026-01-02 方案变更：改用驱动 B（待确认）\n' > "$FN" && git add "$FN"
expect_ok "批准后用第一条变更替换新模板的占位说明放行" git commit -q -m "docs: F001 第一条变更"
FA=docs/features/F001-ac.md
printf '# F001 改 AC\n\n## 验收标准\n- [ ] AC1 导出 xlsx\n\n## 变更记录\n（批准后有修改时追加，每条写日期、类别（需求变更 / 方案变更 / 缺陷修复 / 返工）与内容，末尾加待确认标记；起草时保持本占位）\n' > "$FA" && git add "$FA" && git commit -q -m "docs: F001 改 AC 前" || abort "提交失败"
printf '# F001 改 AC\n\n## 验收标准\n- [ ] AC1 导出 xlsx 与 csv\n\n## 变更记录\n（批准后有修改时追加，每条写日期、类别（需求变更 / 方案变更 / 缺陷修复 / 返工）与内容，末尾加待确认标记；起草时保持本占位）\n' > "$FA" && git add "$FA"
expect_fail "改 AC 原文、变更记录只有占位说明被拒" git commit -q -m "docs: F001 改 AC"
printf '# F001 改 AC\n\n## 验收标准\n- [ ] AC1 导出 xlsx 与 csv\n\n## 变更记录\n- 2026-01-02 需求变更：AC1 增加 csv（待确认）\n' > "$FA" && git add "$FA"
expect_ok "改 AC 原文时用第一条变更替换占位说明放行" git commit -q -m "docs: F001 改 AC 并记录"

# 只豁免模板原有的占位行：正文里含“……”、以“（”开头的记录仍然只能追加
printf '\n## 验证记录\n### 第 1 次\n- AC1：页面显示“正在导出……”，下载成功\n（子代理执行）原始输出：exit 0\n' >> "$FC" && git add "$FC" && git commit -q -m "docs: F001 第 1 次验证记录" || abort "提交失败"
sed '/正在导出/d' "$FC" > "$FC.tmp" && mv "$FC.tmp" "$FC" && git add "$FC"
expect_fail "删除含“……”的验证记录被拒" git commit -q -m "docs: F001 删验证记录"
git reset -q --hard
sed '/^（子代理执行）/d' "$FC" > "$FC.tmp" && mv "$FC.tmp" "$FC" && git add "$FC"
expect_fail "删除以“（”开头的验证记录被拒" git commit -q -m "docs: F001 删验证记录"
git reset -q --hard
FD=docs/features/F001-d.md
printf '# F001 丁\n\n## 问题\n无\n\n## 审查记录\n（代码审查时追加问题表与“AC 核对”表）\n' > "$FD" && git add "$FD" && git commit -q -m "docs: F001 丁" || abort "提交失败"
printf '# F001 丁\n\n## 问题\n- 驱动缺失\n\n## 审查记录\n### 第 1 次审查（2026-01-02，审查到提交 abc1234）\n没有问题。\n' > "$FD" && git add "$FD"
expect_ok "替换“无”与模板占位说明放行" git commit -q -m "docs: F001 丁 填写"

# AC 原文只能经变更记录修改（功能分支上）
edit 's/^- \[ \] AC1 导出 xlsx$/- [x] AC1 导出 xlsx/'
expect_fail "不在实际验证时勾选 AC 被拒（会缩小重新验证的范围）" git commit -q -m "docs: F001 勾选 AC1"
edit_after '- 任务：T2 完成' '- 实际验证：第 1 次，AC2 无法验证（缺测试数据），等待开发者决定'
edit_after 'AC1：单测通过' '- 第 1 次验证：AC1 通过，AC2 缺测试数据'
expect_ok "随实际验证进度行一起勾选 AC 放行" git commit -q -m "docs: F001 勾选 AC1"
edit 's/^- \[x\] AC1 导出 xlsx$/- [x] AC1 导出 xlsx（已在真实环境通过）/'
expect_fail "改写 AC 原文且没有新增变更记录被拒" git commit -q -m "docs: F001 改 AC"
printf -- '- 2026-01-02 方案变更：AC1 补充真实环境（待确认）\n' >> "$FF" && git add "$FF"
expect_ok "改写 AC 原文并新增变更记录放行" git commit -q -m "docs: F001 改 AC 并记录"

# 登记实际验证或验收报告的提交里不能夹带代码
edit_after '- 实际验证：第 1 次，AC2 无法验证（缺测试数据），等待开发者决定' '- 实际验证：第 1 次，全部通过'
edit_after '- 第 1 次验证：AC1 通过' '- 第 1 次补充验证：全部通过'
echo 'code' > app.txt && git add app.txt
expect_fail "登记实际验证时夹带代码被拒" git commit -q -m "feat: F001 验证并改代码"
git reset -q app.txt && rm -f app.txt
expect_ok "只登记实际验证放行" git commit -q -m "docs: F001 第 1 次实际验证"

# status.sh 按“代码审查 / 实际验证 / 已处理审查”行的后半句判断下一步：新追加的这三类行必须用固定写法
vocab() { git checkout -q -- "$FF"; edit_after '- 实际验证：第 1 次，全部通过' "$1"; }
for bad in '- 任务：缺陷修复' '- 代码审查：第 2 次，无问题' '- 实际验证：第 2 次,全部通过' '- 实际验证：第 2 次，全部验证通过' '- 已处理审查：第 2 次，已修复（只改了注释）'; do
  vocab "$bad"
  expect_fail "进度行写法不对被拒：$bad" git commit -q -m "docs: F001 进度"
  git reset -q --hard
done
# 追加“验收报告：”进度行时，“## 验收报告”一节不能为空（防误写到“## 变更记录”下面）
vocab '- 验收报告：已提交，等待开发者确认'
printf '\n### 误写进变更记录的验收报告\n- 全部通过\n' >> "$FF" && git add "$FF"
expect_fail "验收报告误写进变更记录（## 验收报告为空）被拒" git commit -q -m "docs: F001 验收报告写错节"
git reset -q --hard
vocab '- 验收报告：已提交，等待开发者确认'
printf '\n## 验收报告\n### 第 1 次验收报告\n- 全部通过\n' >> "$FF" && git add "$FF"
expect_ok "验收报告写在“## 验收报告”节下放行" git commit -q -m "docs: F001 验收报告"
git reset -q --hard HEAD~1
# 追加“代码审查：”进度行时，“## 审查记录”一节必须在本次提交新增实质内容（防第 1 次和第 2 次误写到文件末尾）
FE=docs/features/F001-e.md
printf '# F001 戊\n\n## 任务\n- [x] T1 实现（覆盖 AC1；验证：单测）\n\n## 进度\n- 任务：T1 完成\n\n## 审查记录\n（代码审查时追加问题表与“AC 核对”表）\n\n## 变更记录\n' > "$FE" && git add "$FE" && git commit -q -m "docs: F001 戊" || abort "提交失败"
after_line '- 任务：T1 完成' '- 已处理审查：第 1 次，已修复（免复审：只改了注释）' "$FE" && git add "$FE"
expect_fail "没有初审记录就登记“已处理审查 / 免复审”被拒" git commit -q -m "docs: F001 跳过初审"
git reset -q --hard
after_line '- 任务：T1 完成' '- 代码审查：第 1 次，没有问题' "$FE" && printf '\n### 第 1 次审查\n没有问题。\n' >> "$FE" && git add "$FE"
expect_fail "审查记录误写进变更记录（## 审查记录为空）被拒" git commit -q -m "docs: F001 第 1 次代码审查"
git reset -q --hard
after_line '- 任务：T1 完成' '- 代码审查：第 1 次，没有问题' "$FE" && after_line '（代码审查时追加' '（子代理执行）没有问题。' "$FE" && git add "$FE"
expect_ok "审查记录写在“## 审查记录”节下（含全角括号开头正文）放行" git commit -q -m "docs: F001 第 1 次代码审查"
after_line '## 进度' '- 代码审查：第 2 次，没有问题' "$FE" && after_line '（子代理执行）没有问题。' '### 第 2 次审查：没有问题' "$FE" && git add "$FE"
expect_fail "进度行倒序插在已有进度行上方被拒（5.1e）" git commit -q -m "docs: F001 倒序插进度行"
git reset -q --hard
after_line '- 代码审查：第 1 次，没有问题' '- 代码审查：第 2 次，没有问题' "$FE" && printf '\n### 误写进变更记录的第 2 次审查\n没有问题。\n' >> "$FE" && git add "$FE"
expect_fail "第 2 次审查记录误写进变更记录（## 审查记录未新增内容）被拒" git commit -q -m "docs: F001 第 2 次代码审查写错节"
git reset -q --hard
after_line '- 代码审查：第 1 次，没有问题' '- 代码审查：第 2 次，没有问题' "$FE" && after_line '（子代理执行）没有问题。' '### 第 2 次审查：没有问题' "$FE" && git add "$FE"
expect_ok "第 2 次审查记录新增到“## 审查记录”节下放行" git commit -q -m "docs: F001 第 2 次代码审查"
git reset -q --hard HEAD~3
vocab '- 代码审查：第 2 次，有 1 条必须改、2 条建议改' && edit_after '没有问题。' '### 第 2 次审查：有 1 条必须改'
expect_ok "固定写法的进度行放行：代码审查" git commit -q -m "docs: F001 进度"
git reset -q --hard HEAD~1
vocab '- 实际验证：第 2 次，全部通过（AC1 开发者接受为遗留）'
expect_ok "固定写法的进度行放行：接受遗留无需重增验证记录" git commit -q -m "docs: F001 进度"
git reset -q --hard HEAD~1
vocab '- 实际验证：第 2 次，全部通过（AC1 待开发者试用时验证）'
expect_fail "待开发者试用时验证的进度行仍要求验证记录有新增（不当作接受遗留）" git commit -q -m "docs: F001 进度"
edit_after '- 第 1 次补充验证：全部通过' '### 第 2 次验证：AC1 待开发者试用时验证（操作步骤：导出后打开文件）'
expect_ok "固定写法的进度行放行：待开发者试用时验证并新增验证记录" git commit -q -m "docs: F001 进度"
git reset -q --hard HEAD~1
vocab '- 实际验证：第 2 次，AC1 无法验证（缺测试数据），等待开发者决定' && edit_after '- 第 1 次补充验证：全部通过' '### 第 2 次验证：AC1 缺测试数据'
expect_ok "固定写法的进度行放行：实际验证无法验证" git commit -q -m "docs: F001 进度"
git reset -q --hard HEAD~1
vocab '- 已处理审查：第 2 次，已修复（免复审：只改了注释）'
expect_ok "固定写法的进度行放行：已处理审查免复审" git commit -q -m "docs: F001 进度"
git reset -q --hard HEAD~1
vocab '- 代码审查：第 2 次，无问题' && git commit -q --no-verify -m "docs: F001 旧版本写的进度" || abort "提交失败"
edit_after '- 代码审查：第 2 次，无问题' '- 任务：T3 完成'
expect_ok "已提交的旧写法不再检查，只查新追加的行" git commit -q -m "docs: F001 T3"
git reset -q --hard HEAD~2

# 撤回已提交的记录仍被 AGENTS.md §1 禁止，但 0.6.0 起钩子不再查 reflog，改由 status.sh 的 dropped_records 提醒（见 tests/status）
git reset -q --hard HEAD~1
edit_after '- 实际验证：第 1 次，AC2 无法验证（缺测试数据），等待开发者决定' '- 实际验证：第 1 次，中断（后端中途退出）'
edit_after '- 第 1 次验证：AC1 通过' '- 第 1 次验证中断：后端中途退出'
expect_ok "撤回过提交后再提交功能文件，钩子不再拦截" git commit -q -m "docs: F001 第 1 次实际验证中断"
git reset -q --hard
git checkout -q main

# 一次只做一个功能：设计中 / 待确认 / 开发中 合计不超过 1 个（先以 F001 已在开发中为起点，状态流转的批准见 approval.test.sh）
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 开发中 | |\n' > docs/backlog.md && git add docs/backlog.md && git commit --no-verify -q -m "docs: 起点" || abort "提交失败"
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 开发中 | |\n| F002 | 乙 | 待确认 | |\n| F003 | 丙 | 阻塞 | |\n' > docs/backlog.md && git add docs/backlog.md
expect_fail "两个功能同时在进行中被拒" git commit -q -m "docs: 两个进行中"
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 开发中 | |\n| F002 | 乙 | 阻塞 | |\n| F003 | 丙 | 阻塞 | |\n' > docs/backlog.md && git add docs/backlog.md
expect_ok "一个进行中、其余阻塞放行" git commit -q -m "docs: 一个进行中"

# main 上不改开发中或已完成的功能的“要做什么 / 验收标准 / 方案”；未开始、阻塞等的功能照常可以改
FM=docs/features/F001-m.md
printf '# F001 甲\n\n## 要做什么\n导出\n\n## 验收标准\n- [ ] AC1 导出 xlsx\n\n## 方案\n后端生成\n\n## 任务\n- [ ] T1 实现（覆盖 AC1；验证：单测）\n\n## 进度\n\n## 变更记录\n' > "$FM"
sed 's/F001 甲/F003 丙/' "$FM" > docs/features/F003-m.md
git add docs/features && git commit --no-verify -q -m "docs: 功能文件" || abort "提交失败"
sedi 's/AC1 导出 xlsx/AC1 导出 csv/' "$FM" && git add "$FM"
expect_fail "main 上改开发中的功能的 AC 被拒" git commit -q -m "docs: F001 改 AC"
git reset -q --hard
printf -- '- 2026-01-02 缺陷修复：导出编码\n' >> "$FM" && git add "$FM"
expect_ok "main 上给开发中的功能追加变更记录（不改方案）放行" git commit -q -m "docs: F001 追加记录"
sedi 's/AC1 导出 xlsx/AC1 导出 csv/' docs/features/F003-m.md && git add docs/features/F003-m.md
expect_ok "main 上改阻塞的功能的 AC 放行" git commit -q -m "docs: F003 改 AC"

# 功能分支上：已有任务只能改勾选；插入没闭合的 ``` 不能借“纯追加”跳过检查；解决冲突的合并提交也要保留记录
git checkout -q -b feat/F009
FT=docs/features/F009-t.md
printf '# F009 庚\n\n## 验收标准\n- [ ] AC1 导出\n\n## 任务\n- [ ] T1 实现（覆盖 AC1；验证：单测）\n- [ ] T2 补测试（覆盖 AC1；验证：单测）\n\n## 进度\n- 任务：T1 完成\n\n## 变更记录\n' > "$FT"
echo base > clash.txt
git add "$FT" clash.txt && git commit --no-verify -q -m "docs: F009 功能文件" || abort "提交失败"
sedi '/T2 补测试/d' "$FT" && git add "$FT"
expect_fail "功能分支上删除未完成的任务被拒" git commit -q -m "docs: F009 删任务"
git reset -q --hard
sedi 's/^- \[ \] T1/- [x] T1/' "$FT" && printf -- '- [ ] T3 补日志（覆盖 AC1；验证：单测）\n' > "$R/.t3" && after_line '- [ ] T2' "$(cat "$R/.t3")" "$FT" && git add "$FT"
expect_ok "功能分支上勾选任务、追加任务放行" git commit -q -m "docs: F009 勾选 T1、追加 T3"
sedi 's/^## 验收标准$/## 验收标准 /; s/^- \[ \] AC1 导出/- [x] AC1 导出/' "$FT" && git add "$FT"
expect_fail "“## 验收标准”行尾带空格时，不随实际验证勾选 AC 仍被拒" git commit -q -m "docs: F009 勾选 AC1"
git reset -q --hard
printf '```\n- [x] AC9 示例写法\n```\n' > "$R/.blk" && awk -v f="$R/.blk" '{ print } /^- \[ \] AC1 导出/ { while ((getline l < f) > 0) print l }' "$FT" > "$FT.tmp" && mv "$FT.tmp" "$FT"
printf -- '- 2026-01-02 方案变更：AC 下补充写法示例（待确认）\n' >> "$FT" && git add "$FT"
expect_ok "代码块里的“- [x] AC9”示例不算勾选 AC" git commit -q -m "docs: F009 补示例"
git reset -q --hard HEAD~1
after_line '- [ ] AC1 导出' '```' "$FT" && git add "$FT"
expect_fail "插入没闭合的 \`\`\`（把后面各节吞进代码块）被拒" git commit -q -m "docs: F009 插代码块"
git reset -q --hard
echo feat > clash.txt && git add clash.txt && git commit --no-verify -q -m "feat: F009 改 clash" || abort "提交失败"
git checkout -q main && echo main > clash.txt && git add clash.txt && git commit --no-verify -q -m "chore: main 改 clash" || abort "提交失败"
git checkout -q feat/F009
git merge -q main >/dev/null 2>&1
echo merged > clash.txt && sedi '/^- 任务：T1 完成$/d' "$FT" && git add clash.txt "$FT"
expect_fail "解决冲突的合并提交删掉进度记录被拒" git commit -q --no-edit
git checkout -q HEAD -- "$FT"
expect_ok "解决冲突的合并提交保留记录放行" git commit -q --no-edit
git checkout -q main

mkdir -p spike && echo x > spike/a.txt && git add -f spike/a.txt
expect_fail "提交 spike/ 被拒" git commit -q -m "chore: F001 spike"
finish
