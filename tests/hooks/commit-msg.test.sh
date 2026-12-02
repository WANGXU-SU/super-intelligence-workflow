#!/bin/sh
. "$(dirname "$0")/../lib.sh"
enter_new_repo && git checkout -q -b feat/F001

echo a > a.txt && git add a.txt
expect_fail "feat/F001 上首行缺少 F001 被拒" git commit -q -m "feat: 新增功能"
expect_fail "首行以 Merge 开头但非合并提交被拒" git commit -q -m "Merge 伪装"
expect_fail "首行是 F0012 这类更长的编号被拒" git commit -q -m "feat: F0012 其他功能"
expect_fail "首行是 F001a 这类编号后接字母的被拒" git commit -q -m "feat: F001a 其他功能"
expect_ok "首行包含 F001 放行" git commit -q -m "feat(x): F001 新增功能"

echo c > c.txt && git add c.txt
expect_ok "编号紧跟中文或标点也放行" git commit -q -m "feat(x)：F001新增导出"

git checkout -q main && git checkout -q -b feat/F1
echo d > d.txt && git add d.txt
expect_fail "feat/F1 上写 F12 被拒" git commit -q -m "feat: F12 其他功能"
expect_ok "feat/F1 上写 F1 放行" git commit -q -m "feat: F1 新增功能"

git checkout -q main && echo b > b.txt && git add b.txt
expect_ok "main 上不校验功能编号" git commit -q -m "docs: 普通提交"
finish
