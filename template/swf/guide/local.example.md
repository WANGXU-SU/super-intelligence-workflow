# 个人配置模板（只读）
#
# 运行 `sh swf/bin/init.sh` 时，如果仓库根目录还没有 `.swf.local.md`，会按本模板生成一份。
# `.swf.local.md` 已加入 .gitignore，只对本机生效，不会提交到共享仓库。
# 请改 `.swf.local.md`，不要改本模板：`swf/` 中的文件升级时会被整体覆盖。

subagent: auto          # auto：默认，工具有子代理能力就用 | on | off：不派子代理（部分工具的自定义代理按高倍率扣额时可关闭）
review_mode: auto       # auto：默认，能派子代理就派只读子代理审查，否则在当前会话直接审查，都不询问 | same_session：总在当前会话 | new_session：附上提示词请你另开会话审查
test_runner: auto       # auto：subagent 开启且工具支持时派子代理运行测试，否则在主会话用安静参数运行 | subagent | inline_quiet
task_executor: inline   # inline：默认，主会话连续执行 P7 任务 | subagent：支持子代理时按单个任务派干净子代理执行（适合复杂功能防长循环上下文膨胀）
worktree: off           # off：默认在同一目录操作 | on：并行审查或插入 P16 小修复时用 git worktree 另开目录
approval: chat          # chat：在对话中确认，AI 先给你看待确认内容的摘要，再记下你的原话与内容指纹 | window：弹出独立窗口由你按 y（更严格；AI 工具的后台终端可能弹不出窗口）
ask_ui: auto            # auto：工具支持弹框时用点选方式（每次一题），否则用编号的文字选项 | off：一律用文字

## 本机环境
（阶段 C 按技术方案核对本机工具后，经开发者审阅写入；运行构建、测试命令时按这里执行。没有核对过时保持为空。）

| 工具 | 方案要求 | 本机情况（路径、版本） | 生效的配置与存储位置 | 结论 |
|---|---|---|---|---|
