#!/bin/sh
# 开发者批准（swf/approve.sh）与提交钩子的确认权检查（AGENTS.md §1）
. "$(dirname "$0")/../lib.sh"
enter_new_repo

H() { git show "HEAD:$2" | sh swf/approval-hash.sh "$1"; }
# 模拟 approve.sh 写出的一行批准记录并提交：appr <记录文件> <类型> <对象> <指纹或提交>
appr() {
  mkdir -p docs/approvals
  [ -f "$1" ] || printf '# 批准记录\n\n' > "$1"
  printf -- '- 2026-01-01 10:00 | %s | %s | %s | tester | 测试\n' "$2" "$3" "$4" >> "$1"
  git add "$1" && git commit -q -m "approve: $3 $2" >/dev/null 2>&1
}
st() { sh swf/status.sh | grep -qx "$1"; }

# 1. 窗口批准不弹窗口时，approve.sh 必须在交互式终端里运行（测试环境没有终端时才能验证这一点）
if ! (: < /dev/tty) 2>/dev/null; then
  sh swf/approve.sh F001 --window > "$R/.ap" 2>&1 < /dev/null; RC=$?
  expect_ok "没有交互式终端时 approve.sh 拒绝运行（退出码 3）" test "$RC" -eq 3
  expect_ok "拒绝时说明必须由开发者运行" grep -q '必须由开发者在自己的终端里运行' "$R/.ap"
else
  printf '  跳过：当前有交互式终端，不测 approve.sh 的拒绝路径\n'
fi

# 2. 内容指纹：勾选、任务、进度、状态行不影响；AC 与方案的改动会改变指纹
FF=docs/features/F001-a.md
mkdir -p docs/features
feature() { printf '# F001 甲\n\n## 要做什么\n导出\n\n## 验收标准\n- [%s] AC1 导出 xlsx\n\n## 方案\n%s\n\n## 任务\n- [ ] T1 实现（覆盖 AC1；验证：单测）\n%s\n## 进度\n%s\n## 变更记录\n%s\n' "$1" "$2" "$3" "$4" "$5" > "$FF"; }
feature ' ' '后端生成' '' '' ''
A=$(sh swf/approval-hash.sh feature < "$FF")
feature 'x' '后端生成' '- [ ] T2 补充（覆盖 AC1；验证：单测）' '- 任务：T1 完成' ''
expect_ok "勾选 AC、增加任务与进度不改变功能文件指纹" test "$A" = "$(sh swf/approval-hash.sh feature < "$FF")"
feature ' ' '前端生成' '' '' ''
expect_fail "方案改动会改变功能文件指纹" test "$A" = "$(sh swf/approval-hash.sh feature < "$FF")"
printf '# 技术方案\n\n状态：草稿\n\nJava\n' > "$R/.d1"; printf '# 技术方案\r\n\r\n状态：已确认\r\n\r\nJava\r\n' > "$R/.d2"
expect_ok "状态行与换行符不影响文档指纹" test "$(sh swf/approval-hash.sh doc < "$R/.d1")" = "$(sh swf/approval-hash.sh doc < "$R/.d2")"

# 3. 核心文档：草稿改为已确认要有对当前内容的批准
echo req > docs/inputs/req.md && git add docs/inputs/req.md && git commit -q -m "docs: 登记需求材料" || abort "提交失败"
printf '# 待确认事项\n\n状态：草稿\n\n1. 部署位置\n' > docs/open-questions.md && git add docs/open-questions.md && git commit -q -m "docs: oq" || abort "提交失败"
expect_ok "草稿时 status 提示开发者在终端运行 approve" sh -c "sh swf/status.sh | grep -q 'approve.sh docs/open-questions.md'"
printf '# 技术方案\n\n状态：草稿\n\n后端 Java\n' > docs/project.md && git add docs/project.md && git commit -q -m "docs: project 草稿" || abort "提交失败"
sed -i 's/状态：草稿/状态：已确认/' docs/project.md && git add docs/project.md
expect_fail "没有批准就把核心文档改为已确认被拒" git commit -q -m "docs: 确认 project"
git checkout -q -- docs/project.md 2>/dev/null; git reset -q --hard
appr docs/approvals/docs.md doc docs/project.md "$(H doc docs/project.md)" || abort "批准记录提交失败"
sed -i 's/状态：草稿/状态：已确认/' docs/project.md && git add docs/project.md
expect_ok "批准当前内容后改为已确认放行" git commit -q -m "docs: 确认 project"

