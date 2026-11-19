# 本地个人工作流能力配置（只读模板源）
#
# 运行 `sh swf/init.sh` 时会自动在仓库根目录生成 `.swf.local.md`（如尚不存在）。
# `.swf.local.md` 已写入 .gitignore，仅对本机生效，不会提交到共享仓库。
# 请勿修改 `swf/` 目录内的本模板文件，保持 `swf/` 为纯通用只读资产包。

subagent: auto          # auto（AI 先自检工具列表，支持则用、不支持静默回退）| on | off
review_mode: auto       # auto（支持只读子代理则直接派发，否则单次回复给出二选一）| subagent | new_session
test_runner: auto       # auto（支持子代理则隔离跑测试，否则主会话安静模式运行）| subagent | inline_quiet
worktree: off           # off（默认单目录操作）| on（并行审查或插队 P16 热修时使用 git worktree）
ask_ui: auto            # auto（工具有选项式提问能力则提问与下一步用点选（一题一弹），否则文字编号选项）| off（一律文字）
