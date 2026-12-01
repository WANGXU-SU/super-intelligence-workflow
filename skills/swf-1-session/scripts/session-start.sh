#!/bin/sh
# 会话启动钩子（Claude Code SessionStart）：在已接入 SWF 的项目里自动运行 swf/bin/status.sh，
# 把结果作为上下文交给 AI，不必再依赖 AI 记得在会话开始时运行 status.sh。
# 未接入 SWF 的目录不输出任何内容；任何情况下都以退出码 0 结束，绝不阻断会话。

DIR=${CLAUDE_PROJECT_DIR:-$(pwd)}
cd "$DIR" 2>/dev/null || exit 0
TOP=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$TOP" 2>/dev/null || exit 0
[ -f AGENTS.md ] || exit 0
# 0.13.0 起脚本在 swf/bin/；还没升级的项目仍是 swf/status.sh，两种都认
if [ -f swf/bin/status.sh ]; then ST=swf/bin/status.sh
elif [ -f swf/status.sh ]; then ST=swf/status.sh
else exit 0
fi

printf '[SWF] 本项目使用 SWF 工作流，会话开始时已自动运行 sh %s，输出如下（本轮无需重复运行）：\n' "$ST"
sh "$ST" 2>&1 | head -n 40
printf '[SWF] 还没读过 AGENTS.md 时先完整阅读（.claude/CLAUDE.md 等已把它加载进上下文时不必再读），把上面的 summary 一行告诉开发者，再按 stage 与 next_skill / next_prompt / next_hint 说明下一步（要执行时只读 next_prompt_file 这一份提示词）；开发者已明确指定其他任务时，先做开发者指定的。
'
exit 0