appr docs/approvals/docs.md doc docs/open-questions.md "$(H doc docs/open-questions.md)" || abort "批准记录提交失败"
expect_ok "批准后 status 提示把状态改为已确认" st "approval: 已批准"
printf '# 待确认事项\n\n状态：已确认\n\n1. 部署位置：内网\n' > docs/open-questions.md && git add docs/open-questions.md
expect_fail "批准之后内容又改过，改为已确认被拒" git commit -q -m "docs: 确认 oq"
git reset -q --hard
sed -i 's/状态：草稿/状态：已确认/' docs/open-questions.md && git add docs/open-questions.md
expect_ok "按批准的内容改为已确认放行" git commit -q -m "docs: 确认 oq"

# 4. 批准记录只追加、格式由 approve.sh 决定
sed -i 's/tester/someone/' docs/approvals/docs.md && git add docs/approvals/docs.md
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
sed -i 's/| 待确认 |/| 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "没有批准功能文件就改为开发中被拒" git commit -q -m "docs: F001 开发中"
git reset -q --hard
appr docs/approvals/F001.md feature F001 "$(H feature "$FF")" || abort "批准记录提交失败"
expect_ok "批准后 status 显示 approval: 已批准" st "approval: 已批准"
feature ' ' '前端生成' '' '' '' && git add "$FF" && git commit -q -m "docs: F001 改方案" || abort "提交失败"
expect_ok "批准后又改了功能文件，status 显示批准后又有改动" st "approval: 批准后又有改动"
sed -i 's/| 待确认 |/| 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "批准后功能文件又改过，改为开发中被拒" git commit -q -m "docs: F001 开发中"
git reset -q --hard
appr docs/approvals/F001.md feature F001 "$(H feature "$FF")" || abort "批准记录提交失败"
sed -i 's/| 待确认 |/| 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_ok "重新批准后改为开发中放行" git commit -q -m "docs: F001 开发中"

# 6. 功能分支：批准过的“要做什么 / 验收标准 / 方案”改动要有待确认的变更记录；改为已确认之前要先批准变更
git checkout -q -b feat/F001
feature ' ' '前端生成，改用模板' '' '' ''
git add "$FF"
expect_fail "改了批准过的方案却没有待确认的变更记录被拒" git commit -q -m "docs: F001 改方案"
feature ' ' '前端生成，改用模板' '' '' '- 2026-01-02 方案变更：改用模板（待确认）'
git add "$FF"
expect_ok "改方案并登记待确认放行" git commit -q -m "docs: F001 改方案并登记"
expect_ok "有待确认的变更时 status 提示 approve --change" sh -c "sh swf/status.sh | grep -q 'approve.sh F001 --change'"
feature ' ' '前端生成，改用模板' '' '' '- 2026-01-02 方案变更：改用模板（已确认）'
git add "$FF"
expect_fail "没有批准变更就改为已确认被拒" git commit -q -m "docs: F001 已确认"
git reset -q --hard
appr docs/approvals/F001.md change F001 "$(H feature "$FF")" || abort "批准记录提交失败"
expect_ok "批准变更后 status 提示把待确认改为已确认" st "approval: 已批准"
feature ' ' '前端生成，改用模板' '' '' '- 2026-01-02 方案变更：改用模板（已确认）'
git add "$FF"
expect_ok "批准变更后改为已确认放行" git commit -q -m "docs: F001 已确认"

