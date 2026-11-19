#!/bin/sh
# 会话启动钩子（Claude Code SessionStart）：在已接入 SWF 的项目里自动运行 swf/status.sh，
# 把结果作为上下文交给 AI，不再依赖 AI 记得“开场先跑 status.sh”。
# 未接入 SWF 的目录不输出任何内容；任何情况下都以退出码 0 结束，绝不阻断会话。

DIR=${CLAUDE_PROJECT_DIR:-$(pwd)}
cd "$DIR" 2>/dev/null || exit 0
TOP=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$TOP" 2>/dev/null || exit 0
[ -f swf/status.sh ] && [ -f AGENTS.md ] || exit 0

printf '[SWF] 本项目使用 SWF 工作流，会话开场已自动运行 sh swf/status.sh，输出如下（本轮无需重复运行）：\n'
sh swf/status.sh 2>&1 | head -n 40
printf '[SWF] 请先完整阅读 AGENTS.md，再按上面的 stage 与 next_skill / next_prompt / next_hint 向开发者汇报当前阶段与下一步；开发者已明确指定其他任务时，优先响应开发者。\n'
exit 0
