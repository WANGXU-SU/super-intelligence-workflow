# 更新记录

## 0.1.0（未发布）

- 从 small-watershed-ews 项目抽离通用工作流，资产包目录定名为 `swf/`。
- 新增 6 个按场景合并的跨工具 Skill（`swf-1-session` … `swf-6-change`，覆盖 P0–P16，带序号，描述开头附中文名，人工确认点强制停下）。
- Claude Code 插件名为 `super-intelligence-workflow`，避免与 Skill 前缀重复。
- 新增安装 / 升级脚本 `install/install.sh` 与 Windows 包装 `install/install.ps1`。
- `status.sh` 新增 `swf_version` 输出。
- 新增钩子与 status.sh 的隔离仓库测试（不绑定任何代码托管平台）。
- `swf-1-session` 新增自动接入脚本 `scripts/bootstrap.sh`：项目缺少 `AGENTS.md` 或 `swf/` 时自动复制并初始化，不安全的情况停止交给开发者；其他 5 个 Skill 的前置检查改为转交该脚本。
- `install.sh` 新增 `--user`：用户级安装 Skill 并附带发布包。
- 修正插件市场清单中的插件名为 `super-intelligence-workflow`，与安装命令一致。
- 修正 `install.ps1`：改为纯 ASCII，避免 Windows PowerShell 5.1 按 GBK 读取时解析失败；`sh.exe` 改为从 `git.exe` 所在目录向上查找，兼容 Git 位于 `mingw64/bin` 下的情况。
- 常驻规则接入 Skill：`AGENTS.md` §0 路由表改为“下一步（Skill / 提示词）”，新增 P 编号与 Skill 对照；回复末尾的“下一步”写明 Skill 名与 P 编号。
- `status.sh` 新增 `next_skill` / `next_prompt` / `next_hint`，阶段 A–E（含“开发中”细分路由）的下一步由脚本算出；钩子未启用时优先提示初始化。
- 打包提问与下一步支持点选：`AGENTS.md` §3 新增“打包提问”“下一步”两行，有选项式提问能力的工具（Claude Code、Codex、Cursor、Gemini CLI、Copilot CLI 等）弹出选项，否则用统一格式的文字；打包提问上限由每轮 5 题改为 4 题；`.swf.local.md` 新增 `ask_ui: auto | off`。
- 6 个 Skill、`prompts.md` P0 与 `init.sh` 生成的 `docs/inputs/README.md` 统一为“Skill 名（P 编号）”的说法。
