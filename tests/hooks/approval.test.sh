#!/bin/sh
# 开发者批准（swf/bin/approve.sh）与提交钩子的确认权检查（AGENTS.md §1）
. "$(dirname "$0")/../lib.sh"
enter_new_repo
# 测试的临时输出写在仓库根目录，不让它们弄脏工作区（approve.sh --merge 要求工作区干净）
printf '.ap\n.local.bak\n.launched\n.fake-term\n.blk\n' >> .git/info/exclude

H() { git show "HEAD:$2" | sh swf/bin/approval-hash.sh "$1"; }
# 模拟 approve.sh 写出的一行批准记录并提交：appr <记录文件> <类型> <对象> <指纹或提交>
appr() {
  mkdir -p docs/approvals
  [ -f "$1" ] || printf '# 批准记录\n\n' > "$1"
  printf -- '- 2026-01-01 10:00 | %s | %s | %s | tester | 测试\n' "$2" "$3" "$4" >> "$1"
  git add "$1" && git commit -q -m "approve: $3 $2" >/dev/null 2>&1
}
# 只追加并暂存一行批准记录、不提交（模拟 approve.sh 把批准和状态变更放进同一次提交）
appr_stage() {
  printf -- '- 2026-01-01 10:00 | %s | %s | %s | tester | 测试\n' "$2" "$3" "$4" >> "$1"
  git add "$1"
}
st() { sh swf/bin/status.sh | grep -qx "$1"; }

# 1. 窗口批准不弹窗口时，approve.sh 必须在交互式终端里运行（测试环境没有终端时才能验证这一点）
if ! (: < /dev/tty) 2>/dev/null; then
  sh swf/bin/approve.sh F001 --window > "$R/.ap" 2>&1 < /dev/null; RC=$?
  expect_ok "没有交互式终端时 approve.sh 拒绝运行（退出码 3）" test "$RC" -eq 3
  expect_ok "拒绝时说明必须由开发者运行" grep -q '必须由开发者在自己的终端里运行' "$R/.ap"
else
  printf '  跳过：当前有交互式终端，不测 approve.sh 的拒绝路径\n'
fi

# 2. 内容指纹：勾选、任务、进度、状态行不影响；AC 与方案的改动会改变指纹
FF=docs/features/F001-a.md
mkdir -p docs/features
feature() { printf '# F001 甲\n\n## 要做什么\n导出\n\n## 验收标准\n- [%s] AC1 导出 xlsx\n\n## 方案\n%s\n\n## 任务\n- [ ] T1 实现（覆盖 AC1；验证：单测）\n%s\n## 进度\n%s\n## 验收报告\n### 第 1 次验收报告\n- 全部通过\n\n## 变更记录\n%s\n' "$1" "$2" "$3" "$4" "$5" > "$FF"; }
feature ' ' '后端生成' '' '' ''
A=$(sh swf/bin/approval-hash.sh feature < "$FF")
feature 'x' '后端生成' '- [ ] T2 补充（覆盖 AC1；验证：单测）' '- 任务：T1 完成' ''
expect_ok "勾选 AC、增加任务与进度不改变功能文件指纹" test "$A" = "$(sh swf/bin/approval-hash.sh feature < "$FF")"
feature ' ' '前端生成' '' '' ''
expect_fail "方案改动会改变功能文件指纹" test "$A" = "$(sh swf/bin/approval-hash.sh feature < "$FF")"
printf '# 技术方案\n\n状态：草稿\n\nJava\n' > "$R/.d1"; printf '# 技术方案\r\n\r\n状态：已确认\r\n\r\nJava\r\n' > "$R/.d2"
expect_ok "状态行与换行符不影响文档指纹" test "$(sh swf/bin/approval-hash.sh doc < "$R/.d1")" = "$(sh swf/bin/approval-hash.sh doc < "$R/.d2")"
# 方案里的示例代码有 “## ” 开头的行时，它后面的方案内容仍算进指纹（不会被当成新的一节截掉）
feature ' ' '示例：\n```\n## 不是标题\n```\n用驱动 A' '' '' ''
B=$(sh swf/bin/approval-hash.sh feature < "$FF")
feature ' ' '示例：\n```\n## 不是标题\n```\n用驱动 B' '' '' ''
expect_fail "代码块里的 ## 不截断方案，之后的改动仍会改变指纹" test "$B" = "$(sh swf/bin/approval-hash.sh feature < "$FF")"

# 3. 核心文档：草稿改为已确认要有对当前内容的批准
echo req > docs/inputs/req.md && git add docs/inputs/req.md && git commit -q -m "docs: 登记需求材料" || abort "提交失败"
printf '# 待确认事项\n\n状态：草稿\n\n1. 部署位置\n' > docs/open-questions.md && git add docs/open-questions.md && git commit -q -m "docs: oq" || abort "提交失败"
expect_ok "草稿时 status 提示开发者在终端运行 approve" sh -c "sh swf/bin/status.sh | grep -q 'approve.sh docs/open-questions.md'"
printf '# 技术方案\n\n状态：草稿\n\n后端 Java\n' > docs/project.md && git add docs/project.md && git commit -q -m "docs: project 草稿" || abort "提交失败"
sedi 's/状态：草稿/状态：已确认/' docs/project.md && git add docs/project.md
expect_fail "没有批准就把核心文档改为已确认被拒" git commit -q -m "docs: 确认 project"
git checkout -q -- docs/project.md 2>/dev/null; git reset -q --hard
appr docs/approvals/docs.md doc docs/project.md "$(H doc docs/project.md)" || abort "批准记录提交失败"
sedi 's/状态：草稿/状态：已确认/' docs/project.md && git add docs/project.md
expect_ok "批准当前内容后改为已确认放行" git commit -q -m "docs: 确认 project"