# 6.1 只涉及任务的变更（不计入指纹，指纹与旧批准相同）：同样要先批准，靠批准与功能文件提交的先后判断
T2='- [ ] T2 补导出日志（覆盖 AC1；验证：单测）'
CHG1='- 2026-01-02 方案变更：改用模板（已确认）'
feature ' ' '前端生成，改用模板' "$T2" '' "$(printf '%s\n%s' "$CHG1" '- 2026-01-03 方案变更：增加 T2（待确认）')"
git add "$FF" && git commit -q -m "docs: F001 登记增加 T2" || abort "提交失败"
expect_fail "只改任务的变更没批准时 status 不显示已批准" st "approval: 已批准"
feature ' ' '前端生成，改用模板' "$T2" '' "$(printf '%s\n%s' "$CHG1" '- 2026-01-03 方案变更：增加 T2（已确认）')"
git add "$FF"
expect_fail "只改任务的变更没批准就改为已确认被拒" git commit -q -m "docs: F001 已确认 T2"
git reset -q --hard
appr docs/approvals/F001.md change F001 "$(H feature "$FF")" || abort "批准记录提交失败"
expect_ok "批准只改任务的变更后 status 显示已批准" st "approval: 已批准"
feature ' ' '前端生成，改用模板' "$T2" '' "$(printf '%s\n%s' "$CHG1" '- 2026-01-03 方案变更：增加 T2（已确认）')"
git add "$FF"
expect_ok "批准只改任务的变更后改为已确认放行" git commit -q -m "docs: F001 已确认 T2"
CHG="$(printf '%s\n%s' "$CHG1" '- 2026-01-03 方案变更：增加 T2（已确认）')"

# 7. 已完成：要有合并批准，且合并进来的正是批准的提交
feature ' ' '前端生成，改用模板' "$T2" '- 验收报告：已提交，等待开发者确认' "$CHG"
sed -i 's/^- \[ \] T\([0-9]\)/- [x] T\1/' "$FF"
git add "$FF" && git commit -q -m "docs: F001 验收报告" || abort "提交失败"
expect_ok "验收报告后 status 提示 approve --merge" sh -c "sh swf/status.sh | grep -q 'approve.sh F001 --merge'"
appr docs/approvals/F001.md merge F001 "$(git rev-parse HEAD)" || abort "批准记录提交失败"
expect_ok "批准合并后 status 显示已批准合并" st "approval: 已批准合并"
git checkout -q main
git merge -q --no-ff -m "merge: F001" feat/F001 >/dev/null 2>&1 || abort "合并失败"
sed -i 's/| 开发中 |/| 已完成 |/' docs/backlog.md && git add docs/backlog.md
expect_ok "合并了批准的提交后标为已完成放行" git commit -q -m "docs: F001 已完成"

# 没有合并批准、或批准之后又改了代码
printf '| F002 | 乙 | 开发中 | |\n' >> docs/backlog.md && git add docs/backlog.md && git commit --no-verify -q -m "docs: F002 开发中" || abort "提交失败"
git checkout -q -b feat/F002
echo v1 > app.txt && git add app.txt && git commit -q -m "feat: F002 v1" || abort "提交失败"
git checkout -q main && git merge -q --no-ff -m "merge: F002" feat/F002 >/dev/null 2>&1 || abort "合并失败"
sed -i 's/| F002 | 乙 | 开发中 |/| F002 | 乙 | 已完成 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "没有合并批准就标为已完成被拒" git commit -q -m "docs: F002 已完成"
git reset -q --hard
git checkout -q feat/F002
V1=$(git rev-parse HEAD)
echo v2 > app.txt && git add app.txt && git commit -q -m "feat: F002 v2" || abort "提交失败"
appr docs/approvals/F002.md merge F002 "$V1" || abort "批准记录提交失败"
git checkout -q main && git merge -q --no-ff -m "merge: F002 again" feat/F002 >/dev/null 2>&1 || abort "合并失败"
sed -i 's/| F002 | 乙 | 开发中 |/| F002 | 乙 | 已完成 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "批准合并之后又改了代码，标为已完成被拒" git commit -q -m "docs: F002 已完成"
git reset -q --hard

