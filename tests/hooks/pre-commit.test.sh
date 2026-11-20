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

mkdir -p spike && echo x > spike/a.txt && git add -f spike/a.txt
expect_fail "提交 spike/ 被拒" git commit -q -m "chore: F001 spike"
finish