appr docs/approvals/docs.md doc docs/open-questions.md "$(H doc docs/open-questions.md)" || abort "批准记录提交失败"
expect_ok "批准后 status 提示把状态改为已确认" st "approval: 已批准"
printf '# 待确认事项\n\n状态：已确认\n\n1. 部署位置：内网\n' > docs/open-questions.md && git add docs/open-questions.md
expect_fail "批准之后内容又改过，改为已确认被拒" git commit -q -m "docs: 确认 oq"
git reset -q --hard
sedi 's/状态：草稿/状态：已确认/' docs/open-questions.md && git add docs/open-questions.md
expect_ok "按批准的内容改为已确认放行" git commit -q -m "docs: 确认 oq"
# 已确认的核心文档不能改回草稿、不能删除（改回草稿后状态流转就不再核对批准）
sedi 's/状态：已确认/状态：草稿/' docs/project.md && git add docs/project.md
expect_fail "已确认的核心文档改回草稿被拒" git commit -q -m "docs: project 改回草稿"
git reset -q --hard
git rm -q docs/project.md
expect_fail "删除已确认的核心文档被拒" git commit -q -m "docs: 删 project"
git reset -q --hard
echo '补充一行' >> docs/project.md && git add docs/project.md
expect_ok "已确认的核心文档保持已确认修改内容放行" git commit -q -m "docs: project 补充"

# 第一次确认 backlog：草稿里写成“已完成”“开发中”的功能也要有对应的批准，不能借草稿绕过
HEAD_B=$(git rev-parse HEAD)
printf '# 功能清单\n\n状态：草稿\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F009 | 庚 | 已完成 | |\n' > docs/backlog.md && git add docs/backlog.md
expect_ok "草稿 backlog 里随便写状态放行（草稿不核对流转）" git commit -q -m "docs: backlog 草稿"
appr docs/approvals/docs.md doc docs/backlog.md "$(H doc docs/backlog.md)" || abort "批准记录提交失败"
sedi 's/状态：草稿/状态：已确认/' docs/backlog.md && git add docs/backlog.md
expect_fail "第一次确认 backlog 时，没有合并批准的“已完成”被拒" git commit -q -m "docs: 确认 backlog"
git reset -q --hard "$HEAD_B"

# 3.1 核心文档预览摘要：open-questions、project、backlog 均输出实质内容，不输出“（没有分节）”，且统一对话确认提示词
HEAD_SUM=$(git rev-parse HEAD)
printf '# 待确认事项\n\n状态：草稿\n\n| 编号 | 事项 | 确认必要性与影响范围 | 确认前的临时方案 | 优先 | 答复状态 | 结论 |\n|---|---|---|---|---|---|---|\n| 1 | 币种精度 | 影响金额计算 | 保留两位小数 | 是 | 待答复 | |\n| 2 | 导出格式 | 影响报表 | 默认 xlsx | 否 | 已答复 | 仅支持 CSV |\n' > docs/open-questions.md
printf '# docs/project.md — 测试项目\n\n状态：草稿\n\n## 2. 技术栈\n### 2.1 后端\n| 能力 | 选型 | 版本 | 维护与安全 | 推荐理由 | 依赖 |\n|---|---|---|---|---|---|\n| 开发框架 | Spring Boot | 3.4.0 | — | 成熟 | — |\n\n### 2.4 编码规范\n| 语言 / 文件类型 | 采用的规范（版本、链接） | 自动检查工具（版本、规则集） | 本项目的补充或例外 |\n|---|---|---|---|\n| Java | Google Java Style | Checkstyle 10 | — |\n\n## 4、启动与验证命令\n- 测试层级：单元测试；集成测试：不做；冒烟测试：不做\n- 启动：./mvnw spring-boot:run\n- 快速验证：./mvnw -q test\n- 全量验证：./mvnw -q verify（排除的测试如下）\n- 排除 ATest：依赖外部接口\n- 排除 BTest：原来就失败\n- 排除 CTest：原来就失败\n- 排除 DTest：原来就失败\n- 排除 ETest：原来就失败\n- 冒烟测试：不做\n- 生产环境：不允许；测试环境是否真实发出短信、邮件：否\n\n## 5、项目红线\n- 禁止引入未经确认的第三方依赖\n- 禁止修改历史迁移脚本\n' > docs/project.md
printf '# 功能清单\n\n状态：草稿\n\n| 编号 | 功能 | 需求章节 | 依赖的待确认事项 | 依赖的功能 | 状态 | 备注 |\n|---|---|---|---|---|---|---|\n| F001 | 工程脚手架 | — | — | — | 未开始 | |\n| F002 | 记账 | §2 | 1 | F001 | 未开始 | |\n\n## 附录\n\n| 编号 | 功能 |\n|---|---|\n| X1 | 说明表不应算进功能数 |\n' > docs/backlog.md
git add docs/open-questions.md docs/project.md docs/backlog.md && git commit --no-verify -q -m "docs: 核心文档预览测试" || abort "提交失败"
sh swf/bin/approve.sh docs/open-questions.md > "$R/.ap" 2>&1; RC=$?
expect_ok "open-questions 预览列出条目统计与临时方案/结论" sh -c "test $RC -eq 0 && grep -q '共 2 项（已答复 1 / 待答复 1）' '$R/.ap' && grep -q '币种精度.*临时方案：保留两位小数' '$R/.ap' && grep -q '导出格式.*结论：仅支持 CSV' '$R/.ap'"
expect_fail "open-questions 预览不再出现（没有分节）" grep -q '没有分节' "$R/.ap"
expect_ok "对话确认提示统一为确认/同意/编号，不再诱导回复“批准”" sh -c "grep -q '明确回复“确认”“同意”或选定确认编号' '$R/.ap' && ! grep -q '如“确认”“批准”' '$R/.ap'"
sh swf/bin/approve.sh docs/project.md > "$R/.ap" 2>&1; RC=$?
expect_ok "project 预览列出技术选型、编码规范、§4 命令与项目红线" sh -c "test $RC -eq 0 && grep -q '开发框架：Spring Boot 3.4.0' '$R/.ap' && grep -q 'Java：Google Java Style（工具：Checkstyle 10）' '$R/.ap' && grep -q '启动：./mvnw spring-boot:run' '$R/.ap' && grep -q '禁止引入未经确认的第三方依赖' '$R/.ap'"
expect_ok "project 预览 §4 排除清单写长了也照列测试层级、冒烟测试与生产环境" sh -c "grep -q '测试层级：单元测试' '$R/.ap' && grep -q '冒烟测试：不做' '$R/.ap' && grep -q '生产环境：不允许' '$R/.ap' && ! grep -q '排除 ETest' '$R/.ap'"
sh swf/bin/approve.sh docs/backlog.md > "$R/.ap" 2>&1; RC=$?
expect_ok "backlog 预览列出功能清单条目" sh -c "test $RC -eq 0 && grep -q '【功能清单】共 2 个' '$R/.ap' && grep -q 'F002 记账.*依赖：F001' '$R/.ap'"
expect_fail "backlog 预览不再出现（没有分节）" grep -q '没有分节' "$R/.ap"
git reset -q --hard "$HEAD_SUM"