# 7.1 阻塞恢复：阻塞前从没批准过的功能，不能借阻塞直接改为开发中；批准过的照常恢复
F4=docs/features/F004-d.md
sed -i 's/| F002 | 乙 | 开发中 |/| F002 | 乙 | 阻塞 |/' docs/backlog.md
printf '| F004 | 丁 | 阻塞 | |\n' >> docs/backlog.md
printf '# F004 丁\n\n## 要做什么\n导入\n\n## 验收标准\n- [ ] AC1 导入 xlsx\n\n## 方案\n后端解析\n\n## 任务\n- [ ] T1 实现（覆盖 AC1；验证：单测）\n\n## 进度\n\n## 变更记录\n' > "$F4"
git add -A && git commit --no-verify -q -m "docs: F002、F004 阻塞" || abort "提交失败"
sed -i 's/| F004 | 丁 | 阻塞 |/| F004 | 丁 | 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_fail "阻塞前没批准过的功能直接改为开发中被拒" git commit -q -m "docs: F004 恢复"
git reset -q --hard
appr docs/approvals/F004.md feature F004 "$(H feature "$F4")" || abort "批准记录提交失败"
sed -i 's/| F004 | 丁 | 阻塞 |/| F004 | 丁 | 开发中 |/' docs/backlog.md && git add docs/backlog.md
expect_ok "批准过的功能从阻塞恢复为开发中放行" git commit -q -m "docs: F004 恢复"

# 对话确认与窗口批准用的功能 F003：在 main 上、backlog 为“待确认”（与 F004 同时进行中，只为测试，跳过钩子）
F3=docs/features/F003-c.md
printf '# F003 丙\n\n## 要做什么\n需求来源：第 5 章。导出报表。\n\n## 验收标准\n- [ ] AC1 点击导出后下载 xlsx 文件\n- [ ] AC2 没有数据时提示“暂无数据”\n\n## 方案\n- **导出接口**（ReportController）：生成 xlsx\n\n## 任务\n- [ ] T1 导出接口：先写测试再实现（覆盖 AC1、AC2；验证：单测）\n\n## 进度\n\n## 变更记录\n' > "$F3"
printf '| F003 | 丙 | 待确认 | |\n' >> docs/backlog.md
git add -A && git commit -q --no-verify -m "docs: F003 待确认" || abort "提交失败"

# 8. 窗口批准（approval: window）：AI 运行 approve.sh 时先做前置检查，再弹出独立窗口由开发者作答，结果交回给 AI
if ! (: < /dev/tty) 2>/dev/null; then
  printf '#!/bin/sh\ntouch "%s/.launched"\n' "$R" > "$R/.fake-term"
  W() { SWF_APPROVE_WINDOW= SWF_APPROVAL_MODE=window SWF_APPROVE_OPEN_WAIT=3 SWF_APPROVE_WAIT=30 "$@"; }
  W env SWF_APPROVE_TERMINAL="sh $R/.fake-term" sh swf/approve.sh F003 --bogus > "$R/.ap" 2>&1; RC=$?
  expect_ok "未知参数直接拒绝（退出码 2）" test "$RC" -eq 2
  echo dirty >> "$F3"
  W env SWF_APPROVE_TERMINAL="sh $R/.fake-term" sh swf/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
  expect_ok "功能文件有未提交的改动时直接拒绝" sh -c "test $RC -eq 1 && grep -q '有未提交的改动' '$R/.ap'"
  expect_fail "前置检查不通过时不弹窗口" test -f "$R/.launched"
  git checkout -q -- "$F3"
  W env SWF_APPROVE_TERMINAL="sh $R/.fake-term" sh swf/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
  expect_ok "前置检查通过后才打开窗口" test -f "$R/.launched"
  expect_ok "窗口没能打开、也没有终端时，给出开发者自己运行的命令（退出码 3）" sh -c "test $RC -eq 3 && grep -q 'approve.sh F003 --here' '$R/.ap'"
  # 用 env 代替图形终端：窗口脚本在后台运行、没有终端，窗口里的结论应原样交回
  W env SWF_APPROVE_TERMINAL=env sh swf/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
  expect_ok "窗口里没有完成批准时退出码为 1" test "$RC" -eq 1
  expect_ok "窗口里的结论交回给运行命令的一方" grep -q '批准窗口里检测不到交互式终端' "$R/.ap"
  sleep 1
  expect_fail "窗口结束后不留下临时文件" sh -c "ls .git | grep -q '^swf-approve-'"
  expect_fail "没有批准时不写批准记录" sh -c "git status --porcelain | grep -q approvals"
