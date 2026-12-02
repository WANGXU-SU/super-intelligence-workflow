#!/bin/sh
# 开发前文档检查（swf/bin/check-feature.sh）与会话启动脚本测试
. "$(dirname "$0")/../lib.sh"
enter_new_repo

chk() { sh swf/bin/check-feature.sh "$@" > "$R/.chk" 2>&1; }
says() { grep -q "^check: $1" "$R/.chk"; }

printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 导出 | 待确认 | |\n' > docs/backlog.md
FF=docs/features/F001-export.md
good() {
  printf '# F001 导出\n\n## 要做什么\n导出报表；不做打印。\n\n## 验收标准\n- [ ] AC1 选中日期后点导出，得到 xlsx\n- [ ] AC2 无数据时提示“暂无数据”\n\n## 方案\n后端生成。\n\n## 任务\n- [ ] T1 导出接口（覆盖 AC1；验证：单元测试）\n- [ ] T2 冒烟检查（覆盖 AC1、AC2；验证：冒烟测试）\n\n## 进度\n\n## 变更记录\n' > "$FF"
}

expect_fail "缺少功能文件时报错" chk F001
good
expect_ok "规范的功能文件通过检查" chk F001
expect_ok "通过时输出 ok 与验收标准条数" says "ok F001 通过机械检查（共 2 条验收标准）"

good; sedi 's/^## 验收标准$/## 验收标准 /; s/^## 任务$/## 任务 /' "$FF"
chk F001
expect_ok "“## 验收标准”与“## 任务”行尾带空格时仍通过检查" says "ok F001 通过机械检查（共 2 条验收标准）"

good; sedi 's/^- \[ \] AC1/- [X] AC1/; s/^- \[ \] T1/- [X] T1/' "$FF"
chk F001
expect_ok "大写 [X] 勾选的 AC 与任务同样识别" says "ok F001 通过机械检查（共 2 条验收标准）"

good; sedi '/^## 变更记录$/d' "$FF"; printf '\n## 方案补充\n```\n## 变更记录\n```\n' >> "$FF"
chk F001
expect_ok "代码块里的 ## 变更记录 不算必备章节" says "error 缺少章节「## 变更记录」"

good; sedi 's/覆盖 AC1、AC2/覆盖 AC1/' "$FF"
chk F001
expect_ok "AC2 未被任务覆盖时报错" says "error AC2 没有对应的任务"

good; sedi 's/（覆盖 AC1；验证：单元测试）/（覆盖 AC1）/' "$FF"
chk F001
expect_ok "任务未写验证方式时报错" says "error 以下任务没有写明验证方式：T1"

good; sedi 's/覆盖 AC1、AC2/覆盖 AC10、AC2/; s/（覆盖 AC1；/（覆盖 AC12；/' "$FF"
chk F001
expect_ok "AC10 / AC12 不算覆盖 AC1" says "error AC1 没有对应的任务"

# AC 写可观察的行为：版本号、源码文件名、“编写测试”给出 warn（不阻断）
good; chk F001
expect_fail "规范的 AC 不给出 warn" says "warn"
good; sedi 's/选中日期后点导出，得到 xlsx/基于 Axios 1.6.8 在 src\/utils\/request.ts 中封装请求/' "$FF"
chk F001
expect_ok "AC 写了版本号时提醒" says "warn 以下验收标准写了版本号.*AC1"
expect_ok "AC 写了源码文件名时提醒" says "warn 以下验收标准写了源码或配置文件名.*AC1"
expect_ok "AC 里的实现细节只提醒、不阻断" chk F001
good; sedi 's/无数据时提示“暂无数据”/编写自动化测试并全部通过/' "$FF"
chk F001
expect_ok "AC 以“编写测试”为内容时提醒" says "warn 以下验收标准以“编写测试 / 测试通过”为内容.*AC2"
good; sedi 's/选中日期后点导出，得到 xlsx/HTTP 1.1 下点导出得到 report.xlsx/' "$FF"
chk F001
expect_fail "两段的协议版本号与 xlsx 文件名不算实现细节" says "warn"

good; after_line '- [ ] AC2' '- [ ] AC3' "$FF"
chk F001
expect_ok "只写编号的占位条目给出提醒" says "warn 仍有模板占位内容"

good; sedi '/^## 方案$/d' "$FF"
expect_fail "缺少必备章节时报错" chk F001

good; sedi 's/| 待确认 |/| 开发中 |/' docs/backlog.md
chk F001
expect_ok "backlog 状态不是待确认时提醒" says "warn docs/backlog.md 中 F001 的状态"

printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 导出 | 已完成 | 原待确认事项已答复 |\n' > docs/backlog.md
chk F001
expect_ok "备注含“待确认”字样但状态为已完成时仍提醒" says "warn docs/backlog.md 中 F001 的状态"
printf '# 功能清单\n\n状态：已确认\n\n| 编号 | 功能 | 状态 | 备注 |\n|---|---|---|---|\n| F001 | 导出 | 待确认 | |\n' > docs/backlog.md
mkdir -p src
expect_ok "在子目录运行也以仓库根目录为准" sh -c "cd src && sh ../swf/bin/check-feature.sh F001"

# 导出待答复清单：只导出“待答复”，优先项在前
printf '# 待确认事项

状态：已确认

| 编号 | 事项 | 确认必要性与影响范围 | 确认前的临时方案 | 优先 | 答复状态 | 结论 |
|---|---|---|---|---|---|---|
| 1 | 上报协议 | 影响接口 | 按 HTTPS | 否 | 待答复 | |
| 2 | 告警阈值 | 影响预警 | 暂用 50mm | 是 | 待答复 | |
| 3 | 部署位置 | 影响网络 | 内网 | 是 | 已答复 | 内网 |
| 4 | 并发量 |  | 按 100 并发设计 | 否 | 待答复 | |
' > docs/open-questions.md
sh swf/bin/export-questions.sh > "$R/.exp" 2>&1
EXP=$(ls docs/exports/open-questions-*.md 2>/dev/null | head -n 1)
expect_ok "导出待答复清单到 docs/exports/" test -n "$EXP"
expect_ok "导出共 3 项、优先 1 项" grep -q '共 3 项，其中优先 1 项' "$EXP"
expect_ok "优先项排在第一" grep -q '^## 1\. 告警阈值（优先）' "$EXP"
expect_fail "已答复事项不导出" grep -q '部署位置' "$EXP"
expect_ok "某列为空时后面的列不错位" grep -qx -- '- 我方临时方案：按 100 并发设计' "$EXP"
expect_fail "临时方案不会被当成确认必要性" grep -q '为什么需要确认：按 100 并发设计' "$EXP"
expect_ok "在子目录运行也以仓库根目录为准" sh -c "cd src && sh ../swf/bin/export-questions.sh - | grep -q '告警阈值'"

# 会话启动脚本：已接入 SWF 时输出状态，未接入时不输出
SS="$ROOT/skills/swf-1-session/scripts/session-start.sh"
expect_ok "会话启动脚本在 SWF 项目中输出阶段" sh -c "CLAUDE_PROJECT_DIR='$R' sh '$SS' | grep -q '^stage: '"
mkdir -p "$R/../swf-plain-$$" && (cd "$R/../swf-plain-$$" && git init -q -b main)
expect_ok "会话启动脚本在未接入的项目中不输出" test -z "$(CLAUDE_PROJECT_DIR="$R/../swf-plain-$$" sh "$SS")"
rm -rf "$R/../swf-plain-$$"
finish