# 4. 批准记录只追加、格式由 approve.sh 决定
sedi 's/tester/someone/' docs/approvals/docs.md && git add docs/approvals/docs.md
expect_fail "改写已有的批准记录被拒" git commit -q -m "docs: 改批准记录"
git reset -q --hard
printf -- '- 已确认 F001\n' >> docs/approvals/docs.md && git add docs/approvals/docs.md
expect_fail "格式不对的批准记录被拒" git commit -q -m "docs: 手写批准"
git reset -q --hard

# 5. backlog：待确认改为开发中要有对当前功能文件的批准
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 甲 | 待确认 | |\n' > docs/backlog.md
feature ' ' '后端生成' '' '' ''
git add -A && git commit --no-verify -q -m "docs: F001 待确认" || abort "提交失败"
expect_ok "未批准时 status 显示 approval: 未批准" st "approval: 未批准"
sedi 's/| 待确认 |/| 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "没有批准功能文件就改为开发中被拒" git commit -q -m "docs: F001 开发中"
git reset -q --hard
appr docs/approvals/F001.md feature F001 "$(H feature "$FF")" || abort "批准记录提交失败"
expect_ok "批准后 status 显示 approval: 已批准" st "approval: 已批准"
feature ' ' '前端生成' '' '' '' && git add "$FF" && git commit -q -m "docs: F001 改方案" || abort "提交失败"
expect_ok "批准后又改了功能文件，status 显示批准后又有改动" st "approval: 批准后又有改动"
sedi 's/| 待确认 |/| 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "批准后功能文件又改过，改为开发中被拒" git commit -q -m "docs: F001 开发中"
git reset -q --hard
appr docs/approvals/F001.md feature F001 "$(H feature "$FF")" || abort "批准记录提交失败"
sedi 's/| 待确认 |/| 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_ok "重新批准后改为开发中放行" git commit -q -m "docs: F001 开发中"

# 6. 功能分支：批准过的“要做什么 / 验收标准 / 方案”改动要有待确认的变更记录；改为已确认之前要先批准变更
git checkout -q -b feat/F001
feature ' ' '前端生成，改用模板' '' '' ''
git add "$FF"
expect_fail "改了批准过的方案却没有待确认的变更记录被拒" git commit -q -m "docs: F001 改方案"
feature ' ' '前端生成，改用模板' '' '' '- 2026-01-02 方案变更：改用模板（待确认）'
git add "$FF"
expect_ok "改方案并登记待确认放行" git commit -q -m "docs: F001 改方案并登记"
expect_ok "有待确认的变更时 status 提示 approve --change" sh -c "sh swf/bin/status.sh | grep -q 'approve.sh F001 --change'"
feature ' ' '前端生成，改用模板' '' '' '- 2026-01-02 方案变更：改用模板（已确认）'
git add "$FF"
expect_fail "没有批准变更就改为已确认被拒" git commit -q -m "docs: F001 已确认"
git reset -q --hard
appr docs/approvals/F001.md change F001 "$(H feature "$FF")" || abort "批准记录提交失败"
expect_ok "批准记录单独提交后 status 仍提示 approve --change（还有待确认的项）" sh -c "sh swf/bin/status.sh | grep -q 'approve.sh F001 --change'"
feature ' ' '前端生成，改用模板' '' '' '- 2026-01-02 方案变更：改用模板（已确认）'
git add "$FF"
expect_fail "批准记录和改标记分两次提交被拒（只能由 approve.sh --change 在同一次提交里改）" git commit -q -m "docs: F001 已确认"
git reset -q --hard
appr_stage docs/approvals/F001.md change F001 "$(H feature "$FF")"
feature ' ' '前端生成，改用模板' '' '' '- 2026-01-02 方案变更：改用模板（已确认）'
git add "$FF"
expect_ok "批准记录与改标记在同一次提交里放行" git commit -q -m "approve: F001 批准 1 条变更"