else
  printf '  跳过：当前有交互式终端，不测批准窗口\n'
fi

# 9.1 前置检查：功能文件只在 main 上、backlog 为“待确认”时确认；变更只在功能分支上确认
sh swf/approve.sh F004 > "$R/.ap" 2>&1; RC=$?
expect_ok "backlog 不是“待确认”时拒绝确认功能文件" sh -c "test $RC -eq 1 && grep -q '不是“待确认”' '$R/.ap'"
sh swf/approve.sh F003 --change > "$R/.ap" 2>&1; RC=$?
expect_ok "在 main 上确认变更被拒" sh -c "test $RC -eq 1 && grep -q '功能分支 feat/F003' '$R/.ap'"
git checkout -q -b feat/F003
sh swf/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
expect_ok "在功能分支上确认功能文件被拒（应改用 --change）" sh -c "test $RC -eq 1 && grep -q -- '--change' '$R/.ap'"
git checkout -q main && git branch -q -D feat/F003

# 10. 对话确认（默认）：先预览待确认内容与版本码，开发者确认后用 --chat 记录；版本码对不上就拒绝
HEAD0=$(git rev-parse HEAD)
sh swf/approve.sh F003 > "$R/.ap" 2>&1; RC=$?
expect_ok "对话确认：预览成功（退出码 0）" test "$RC" -eq 0
expect_ok "预览列出全部 AC 原文" sh -c "grep -q 'AC1 点击导出后下载 xlsx 文件' '$R/.ap' && grep -q 'AC2 没有数据时提示' '$R/.ap'"
expect_ok "预览中的任务只显示到第一个冒号" grep -qx '  T1 导出接口' "$R/.ap"
expect_ok "预览给出版本码与记录命令" sh -c "grep -q '^版本码：' '$R/.ap' && grep -q -- '--chat' '$R/.ap'"
expect_ok "预览不写批准记录、不提交" sh -c "test \"\$(git rev-parse HEAD)\" = '$HEAD0' && test ! -f docs/approvals/F003.md"
CODE=$(sed -n 's/^版本码：//p' "$R/.ap")
sh swf/approve.sh F003 --chat 00000000 "确认" > "$R/.ap" 2>&1; RC=$?
expect_ok "版本码不符时拒绝记录" sh -c "test $RC -eq 1 && grep -q '版本码不符' '$R/.ap' && test ! -f docs/approvals/F003.md"
sh swf/approve.sh F003 --chat "$CODE" > "$R/.ap" 2>&1; RC=$?
expect_ok "--chat 缺少原话时拒绝（退出码 2）" test "$RC" -eq 2
cp .swf.local.md "$R/.local.bak" && printf 'approval: window\n' > .swf.local.md
sh swf/approve.sh F003 --chat "$CODE" "确认" > "$R/.ap" 2>&1; RC=$?
cp "$R/.local.bak" .swf.local.md
expect_ok "设为窗口批准时不接受 --chat" sh -c "test $RC -eq 2 && test ! -f docs/approvals/F003.md"
sh swf/approve.sh F003 --chat "$CODE" "确认 F003 | 没问题" > "$R/.ap" 2>&1; RC=$?
expect_ok "版本码一致时记录批准并单独提交" sh -c "test $RC -eq 0 && git log -1 --format=%s | grep -q '^approve: F003'"
expect_ok "批准记录写明对话确认与原话（| 换成全角）" grep -q '| feature | F003 | .* | 对话确认：确认 F003 ｜ 没问题$' docs/approvals/F003.md
expect_ok "对话确认的记录与当前内容的指纹一致" sh -c "grep -q \"| \$(git show HEAD:$F3 | sh swf/approval-hash.sh feature) |\" docs/approvals/F003.md"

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
