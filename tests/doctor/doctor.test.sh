#!/bin/sh
# 一键体检（swf/doctor.sh）与 guide 拆分后的结构检查
. "$(dirname "$0")/../lib.sh"
enter_new_repo

doc() { sh swf/doctor.sh > "$R/.doc" 2>&1; }
says() { grep -q "^doctor: $1" "$R/.doc"; }

expect_ok "健康项目体检通过" doc
expect_ok "version.sh 输出项目版本" sh -c "sh swf/version.sh | grep -q '项目（swf/VERSION）：$(cat "$ROOT/VERSION")'"
expect_ok "version.sh 输出结论" sh -c "sh swf/version.sh | grep -q '^结论：'"
expect_fail "健康项目没有 error" says "error"
expect_ok "体检汇报 status 进度" says "ok    status.sh 正常：阶段 A"

git config --unset core.hooksPath
expect_fail "钩子未启用时体检失败" doc
expect_ok "钩子未启用时给出修复办法" says "error 提交钩子未启用"
git config core.hooksPath swf/hooks

printf 'x\r\n' >> scripts/project-checks.sh
doc
expect_ok "脚本含 CRLF 时报错" says "error 以下脚本含 Windows 换行符"
git checkout -q -- scripts/project-checks.sh

printf '# 我的说明\n' > GEMINI.md
doc
expect_ok "转发文件缺 @AGENTS.md 时提醒" says "warn  GEMINI.md 未转发 AGENTS.md"

# guide 拆分：索引列出的文件都存在，仓库内不再有指向旧 guide.md 章节的引用
for f in stages feature templates hooks confirm routing; do
  expect_ok "guide/$f.md 存在且被索引引用" sh -c "test -f swf/guide/$f.md && grep -q 'guide/$f.md' swf/guide.md"
done
expect_fail "仓库内没有残留的 guide.md §x 引用" sh -c "grep -rnE 'guide\.md\`? ?§|[^/]guide §' '$ROOT/template' '$ROOT/skills' '$ROOT/README.md'"
finish