# 6.1 只涉及任务的变更（不计入指纹，指纹与旧批准相同）：同样要在改标记的同一次提交里新增批准
T2='- [ ] T2 补导出日志（覆盖 AC1；验证：单测）'
CHG1='- 2026-01-02 方案变更：改用模板（已确认）'
feature ' ' '前端生成，改用模板' "$T2" '' "$(printf '%s\n%s' "$CHG1" '- 2026-01-03 方案变更：增加 T2（待确认）')"
git add "$FF" && git commit -q -m "docs: F001 登记增加 T2" || abort "提交失败"
expect_fail "只改任务的变更没批准时 status 不显示已批准" st "approval: 已批准"
feature ' ' '前端生成，改用模板' "$T2" '' "$(printf '%s\n%s' "$CHG1" '- 2026-01-03 方案变更：增加 T2（已确认）')"
git add "$FF"
expect_fail "只改任务的变更没批准就改为已确认被拒" git commit -q -m "docs: F001 已确认 T2"
git reset -q --hard
appr_stage docs/approvals/F001.md change F001 "$(H feature "$FF")"
feature ' ' '前端生成，改用模板' "$T2" '' "$(printf '%s\n%s' "$CHG1" '- 2026-01-03 方案变更：增加 T2（已确认）')"
git add "$FF"
expect_ok "只改任务的变更与批准同一次提交后改为已确认放行" git commit -q -m "approve: F001 批准 1 条变更"
CHG="$(printf '%s\n%s' "$CHG1" '- 2026-01-03 方案变更：增加 T2（已确认）')"

# 7. 已完成：要有合并批准，且合并进来的正是批准的提交
feature ' ' '前端生成，改用模板' "$T2" '- 验收报告：已提交，等待开发者确认' "$CHG"
sedi 's/^- \[ \] T\([0-9]\)/- [x] T\1/' "$FF" && after_line '### 第 1 次验收报告' '- 复核通过' "$FF"
git add "$FF" && git commit -q -m "docs: F001 验收报告" || abort "提交失败"
expect_ok "验收报告后 status 提示 approve --merge" sh -c "sh swf/bin/status.sh | grep -q 'approve.sh F001 --merge'"
appr docs/approvals/F001.md merge F001 "$(git rev-parse HEAD)" || abort "批准记录提交失败"
expect_ok "批准合并后 status 显示已批准合并" st "approval: 已批准合并"
git checkout -q main
# 功能分支拉出后，main 上有提到这个功能编号的其他提交（登记答复、阻塞说明等）：不能因此判定批准之后又改过
echo '答复：内网部署（涉及 F001）' >> docs/inputs/req.md && git add docs/inputs/req.md && git commit -q -m "docs: 登记需求方答复（涉及 F001）" || abort "提交失败"
git merge -q --no-ff -m "merge: F001" feat/F001 >/dev/null 2>&1 || abort "合并失败"
# 用 PR 合并时，改 backlog 之前可能又合进了别的分支（它从 main 拉出，也含批准的提交）：不能因此判定没合进来
git checkout -q -b hotfix-x && echo fix > hotfix.txt && git add hotfix.txt && git commit --no-verify -q -m "fix: 其他修复" || abort "提交失败"
git checkout -q main && git merge -q --no-ff -m "merge: hotfix-x" hotfix-x >/dev/null 2>&1 || abort "合并失败"
git branch -q -D hotfix-x
sedi 's/| 开发中 |/| 已完成 |/' docs/backlog.md && git add docs/backlog.md
expect_ok "合并了批准的提交后标为已完成放行（之后又合进别的分支也放行）" git commit -q -m "docs: F001 已完成"

# 没有合并批准、或批准之后又改了代码
printf '| F002 | 乙 | 开发中 | |\n' >> docs/backlog.md && git add docs/backlog.md && git commit --no-verify -q -m "docs: F002 开发中" || abort "提交失败"
git checkout -q -b feat/F002
echo v1 > app.txt && git add app.txt && git commit -q -m "feat: F002 v1" || abort "提交失败"
git checkout -q main && git merge -q --no-ff -m "merge: F002" feat/F002 >/dev/null 2>&1 || abort "合并失败"
sedi 's/| F002 | 乙 | 开发中 |/| F002 | 乙 | 已完成 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "没有合并批准就标为已完成被拒" git commit -q -m "docs: F002 已完成"
git reset -q --hard
git checkout -q feat/F002
V1=$(git rev-parse HEAD)
# 批准之后的改动不带功能编号（如在 PR 网页上直接改文件，不经过 commit-msg 钩子）也要发现
echo v2 > app.txt && git add app.txt && git commit --no-verify -q -m "chore: 在网页上直接改文件" || abort "提交失败"
appr docs/approvals/F002.md merge F002 "$V1" || abort "批准记录提交失败"
git checkout -q main && git merge -q --no-ff -m "merge: F002 again" feat/F002 >/dev/null 2>&1 || abort "合并失败"
sedi 's/| F002 | 乙 | 开发中 |/| F002 | 乙 | 已完成 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "批准合并之后又改了代码，标为已完成被拒" git commit -q -m "docs: F002 已完成"
git reset -q --hard

