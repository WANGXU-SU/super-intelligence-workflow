#!/bin/sh
. "$(dirname "$0")/../lib.sh"
# 本文件只测路由：为了快速构造各种进度，功能文件的提交用 --no-verify 跳过“记录只追加”等钩子检查（钩子另见 tests/hooks）
enter_new_repo

out() { sh swf/bin/status.sh; }
has() { out | grep -qx "$1"; }
# next <skill> <prompt>：校验 status.sh 给出的下一步（只运行一次 status.sh）
next() { o=$(out); printf '%s
' "$o" | grep -qx "next_skill: $1" && printf '%s
' "$o" | grep -qx "next_prompt: $2"; }

expect_ok "安装后钩子已启用" has "hooks: enabled"
expect_ok "输出工作流版本" has "swf_version: $(cat "$ROOT/VERSION")"
expect_ok "无材料时为阶段 A" has "stage: A 准备材料"
expect_ok "阶段 A 下一步为 swf-2-plan P1" next swf-2-plan P1
expect_ok "阶段 A 输出一行进度" sh -c "sh swf/bin/status.sh | grep -q '^summary: 阶段 A 准备材料｜'"
expect_fail "只有 SWF 接入文件时不算已有项目" sh -c "sh swf/bin/status.sh | grep -q '^existing_project:'"
# install.sh --tools 装进项目的 Skill 目录也算接入文件
mkdir -p .agents/skills/swf-x .cursor/skills/swf-x .github/skills/swf-x
for d in .agents .cursor .github; do echo x > "$d/skills/swf-x/SKILL.md"; done
git add .agents .cursor .github && git commit -q -m "chore: 项目级 Skill" >/dev/null 2>&1
expect_fail "项目级 Skill 目录不算业务代码" sh -c "sh swf/bin/status.sh | grep -q '^existing_project:'"
git rm -q -r .agents .cursor .github && git commit -q -m "移除项目级 Skill" >/dev/null 2>&1
# 已有项目：接入前已有业务代码时，提醒开发者说要做什么、先按 P1 登记，不直接改代码
mkdir -p src && echo 'class A {}' > src/A.java && git add src/A.java && git commit -q -m "历史代码" >/dev/null 2>&1
expect_ok "仓库已有业务代码时标为已有项目" has "existing_project: 是（接入前已有业务代码）"
expect_ok "已有项目阶段 A 仍走 P1" next swf-2-plan P1
expect_ok "已有项目提示先登记、不直接改代码" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: 已有项目：.*不直接改代码'"
git rm -q -r src && git commit -q -m "移除历史代码" >/dev/null 2>&1

mkdir -p docs/inputs/ui/exact && echo png > docs/inputs/ui/exact/F001-login.png
expect_ok "深层设计图计入需求材料" has "stage: B 梳理需求"
expect_ok "无 open-questions 时下一步为 P1" next swf-2-plan P1
printf '# 待确认事项\n\n状态：草稿\n' > docs/open-questions.md
expect_ok "open-questions 为草稿时下一步为 P4" next swf-2-plan P4

printf '# 待确认事项\n\n状态：已确认\n' > docs/open-questions.md
expect_ok "无 project 时下一步为 P2" next swf-2-plan P2
printf '# 技术方案\n\n状态：已确认\n' > docs/project.md
expect_ok "无 backlog 时下一步为 P3" next swf-2-plan P3

printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 阻塞 | 等答复 |\n| F002 | 乙 | 阻塞 | 已解除，排队待恢复 |\n| F003 | 丙 | 未开始 | |\n' > docs/backlog.md
expect_ok "多个阻塞时优先选中排队待恢复的功能" has "active_feature: F002 乙 (阻塞)"
expect_ok "排队待恢复时下一步为 swf-6-change P9" next swf-6-change P9

printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 阻塞 | 等答复 |\n| F003 | 丙 | 未开始 | |\n' > docs/backlog.md
expect_ok "阻塞且有未开始功能时下一步为起草 P5" next swf-3-feature P5
expect_ok "提示可先起草的功能编号" has "next_hint: F001 阻塞中，可先起草 F003 功能文件（它依赖的功能都已完成）"

# “未开始”只选依赖的功能都已完成的
BH='# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 依赖的功能 | 状态 | 备注 |\n|---|---|---|---|---|\n'
printf "$BH"'| F001 | 甲 | — | 阻塞 | 等答复 |\n| F003 | 丙 | F001 | 未开始 | |\n' > docs/backlog.md
expect_ok "剩下的未开始功能都依赖阻塞的功能时，等答复（P15）" next swf-6-change P15
expect_ok "等答复时说明未开始的功能在等哪个前置功能" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: .*F003 等 F001（阻塞）'"
printf "$BH"'| F001 | 甲 | — | 已完成 | |\n| F002 | 乙 | F004 | 未开始 | |\n| F003 | 丙 | F001 | 未开始 | |\n| F004 | 丁 | F001、F002 | 未开始 | |\n' > docs/backlog.md
expect_ok "跳过依赖没完成的功能，选依赖都已完成的" has "active_feature: F003 丙 (未开始)"
printf "$BH"'| F001 | 甲 | — | 已完成 | |\n| F002 | 乙 | F003 | 未开始 | |\n| F003 | 丙 | F002 | 未开始 | |\n' > docs/backlog.md
expect_ok "剩下的功能都在等前置功能时不算全部已完成" has "active_feature: 无（剩下的功能都在等前置功能）"
expect_fail "剩下的功能都在等前置功能时不提示交付" has "next_hint: 全部功能已完成，汇报可交付的状态和遗留项"
printf "$BH"'| F001 | 甲 | — | 已完成 | |\n| F002 | 乙 | F999 | 未开始 | |\n' > docs/backlog.md
expect_ok "依赖写了 backlog 里没有的编号时说明“backlog 里没有”" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: .*F002 等 F999（backlog 里没有）'"
printf "$BH"'| F001 | 甲 | — | 已完成 | |\n| F002 | 乙 | 导出 UTF8、PDF1 与 F001a 格式 | 未开始 | |\n' > docs/backlog.md
expect_ok "依赖列里 UTF8、PDF1、F001a 这类词不当作功能编号" has "active_feature: F002 乙 (未开始)"

# 待确认功能：未批准时下一步为 P5（读一次审阅清单），批准后为 P6
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F003 | 丙 | 待确认 | |\n' > docs/backlog.md
mkdir -p docs/features
printf '# F003 丙\n\n## 要做什么\n导出\n\n## 验收标准\n- [ ] AC1 导出\n\n## 方案\n后端\n\n## 任务\n- [ ] T1 实现\n\n## 进度\n' > docs/features/F003-c.md
git add docs/backlog.md docs/features/F003-c.md && git commit --no-verify -q -m "docs: F003 待确认" || abort "main 提交失败"
expect_ok "待确认且未批准时下一步为 P5（一次审阅）" next swf-3-feature P5
mkdir -p docs/approvals
printf '# 批准记录\n\n- 2026-01-01 10:00 | feature | F003 | %s | tester | 确认\n' "$(git show HEAD:docs/features/F003-c.md | sh swf/bin/approval-hash.sh feature)" > docs/approvals/F003.md
git add docs/approvals/F003.md && git commit --no-verify -q -m "approve: F003" || abort "main 提交失败"
expect_ok "待确认且已批准时下一步为 P6" next swf-3-feature P6
git rm -q docs/approvals/F003.md docs/features/F003-c.md && git commit --no-verify -q -m "chore: 清理 F003 待确认测试" || abort "main 提交失败"

# “开发中”细分路由：在 feat/F003 上放功能文件
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F003 | 丙 | 开发中 | |\n' > docs/backlog.md
git add -A && git commit --no-verify -q -m "docs: F003 开发中" || abort "main 提交失败"
git checkout -q -b feat/F003
FF=docs/features/F003-c.md
printf '# F003 丙\n\n## 任务\n- [ ] T1 实现\n\n## 进度\n' > "$FF"
git add -A && git commit -q -m "docs: F003 功能文件" || abort "feat 提交失败"
expect_ok "有未勾选任务时下一步为 swf-3-feature P7" next swf-3-feature P7
expect_ok "开发中时输出一行进度（功能完成数与任务进度）" sh -c "sh swf/bin/status.sh | grep -q '^summary: 阶段 E 功能开发｜功能 0/1 已完成｜F003 丙（开发中），任务 0/1｜下一步：'"
printf '# F003 丙\n\n## 任务\n- [X] T1 实现\n- [ ] T2 补充\n\n## 进度\n- 任务：T1 完成\n' > "$FF"
expect_ok "大写 [X] 勾选的任务计入已完成" sh -c "sh swf/bin/status.sh | grep -q '^summary: .*任务 1/2｜'"
git checkout -q -- "$FF"

printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n\n## 进度\n- 任务：T1 完成\n' > "$FF"
git commit --no-verify -q -am "feat: F003 完成 T1" || abort "feat 提交失败"
expect_ok "任务完成且无审查时下一步为初审 P10" next swf-4-review P10
printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n\n## 进度\n- 任务：T1 完成\n- 已处理审查：第 1 次，已修复（免复审：只改了注释）\n' > "$FF"
expect_ok "无初审记录直接写免复审时拦回 P10 初审（不转 P12）" next swf-4-review P10
printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n\n## 审查记录\n没有问题。\n' > "$FF"
expect_ok "审查记录漏写 ### 标题时仍按进度行计入 review_count" has "review_count: 1"
git checkout -q -- "$FF"

printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，有 1 条必须改\n\n## 审查记录\n### 第 1 次\n' > "$FF"
git commit --no-verify -q -am "docs: F003 审查" || abort "feat 提交失败"
expect_ok "审查有问题时下一步为 swf-4-review P11" next swf-4-review P11

printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n\n## 审查记录\n### 第 1 次\n' > "$FF"
git commit --no-verify -q -am "docs: F003 审查通过" || abort "feat 提交失败"
expect_ok "审查没有问题时下一步为 swf-5-deliver P12" next swf-5-deliver P12
printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n- 返工：第 1 次，实现偏离方案\n\n## 审查记录\n### 第 1 次\n' > "$FF"
git commit --no-verify -q -am "docs: F003 返工" || abort "feat 提交失败"
expect_ok "进度最后一行为返工时下一步为 swf-6-change P17" next swf-6-change P17
printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n- [ ] T2 返工修复\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n- 返工：第 1 次，实现偏离方案\n\n## 审查记录\n### 第 1 次\n' > "$FF"
git commit --no-verify -q -am "docs: F003 登记返工任务" || abort "feat 提交失败"
expect_ok "返工任务未完成时下一步为 swf-3-feature P7" next swf-3-feature P7
printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n\n## 审查记录\n### 第 1 次\n' > "$FF"
git commit --no-verify -q -am "docs: F003 恢复测试状态" || abort "feat 提交失败"
git checkout -q main
expect_ok "在 main 上也能读取功能分支的进度" next swf-5-deliver P12
sed 's/| 开发中 |/| 已完成 |/' docs/backlog.md > docs/backlog.tmp && mv docs/backlog.tmp docs/backlog.md
expect_ok "核心文档有未提交修改时输出文件名" has "uncommitted_core_docs: docs/backlog.md"
expect_ok "核心文档有未提交修改时下一步先提醒提交" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: 先请开发者确认并提交核心文档的未提交修改（docs/backlog.md），再'"
git checkout -q -- docs/backlog.md
expect_ok "核心文档无未提交修改时输出无" has "uncommitted_core_docs: 无"

# 返工的中间状态：backlog 已在 main 上重开（备注“返工第 N 次”），功能文件还没登记“返工：”
sed 's/| F003 | 丙 | 开发中 | |/| F003 | 丙 | 开发中 | 返工第 1 次：漏做 |/' docs/backlog.md > docs/backlog.tmp && mv docs/backlog.tmp docs/backlog.md
git commit --no-verify -q -am "docs: F003 返工第 1 次" || abort "main 提交失败"
expect_ok "已重开返工、功能文件未登记时下一步为 P17（不能提示合并）" next swf-6-change P17
git branch -q -m feat/F003 feat/F003-old
expect_ok "已重开返工、功能分支尚未重建时下一步为 P17" next swf-6-change P17
git branch -q -m feat/F003-old feat/F003
git checkout -q feat/F003
printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n- [ ] T2 补做\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n- 返工：第 1 次，漏做\n\n## 审查记录\n### 第 1 次\n' > "$FF"
git commit --no-verify -q -am "docs: F003 登记返工第 1 次" || abort "feat 提交失败"
expect_ok "返工登记完成后下一步为 P7" next swf-3-feature P7
# 新的做法：先只登记返工（不加任务），进度最后一行是“返工：”，下一步是拟定任务并请开发者确认
printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n- 返工：第 1 次，漏做\n\n## 审查记录\n### 第 1 次\n' > "$FF"
expect_ok "只登记了返工、还没加任务时下一步为 P17" next swf-6-change P17
expect_ok "只登记返工时提示先请开发者确认任务" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: F003 已登记返工：拟定修复任务'"
# 返工的任务做完、只改了测试：也要复审，不能登记免复审
mkdir -p src && echo t > src/a.test.js && git add src/a.test.js && git commit --no-verify -q -m "test: F003 返工补测试" || abort "feat 提交失败"
printf '# F003 丙\n\n## 任务\n- [x] T1 实现\n- [x] T2 补测试\n\n## 进度\n- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n- 返工：第 1 次，漏做\n- 任务：T2 完成\n\n## 审查记录\n### 第 1 次\n' > "$FF"
expect_ok "返工后只改了测试也要复审（P10，不是 P11 免复审）" next swf-4-review P10
expect_ok "返工后的复审提示重新核对整份方案" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: 对 F003 做返工后的复审'"
git rm -q --cached src/a.test.js && rm -rf src && git commit --no-verify -q -m "test: F003 撤回测试文件" || abort "feat 提交失败"
git checkout -q -- "$FF"

# 审查之后又改了代码：要先复审，不能直接进入验证；合并 main 带进来的改动不算
P1='- 任务：T1 完成\n- 代码审查：第 1 次，没有问题\n- 返工：第 1 次，漏做\n- 任务：T2 完成\n- 代码审查：第 2 次，没有问题'
feat_file() { printf "# F003 丙\n\n## 任务\n- [x] T1 实现\n- [x] T2 补做\n\n## 进度\n$1\n\n## 审查记录\n### 第 1 次\n### 第 2 次\n" > "$FF"; }
feat_file "$P1"
git commit --no-verify -q -am "docs: F003 第 2 次代码审查" || abort "feat 提交失败"
expect_ok "复审没有问题时下一步为 P12" next swf-5-deliver P12
expect_ok "输出下一步要读的提示词文件" has "next_prompt_file: swf/prompts/P12.md"
expect_ok "第 1 次实际验证时重验范围为全部" has "reverify_ac: 全部（第 1 次验证）"
echo code > app.txt && git add app.txt && git commit -q -m "feat: F003 审查后又改代码" || abort "feat 提交失败"
expect_ok "审查之后又改了代码时下一步为复审 P10" next swf-4-review P10
P2="$P1"'\n- 代码审查：第 3 次，没有问题'
feat_file "$P2"
git commit --no-verify -q -am "docs: F003 第 3 次代码审查" || abort "feat 提交失败"
expect_ok "复审覆盖新改动后下一步为 P12" next swf-5-deliver P12
git checkout -q main && echo m > fix.txt && git add fix.txt && git commit -q -m "fix(x): F001 小修复" || abort "main 提交失败"
git checkout -q feat/F003 && git merge -q --no-edit main >/dev/null 2>&1 || abort "合并 main 失败"
expect_ok "合并 main 带进来的改动不要求复审" next swf-5-deliver P12

# 审查之后的修复只改了测试与验证脚本：提示登记免复审（P11）；改了业务代码时仍复审
mkdir -p src/test && echo t > src/test/AppTest.java && echo s > scripts/smoke-check.sh && git add src/test scripts/smoke-check.sh && git commit --no-verify -q -m "test: F003 补测试" || abort "feat 提交失败"
feat_file "$P2"'\n- 任务：T3 完成'
git commit --no-verify -q -am "docs: F003 T3 完成" || abort "feat 提交失败"
expect_ok "只改测试与验证脚本时下一步为 P11 免复审" next swf-4-review P11
expect_ok "只改测试与验证脚本时输出 fix_scope" has "fix_scope: 只改测试与验证脚本（scripts/smoke-check.sh src/test/AppTest.java）"
echo code2 > app2.txt && git add app2.txt && git commit --no-verify -q -m "fix: F003 改业务代码" || abort "feat 提交失败"
expect_ok "修复含业务代码时下一步为复审 P10" next swf-4-review P10
expect_ok "修复含业务代码时 fix_scope 列出业务文件" has "fix_scope: 含业务代码或配置（app2.txt）"
feat_file "$P2"'\n- 任务：T3 完成\n- 代码审查：第 4 次，没有问题'
git commit --no-verify -q -am "docs: F003 第 4 次代码审查" || abort "feat 提交失败"
expect_ok "复审之后下一步为 P12" next swf-5-deliver P12

# 实际验证：全部通过（含开发者接受的遗留）才出报告；还有未决项时仍停在 P12
feat_file "$P2"'\n- 实际验证：第 1 次，AC1 无法验证（缺测试数据），等待开发者决定'
git commit --no-verify -q -am "docs: F003 第 1 次实际验证有未决项" || abort "feat 提交失败"
expect_ok "实际验证有未决项时下一步仍为 P12（不出报告）" next swf-5-deliver P12
expect_ok "实际验证有未决项时提示先请开发者决定" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: .*还有未决项'"
feat_file "$P2"'\n- 实际验证：第 1 次，AC1–AC2 全部通过，AC3 无法验证'
git commit --no-verify -q -am "docs: F003 实际验证写法不规范" || abort "feat 提交失败"
expect_ok "“全部通过”不是结论本身时不出报告" next swf-5-deliver P12
feat_file "$P2"'\n- 实际验证：第 1 次，全部通过（AC1 开发者接受为遗留）'
git commit --no-verify -q -am "docs: F003 第 1 次实际验证通过" || abort "feat 提交失败"
expect_ok "全部通过（含接受的遗留）时下一步为 P13" next swf-5-deliver P13
feat_file "$P2"'\n- 实际验证：第 1 次，全部通过（AC1 待开发者试用时验证）'
git commit --no-verify -q -am "docs: F003 第 1 次实际验证通过，AC1 待试用" || abort "feat 提交失败"
expect_ok "全部通过（ACx 待开发者试用时验证）时下一步为 P13" next swf-5-deliver P13

# 合并前试用发现问题：登记“试用反馈：”后，下一步为拟定修复任务
feat_file "$P2"'\n- 实际验证：第 1 次，全部通过\n- 验收报告：已提交，等待开发者确认\n- 试用反馈：第 1 次，导出缺表头'
git commit --no-verify -q -am "docs: F003 第 1 次试用反馈" || abort "feat 提交失败"
expect_ok "试用反馈后下一步为 swf-5-deliver P13" next swf-5-deliver P13
expect_ok "试用反馈后提示拟定修复任务" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: .*试用反馈'"

# 实际验证因环境原因中断：下一步仍为 P12，重新验证；连续中断 2 次时停下请开发者决定
feat_file "$P2"'\n- 实际验证：第 2 次，中断（后端中途退出）'
git commit --no-verify -q -am "docs: F003 第 2 次实际验证中断" || abort "feat 提交失败"
expect_ok "实际验证中断后下一步仍为 P12" next swf-5-deliver P12
expect_ok "实际验证中断后提示排除原因重新验证" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: .*上次实际验证中断：排除原因后重新验证'"
# §4 引用的脚本不存在时，实际验证前先停下请开发者选择
[ -f docs/project.md ] && cp docs/project.md "$R/.project.bak"
printf '# 技术方案\n\n状态：已确认\n\n## 4. 启动与验证命令\n- 冒烟测试：`powershell -NoProfile -File scripts/smoke-test.ps1`\n\n## 5. 项目红线\n' > docs/project.md
expect_ok "输出 §4 缺失的脚本" has "s4_missing_scripts: scripts/smoke-test.ps1"
expect_ok "§4 脚本缺失时实际验证的下一步提示先停下" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: .*§4 引用的脚本不存在（scripts/smoke-test.ps1），先停下请开发者选择'"
if [ -f "$R/.project.bak" ]; then mv "$R/.project.bak" docs/project.md; else rm -f docs/project.md; fi
feat_file "$P2"'\n- 实际验证：第 2 次，中断（后端中途退出）\n- 实际验证：第 3 次，中断（后端中途退出）'
git commit --no-verify -q -am "docs: F003 第 3 次实际验证中断" || abort "feat 提交失败"
expect_ok "连续中断 2 次时提示停下" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: .*已连续中断 2 次：停下'"

# 重新验证的范围：未勾选的 AC，加上上次验证之后新增任务覆盖的 AC
ffv() { printf "# F003 丙\n\n## 验收标准\n- [x] AC1 甲\n- [ ] AC2 乙（同 AC1）\n- [x] AC3 丙\n\n## 任务\n- [x] T1 实现\n- [x] T2 补做\n$2\n\n## 进度\n$1\n\n## 审查记录\n### 第 1 次\n### 第 2 次\n" > "$FF"; }
ffv "$P2"'\n- 实际验证：第 4 次，AC2 不通过，新增 T4' ""
git commit --no-verify -q -am "docs: F003 第 4 次实际验证" || abort "feat 提交失败"
expect_ok "验证不通过后重验范围为未勾选的 AC" has "reverify_ac: AC2"
ffv "$P2"'\n- 实际验证：第 4 次，AC2 不通过，新增 T4\n- 任务：T4 完成\n- 已处理审查：第 3 次，已修复（免复审：只改了一处判断且补了复现测试）' '- [x] T4 修复（覆盖 AC2、AC3；验证：单测）'
git commit --no-verify -q -am "docs: F003 T4 完成" || abort "feat 提交失败"
expect_ok "修复后下一步为 P12" next swf-5-deliver P12
expect_ok "重验范围加上新增任务覆盖的 AC" has "reverify_ac: AC2 AC3"
expect_ok "重验提示写明手工验证只重做这些 AC" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: .*手工验证只重做 AC2 AC3'"

# 已提交又被撤回的记录：输出提交号，下一步先如实登记；登记后不再提醒
expect_ok "没有撤回的记录时输出无" has "dropped_records: 无"
DROP=$(git rev-parse HEAD | cut -c1-7)
git reset -q --hard HEAD~1
expect_ok "撤回改过功能文件的提交时输出提交号" has "dropped_records: $DROP"
expect_ok "有撤回的记录时下一步先提醒登记" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: 功能分支上有改过功能文件、又被 git reset'"
printf '\n## 问题\n- 撤回了提交 %s（第 3 次实际验证中断记录），原因：测试\n' "$DROP" >> "$FF"
git commit --no-verify -q -am "docs: F003 登记撤回的提交" || abort "feat 提交失败"
expect_ok "登记撤回的提交号后不再提醒" has "dropped_records: 无"
# 内容不变的 rebase（换到新的 main 上）不算撤回：分支上有同样改动的提交按 patch-id 跳过
git checkout -q main && echo r > rebase.txt && git add rebase.txt && git commit -q -m "chore: main 上的新提交" || abort "main 提交失败"
git checkout -q feat/F003 && git rebase -q main >/dev/null 2>&1 || abort "rebase 失败"
expect_ok "内容不变的 rebase 不算撤回的记录" has "dropped_records: 无"

# 合并 main 时解决冲突自己改的内容，算作审查之后的改动；照搬一边的干净合并不算
echo feat > clash.txt && git add clash.txt && git commit --no-verify -q -m "feat: F003 clash" || abort "feat 提交失败"
printf -- '- 代码审查：第 9 次，没有问题\n' >> "$FF" && git commit --no-verify -q -am "docs: F003 第 9 次代码审查" || abort "feat 提交失败"
expect_ok "审查之后没有改动时 code_after_review 为无" has "code_after_review: 无"
printf '9.9.9\n' > swf/VERSION && printf '# 升级\n' >> swf/README.md && printf '# 忽略\n' >> .gitignore && git add swf/VERSION swf/README.md .gitignore && git commit --no-verify -q -m "chore: F003 升级 SWF" || abort "feat 提交失败"
expect_ok "审查之后纯 SWF 升级提交（含 swf/VERSION 与 .gitignore）不算审查之后的改动" has "code_after_review: 无"
git reset -q --hard HEAD~1
printf '# 擅自改 swf\n' >> swf/README.md && git add swf/README.md && git commit --no-verify -q -m "chore: F003 单改 swf" || abort "feat 提交失败"
expect_ok "审查之后未升级 swf/VERSION 却改了 swf/ 仍算审查之后的改动" has "code_after_review: $(git rev-parse --short HEAD)"
git reset -q --hard HEAD~1
printf '9.9.9\n' > swf/VERSION && echo mix > clash.txt && git add swf/VERSION clash.txt && git commit --no-verify -q -m "chore: F003 升级夹带业务代码" || abort "feat 提交失败"
expect_ok "审查之后 SWF 升级提交夹带业务代码仍算审查之后的改动" has "code_after_review: $(git rev-parse --short HEAD)"
git reset -q --hard HEAD~1
git checkout -q main && echo main > clash.txt && git add clash.txt && git commit --no-verify -q -m "chore: main 改 clash" || abort "main 提交失败"
git checkout -q feat/F003
BEFORE_MERGE=$(git rev-parse HEAD)
git merge -q main >/dev/null 2>&1
echo '两边合起来另写的内容' > clash.txt && git add clash.txt && git commit --no-verify -q --no-edit || abort "合并提交失败"
expect_ok "解决冲突时自己改的内容算作审查之后的改动" has "code_after_review: $(git rev-parse --short HEAD)"
git reset -q --hard "$BEFORE_MERGE"
git merge -q main >/dev/null 2>&1
git checkout -q --ours clash.txt && git add clash.txt && git commit --no-verify -q --no-edit || abort "合并提交失败"
expect_ok "解决冲突时照搬功能分支一边，不算审查之后的改动" has "code_after_review: 无"
git checkout -q main

# Windows：PowerShell 包装能找到 Git 自带的 sh 并正常输出中文
if command -v powershell.exe >/dev/null 2>&1; then
  if powershell.exe -NoProfile -File swf/bin/sh.ps1 swf/bin/status.sh 2>/dev/null | tr -d '\r' | grep -qx "stage: E 功能开发"; then
    ok "PowerShell 包装可运行 status.sh 且中文不乱码"
  else
    ng "PowerShell 包装可运行 status.sh 且中文不乱码"
  fi
fi

mkdir -p src/a
expect_ok "在子目录运行也以仓库根目录为准" sh -c "cd src/a && sh ../../swf/bin/status.sh | grep -qx 'stage: E 功能开发'"

git branch -q -m main trunk
expect_ok "没有 main 分支时下一步先提醒" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: 仓库没有 main 分支'"
expect_ok "没有 main 分支时体检提醒" sh -c "sh swf/bin/doctor.sh | grep -q '^doctor: warn  仓库没有 main 分支'"
git branch -q -m trunk main
expect_fail "有 main 分支时不提醒" sh -c "sh swf/bin/status.sh | grep -q '仓库没有 main 分支'"

git config --unset core.hooksPath
expect_ok "未启用钩子时输出 disabled" has "hooks: disabled"
expect_ok "未启用钩子时下一步优先为初始化" next swf-1-session P0
expect_ok "未启用钩子时提示里保留原本的下一步" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: 先运行 sh swf/bin/init.sh 启用钩子，再..*'"
git config core.hooksPath swf/hooks
# SWF 接入文件（AGENTS.md / swf/VERSION / .gitattributes）尚未提交进 HEAD 时（无论未跟踪还是已 git add 暂存），禁止继续 P1 或后续步骤
HEAD_ONB=$(git rev-parse HEAD)
cp AGENTS.md "$R/.agents.bak"
git rm -q AGENTS.md && git commit --no-verify -q -m "chore: 模拟无 AGENTS.md 的基线" || abort "提交失败"
cp "$R/.agents.bak" AGENTS.md
expect_ok "SWF 接入文件未跟踪时下一步停在 swf-1-session（不进入后续步骤）" next swf-1-session -
expect_ok "SWF 接入文件未提交时提示 1. 提交 / 2. 我先看看" sh -c "sh swf/bin/status.sh | grep -q '^next_hint: SWF 接入文件.*1\. 提交（推荐）/ 2\. 我先看看'"
git add AGENTS.md
expect_ok "SWF 接入文件已 git add 暂存但未提交时同样停在 swf-1-session" next swf-1-session -
git reset -q --hard "$HEAD_ONB"
cp .gitattributes "$R/.attr.bak"
git rm -q .gitattributes && git commit --no-verify -q -m "chore: 模拟无 .gitattributes 的基线" || abort "提交失败"
cp "$R/.attr.bak" .gitattributes
expect_ok ".gitattributes 未提交进 HEAD 时同样停在 swf-1-session" next swf-1-session -
git add .gitattributes
expect_ok ".gitattributes 已 git add 暂存但未提交时同样停在 swf-1-session" next swf-1-session -
git reset -q --hard "$HEAD_ONB"
finish