# 7.1 阻塞恢复：阻塞前从没批准过的功能，不能借阻塞直接改为开发中；批准过的照常恢复
F4=docs/features/F004-d.md
sedi 's/| F002 | 乙 | 开发中 |/| F002 | 乙 | 阻塞 |/' docs/backlog.md
printf '| F004 | 丁 | 阻塞 | |\n' >> docs/backlog.md
printf '# F004 丁\n\n## 要做什么\n导入\n\n## 验收标准\n- [ ] AC1 导入 xlsx\n\n## 方案\n后端解析\n\n## 任务\n- [ ] T1 实现（覆盖 AC1；验证：单测）\n\n## 进度\n\n## 验收报告\n### 第 1 次验收报告\n- 全部通过\n\n## 变更记录\n' > "$F4"
git add -A && git commit --no-verify -q -m "docs: F002、F004 阻塞" || abort "提交失败"
sedi 's/| F004 | 丁 | 阻塞 |/| F004 | 丁 | 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "阻塞前没批准过的功能直接改为开发中被拒" git commit -q -m "docs: F004 恢复"
git reset -q --hard
appr docs/approvals/F004.md feature F004 "$(H feature "$F4")" || abort "批准记录提交失败"
sedi 's/| F004 | 丁 | 阻塞 |/| F004 | 丁 | 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_ok "批准过的功能从阻塞恢复为开发中放行" git commit -q -m "docs: F004 恢复"

# 对话确认与窗口批准用的功能 F003：在 main 上、backlog 为“待确认”（与 F004 同时进行中，只为测试，跳过钩子）
F3=docs/features/F003-c.md
printf '# F003 丙\n\n## 要做什么\n需求来源：第 5 章。导出报表。\n\n## 验收标准\n- [ ] AC1 点击导出后下载 xlsx 文件\n- [ ] AC2 没有数据时提示“暂无数据”\n\n## 方案\n- **导出接口**（ReportController）：生成 xlsx\n\n## 任务\n- [ ] T1 导出接口：先写测试再实现（覆盖 AC1、AC2；验证：单测）\n\n## 进度\n\n## 验证记录\n（实际验证时追加“第 N 次”，不覆盖旧节）\n\n## 验收报告\n（P13 时追加，P12 全通过时同次提交）\n\n## 审查记录\n（代码审查时追加问题表与“AC 核对”表）\n\n## 变更记录\n' > "$F3"
printf '| F003 | 丙 | 待确认 | |\n' >> docs/backlog.md
sedi 's/| F004 | 丁 | 开发中 |/| F004 | 丁 | 阻塞 |/' docs/backlog.md
git add -A && git commit -q --no-verify -m "docs: F003 待确认" || abort "提交失败"

# 8. 窗口批准（approval: window）：AI 运行 approve.sh 时先做前置检查，再弹出独立窗口由开发者作答，结果交回给 AI
if ! (: < /dev/tty) 2>/dev/null; then
  printf '#!/bin/sh\ntouch "%s/.launched"\n' "$R" > "$R/.fake-term"
  W() { SWF_APPROVE_WINDOW= SWF_APPROVAL_MODE=window SWF_APPROVE_OPEN_WAIT=3 SWF_APPROVE_WAIT=30 "$@"; }
  W env SWF_APPROVE_TERMINAL="sh $R/.fake-term" sh swf/bin/approve.sh F003 --bogus > "$R/.ap" 2>&1; RC=$?
  expect_ok "未知参数直接拒绝（退出码 2）" test "$RC" -eq 2
  echo dirty >> "$F3"
  W env SWF_APPROVE_TERMINAL="sh $R/.fake-term" sh swf/bin/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
  expect_ok "功能文件有未提交的改动时直接拒绝" sh -c "test $RC -eq 1 && grep -q '有未提交的改动' '$R/.ap'"
  expect_fail "前置检查不通过时不弹窗口" test -f "$R/.launched"
  git checkout -q -- "$F3"
  W env SWF_APPROVE_TERMINAL="sh $R/.fake-term" sh swf/bin/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
  expect_ok "前置检查通过后才打开窗口" test -f "$R/.launched"
  expect_ok "窗口没能打开、也没有终端时，给出开发者自己运行的命令（退出码 3）" sh -c "test $RC -eq 3 && grep -q 'approve.sh F003 --here' '$R/.ap'"
  # 用 env 代替图形终端：窗口脚本在后台运行、没有终端，窗口里的结论应原样交回
  W env SWF_APPROVE_TERMINAL=env sh swf/bin/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
  expect_ok "窗口里没有完成批准时退出码为 1" test "$RC" -eq 1
  expect_ok "窗口里的结论交回给运行命令的一方" grep -q '批准窗口里检测不到交互式终端' "$R/.ap"
  sleep 1
  expect_fail "窗口结束后不留下临时文件" sh -c "ls .git | grep -q '^swf-approve-'"
  expect_fail "没有批准时不写批准记录" sh -c "git status --porcelain | grep -q approvals"
else
  printf '  跳过：当前有交互式终端，不测批准窗口\n'
fi

# 9.1 前置检查：功能文件只在 main 上、backlog 为“待确认”时确认；变更只在功能分支上确认
sh swf/bin/approve.sh F004 > "$R/.ap" 2>&1; RC=$?
expect_ok "backlog 不是“待确认”时拒绝确认功能文件" sh -c "test $RC -eq 1 && grep -q '不是“待确认”' '$R/.ap'"
sh swf/bin/approve.sh F003 --change > "$R/.ap" 2>&1; RC=$?
expect_ok "在 main 上确认变更被拒" sh -c "test $RC -eq 1 && grep -q '功能分支 feat/F003' '$R/.ap'"
git checkout -q -b feat/F003
sh swf/bin/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
expect_ok "在功能分支上确认功能文件被拒（应改用 --change）" sh -c "test $RC -eq 1 && grep -q -- '--change' '$R/.ap'"
git checkout -q main
sh swf/bin/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
expect_ok "功能分支已存在时拒绝批准功能文件（批准后要从 main 拉出新分支）" sh -c "test $RC -eq 1 && grep -q '已经存在' '$R/.ap'"
git branch -q -D feat/F003

# 10. 对话确认（默认）：先预览待确认内容与版本码，开发者确认后用 --chat 记录；版本码对不上就拒绝
HEAD0=$(git rev-parse HEAD)
# “## 验收标准 ”行尾带空格、任务写成“T1：标题：说明”时仍能正常生成功能文件摘要
sedi 's/^## 验收标准$/## 验收标准 /; s/^- \[ \] T1 导出接口：先写测试再实现/- [ ] T1：导出接口：先写测试再实现/' "$F3" && git add "$F3" && git commit --no-verify -q -m "docs: F003 标题行尾带空格与全角冒号任务" || abort "提交失败"
sh swf/bin/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
expect_ok "“## 验收标准”行尾带空格时预览仍能列出 AC" sh -c "test $RC -eq 0 && grep -q 'AC1 点击导出后下载 xlsx 文件' '$R/.ap'"
expect_ok "预览中的任务写成 T1：标题：说明 时保留标题不被截成只剩 T1" grep -qx '  T1：导出接口' "$R/.ap"
git reset -q --hard "$HEAD0"
sh swf/bin/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
expect_ok "对话确认：预览成功（退出码 0）" test "$RC" -eq 0
expect_ok "预览列出全部 AC 原文" sh -c "grep -q 'AC1 点击导出后下载 xlsx 文件' '$R/.ap' && grep -q 'AC2 没有数据时提示' '$R/.ap'"
expect_ok "预览中的任务只显示到第一个冒号" grep -qx '  T1 导出接口' "$R/.ap"
expect_ok "预览给出版本码与记录命令" sh -c "grep -q '^版本码：' '$R/.ap' && grep -q -- '--chat' '$R/.ap'"
expect_ok "预览不写批准记录、不提交" sh -c "test \"\$(git rev-parse HEAD)\" = '$HEAD0' && test ! -f docs/approvals/F003.md"
CODE=$(sed -n 's/^版本码：//p' "$R/.ap")
sh swf/bin/approve.sh F003 --chat 00000000 "确认" > "$R/.ap" 2>&1; RC=$?
expect_ok "版本码不符时拒绝记录" sh -c "test $RC -eq 1 && grep -q '版本码不符' '$R/.ap' && test ! -f docs/approvals/F003.md"
sh swf/bin/approve.sh F003 --chat "$CODE" > "$R/.ap" 2>&1; RC=$?
expect_ok "--chat 缺少原话时拒绝（退出码 2）" test "$RC" -eq 2
cp .swf.local.md "$R/.local.bak" && printf 'approval: window\n' > .swf.local.md
sh swf/bin/approve.sh F003 --chat "$CODE" "确认" > "$R/.ap" 2>&1; RC=$?
expect_ok "设为窗口批准时不接受 --chat" sh -c "test $RC -eq 2 && test ! -f docs/approvals/F003.md"
SWF_APPROVAL_MODE=chat sh swf/bin/approve.sh F003 --chat "$CODE" "确认" > "$R/.ap" 2>&1; RC=$?
expect_ok "设为窗口批准时，环境变量改成 chat 也不接受 --chat" sh -c "test $RC -eq 2 && test ! -f docs/approvals/F003.md"
cp "$R/.local.bak" .swf.local.md
SWF_APPROVAL_MODE=window sh swf/bin/approve.sh F003 --chat "$CODE" "确认" > "$R/.ap" 2>&1; RC=$?
expect_ok "环境变量可以改成更严的窗口批准" sh -c "test $RC -eq 2 && test ! -f docs/approvals/F003.md"
sh swf/bin/approve.sh F003 --chat "$CODE" "确认 F003 | 没问题" > "$R/.ap" 2>&1; RC=$?
expect_ok "版本码一致时记录批准并单独提交" sh -c "test $RC -eq 0 && git log -1 --format=%s | grep -q '^approve: F003'"
expect_ok "批准记录写明对话确认与原话（| 换成全角）" grep -q '| feature | F003 | .* | 对话确认：确认 F003 ｜ 没问题$' docs/approvals/F003.md
expect_ok "对话确认的记录与当前内容的指纹一致" sh -c "grep -q \"| \$(git show HEAD:$F3 | sh swf/bin/approval-hash.sh feature) |\" docs/approvals/F003.md"
expect_ok "批准功能文件时同一次提交把 backlog 改为开发中" sh -c "git show --name-only --format= HEAD | grep -qx docs/backlog.md && git show HEAD:docs/backlog.md | grep -q '| F003 | 丙 | 开发中 |'"
expect_ok "批准功能文件后已拉出并切到 feat/F003" test "$(git symbolic-ref --short HEAD)" = feat/F003
expect_ok "批准后工作区干净" test -z "$(git status --porcelain)"
git checkout -q main

# 11. approve.sh 在记录批准的同一次提交里完成状态变更：变更标记、合并（含 --record-only 与合并冲突）
prog() { awk -v p="$2" '{ print } /^## 进度$/ { print p }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"; }
REPORT_LINES='- 任务：T1 完成
- 代码审查：第 1 次，没有问题
- 实际验证：第 1 次，全部通过
- 验收报告：已提交，等待开发者确认'
git checkout -q feat/F003
sedi 's/：生成 xlsx$/：用模板生成 xlsx/' "$F3"
printf -- '- 2026-01-02 方案变更：改用模板生成（待确认）\n' >> "$F3"
git add "$F3" && git commit -q -m "docs: F003 登记方案变更" || abort "提交失败"
CODE=$(sh swf/bin/approve.sh F003 --change | sed -n 's/^版本码：//p')
sh swf/bin/approve.sh F003 --change --chat "$CODE" "同意" > "$R/.ap" 2>&1; RC=$?
expect_ok "确认变更：同一次提交里记录批准并把（待确认）改为（已确认）" sh -c "test $RC -eq 0 && git show --name-only --format= HEAD | grep -qx '$F3' && git show HEAD:$F3 | grep -q '改用模板生成（已确认）$'"
expect_fail "确认变更后不再有待确认的项" sh -c "git show HEAD:$F3 | grep -q '（待确认）'"

echo v1 > report.txt && git add report.txt && git commit -q -m "feat: F003 导出" || abort "提交失败"
sedi 's/^- \[ \] T1/- [x] T1/' "$F3" && prog "$F3" "$REPORT_LINES"
git add "$F3" && git commit --no-verify -q -m "docs: F003 报告写空占位" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "验收报告一节只有占位文字时拒绝批准合并" sh -c "test $RC -eq 1 && grep -q '验收报告.*为空' '$R/.ap'"
git reset -q --hard HEAD~1
# 没有初审记录、直接写“免复审”试图绕过初审：拒绝批准合并
sedi 's/^- \[ \] T1/- [x] T1/; s/^（P13 时追加，P12 全通过时同次提交）$/### 第 1 次验收报告/; s/^（实际验证时追加“第 N 次”，不覆盖旧节）$/### 第 1 次验证/' "$F3" && after_line '### 第 1 次验收报告' '- 全部通过' "$F3" && after_line '### 第 1 次验证' '- AC1、AC2 通过' "$F3"
prog "$F3" '- 任务：T1 完成
- 已处理审查：第 1 次，已修复（免复审：只改了注释）
- 实际验证：第 1 次，全部通过
- 验收报告：已提交，等待开发者确认'
git add "$F3" && git commit --no-verify -q -m "docs: F003 试图用免复审跳过初审" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "无初审记录仅写免复审时拒绝批准合并" sh -c "test $RC -eq 1 && grep -q '没有代码审查的记录' '$R/.ap'"
git reset -q --hard HEAD~1
sedi 's/^- \[ \] T1/- [x] T1/; s/^（P13 时追加，P12 全通过时同次提交）$/### 第 1 次验收报告/; s/^（实际验证时追加“第 N 次”，不覆盖旧节）$/### 第 1 次验证/; s/^（代码审查时追加问题表与“AC 核对”表）$/### 第 1 次审查/' "$F3" && after_line '### 第 1 次验收报告' '- 全部通过' "$F3" && after_line '### 第 1 次验证' '- AC1、AC2 通过' "$F3" && after_line '### 第 1 次审查' '没有问题。' "$F3" && prog "$F3" "$REPORT_LINES"
git add "$F3" && git commit -q -m "docs: F003 实际验证与验收报告" || abort "提交失败"
# 批准合并前核对：验收报告之后纯 SWF 升级（含 swf/VERSION 与 .gitignore）放行，单改 swf/ 或升级夹带业务代码被拒
printf '9.9.9\n' > swf/VERSION && printf '# 升级\n' >> .gitignore && git add swf/VERSION .gitignore && git commit -q -m "chore: F003 升级 SWF" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "审查后纯 SWF 升级提交（含 swf/VERSION 与 .gitignore）允许批准合并" sh -c "test $RC -eq 0 && grep -q '^版本码：' '$R/.ap'"
git reset -q --hard HEAD~1
printf '# 擅自改钩子\n' >> swf/hooks/pre-commit && git add swf/hooks/pre-commit && git commit --no-verify -q -m "chore: F003 改钩子" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "审查后未升级 swf/VERSION 却改了 swf/ 时拒绝批准合并" sh -c "test $RC -eq 1 && grep -q '没有审查过' '$R/.ap'"
git reset -q --hard HEAD~1
printf '9.9.9\n' > swf/VERSION && echo mix > report.txt && git add swf/VERSION report.txt && git commit -q -m "chore: F003 升级夹带代码" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "审查后 SWF 升级提交夹带业务代码时拒绝批准合并" sh -c "test $RC -eq 1 && grep -q '没有审查过' '$R/.ap'"
git reset -q --hard HEAD~1
# 批准合并前核对：验收报告之后又改了代码、还有未勾选的任务时拒绝（开发者看到的报告不对应要合并的代码）
echo v2 > report.txt && git add report.txt && git commit -q -m "feat: F003 报告后又改代码" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "最后一次审查之后又改了代码时拒绝批准合并" sh -c "test $RC -eq 1 && grep -q '没有审查过' '$R/.ap'"
git reset -q --hard HEAD~1
after_line '- [x] T1' '- [ ] T2 补日志（覆盖 AC1；验证：单测）' "$F3" && git add "$F3" && git commit -q -m "docs: F003 追加 T2" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "还有未勾选的任务时拒绝批准合并" sh -c "test $RC -eq 1 && grep -q '未勾选的任务：T2' '$R/.ap'"
sedi 's/^## 任务$/## 任务 /' "$F3" && git add "$F3" && git commit -q -m "docs: F003 标题行尾带空格" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "“## 任务”行尾带空格时仍能发现未勾选的任务" sh -c "test $RC -eq 1 && grep -q '未勾选的任务：T2' '$R/.ap'"
git reset -q --hard HEAD~2
printf '```\n- [ ] T9 示例写法\n```\n' > "$R/.blk" && awk -v f="$R/.blk" '{ print } /^- \[x\] T1/ { while ((getline l < f) > 0) print l }' "$F3" > "$F3.tmp" && mv "$F3.tmp" "$F3"
git add "$F3" && git commit -q -m "docs: F003 任务下补示例" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "代码块里的“- [ ] T9”示例不算未勾选的任务" sh -c "test $RC -eq 0 && grep -q '^版本码：' '$R/.ap'"
git reset -q --hard HEAD~1
# 返工之后只登记了免复审、没有代码审查：不能批准合并（返工要整份复审）
awk '/^- 验收报告：/ { print "- 返工：第 1 次，漏做"; print "- 已处理审查：第 2 次，已修复（免复审：只改了注释）" } { print }' "$F3" > "$F3.tmp" && mv "$F3.tmp" "$F3"
git add "$F3" && git commit --no-verify -q -m "docs: F003 返工后只登记免复审" || abort "提交失败"
sh swf/bin/approve.sh F003 --merge > "$R/.ap" 2>&1; RC=$?
expect_ok "返工之后没有代码审查时拒绝批准合并" sh -c "test $RC -eq 1 && grep -q '登记返工之后还没有做过代码审查' '$R/.ap'"
git reset -q --hard HEAD~1
sh swf/bin/approve.sh F001 --record-only > "$R/.ap" 2>&1; RC=$?
expect_ok "--record-only 只用于 --merge（退出码 2）" test "$RC" -eq 2
CODE=$(sh swf/bin/approve.sh F003 --merge --record-only | sed -n 's/^版本码：//p')
sh swf/bin/approve.sh F003 --merge --record-only --chat "$CODE" "通过" > "$R/.ap" 2>&1; RC=$?
expect_ok "--record-only：只记录合并批准，不合并、仍在功能分支" sh -c "test $RC -eq 0 && test \"\$(git symbolic-ref --short HEAD)\" = feat/F003 && git show main:docs/backlog.md | grep -q '| F003 | 丙 | 开发中 |' && grep -q '| merge | F003 |' docs/approvals/F003.md"
CODE=$(sh swf/bin/approve.sh F003 --merge | sed -n 's/^版本码：//p')
sh swf/bin/approve.sh F003 --merge --chat "$CODE" "通过，合并" > "$R/.ap" 2>&1; RC=$?
expect_ok "确认合并：合并到 main、标为已完成、删除功能分支" sh -c "test $RC -eq 0 && test \"\$(git symbolic-ref --short HEAD)\" = main && git show HEAD:docs/backlog.md | grep -q '| F003 | 丙 | 已完成 |' && ! git rev-parse -q --verify refs/heads/feat/F003 >/dev/null"
expect_ok "合并用的是 --no-ff 合并提交" sh -c "git log -1 --format=%P HEAD~1 | grep -q ' '"
expect_ok "合并后工作区干净" test -z "$(git status --porcelain)"

# 合并有冲突：撤销合并、留下批准记录，交给 AI 手动合并；手动合并后照常标为已完成
sedi 's/| F004 | 丁 | 阻塞 |/| F004 | 丁 | 开发中 |/' docs/backlog.md && git add docs/backlog.md && git commit -q -m "docs: F004 恢复" || abort "提交失败"
git checkout -q -b feat/F004
echo feat > conflict.txt && git add conflict.txt && git commit -q --no-verify -m "feat: F004 实现" || abort "提交失败"
sedi 's/^- \[ \] T1/- [x] T1/' "$F4" && prog "$F4" "$REPORT_LINES"
git add "$F4" && git commit -q --no-verify -m "docs: F004 验收报告" || abort "提交失败"
git checkout -q main && echo main > conflict.txt && git add conflict.txt && git commit -q --no-verify -m "chore: main 上的冲突改动" || abort "提交失败"
git checkout -q feat/F004
CODE=$(sh swf/bin/approve.sh F004 --merge | sed -n 's/^版本码：//p')
sh swf/bin/approve.sh F004 --merge --chat "$CODE" "通过，合并" > "$R/.ap" 2>&1; RC=$?
expect_ok "合并有冲突时撤销合并、说明手动步骤，批准记录留在功能分支上" sh -c "test $RC -eq 0 && grep -q '合并有冲突' '$R/.ap' && test -z \"\$(git status --porcelain)\" && git show main:docs/backlog.md | grep -q '| F004 | 丁 | 开发中 |' && git show feat/F004:docs/approvals/F004.md | grep -q '| merge | F004 |'"
expect_ok "合并有冲突后 status 显示已批准合并" st "approval: 已批准合并"
git checkout -q main
git merge -q --no-ff -m "merge: F004" feat/F004 >/dev/null 2>&1
echo feat > conflict.txt && git add conflict.txt && git commit -q --no-edit >/dev/null 2>&1 || abort "解决冲突失败"
sedi 's/| F004 | 丁 | 开发中 |/| F004 | 丁 | 已完成 |/' docs/backlog.md && git add docs/backlog.md
expect_ok "手动解决冲突合并后标为已完成放行" git commit -q -m "docs: F004 已完成"

# 9. 只改 docs/ 的提交不跑项目快速检查（快速检查失败不应让开发者的批准落空，登记记录也不必等构建工具）
printf '#!/bin/sh\necho "quick check failed" >&2\nexit 1\n' > scripts/project-checks.sh
git add scripts/project-checks.sh && git commit -q --no-verify -m "chore: 让快速检查失败" || abort "提交失败"
expect_ok "只提交批准记录时跳过项目快速检查" appr docs/approvals/F001.md merge F001 "$(git rev-parse HEAD)"
echo more >> docs/inputs/req.md && git add docs/inputs/req.md
expect_ok "只改 docs/ 的提交跳过项目快速检查" git commit -q -m "docs: 补充需求"
echo code > app.txt && echo more2 >> docs/inputs/req.md && git add app.txt docs/inputs/req.md
expect_fail "含 docs/ 以外文件的提交仍然运行项目快速检查" git commit -q -m "feat: 新增代码"
git reset -q --hard
finish
