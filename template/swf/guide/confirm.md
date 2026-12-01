# swf/guide/confirm.md — 工具弹框差异与批准记录细则

> 低频按需参考（索引见 `swf/guide/README.md`）。仅需某节时用 `sh swf/bin/guide.sh 9.4` 或 `9.5` 读取。

## 9. 人工确认与批准细则

### 9.4 选项式提问的工具差异与调用失败处理

- **能力与模式限制**：各工具结构化提问名不同（Claude Code `AskUserQuestion`、Codex `request_user_input`、Cursor `AskQuestion`、Gemini/Copilot CLI `ask_user`），以当前工具列表为准，**禁试调不存在工具**。Codex `request_user_input` 与 Cursor `AskQuestion` 主要在 Plan 模式下可用（Codex 可配 `~/.codex/config.toml` `[features] default_mode_request_user_input = true`，提问较多阶段可提醒切 Plan 模式）；非交互模式（如 `-p`）不可用。
- **使用边界**：
  - 短问题（选择下一步、是否提交）可弹窗，每次仅放 1 题；选择下一步首项放 `status.sh` 推荐步并写明 Skill 与操作。
  - **长内容禁弹窗**：审阅条目、完整方案表、长汇总一律分条放正文，末尾用编号文字选项结束本轮。
  - **防正文被弹窗吞掉**：部分工具调用弹窗时会隐藏同轮正文，正文无内容时**禁写“如上”“见上方”**。
  - 确认类选项须写明状态变更、操作与修改入口，且点选不能跳过 `AGENTS.md` §2 第 5 条停下情形。
- **无弹窗 / `ask_ui: off` / 调用失败**：工具报错、被取消或返回空答案时，**同轮改用编号文字选项重发**，本会话不再调用该工具。**未拿到明确答复不算同意，禁按推荐执行**。

### 9.5 关键确认的批准记录（`swf/bin/approve.sh`）

四类关键确认须经 `approve.sh` 写入 `docs/approvals/`（附内容指纹）并在同次提交改状态，由 `.swf.local.md` 的 `approval` 控制（默认 `chat`）。PowerShell 用 `powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/approve.sh …`（支持中文参数）。

| 确认类型 | 预览命令（记录加 `--chat <版本码> "<原话>"`） | 分支 | 记录时脚本同次提交做什么 |
|---|---|---|---|
| 核心文档 | `sh swf/bin/approve.sh docs/open-questions.md`（project/backlog 同） | `main` | 状态改 `已确认` |
| 功能文件（P6） | `sh swf/bin/approve.sh Fxxx` | `main` | backlog 改 `开发中` 并拉出切到 `feat/Fxxx`（分支已存在则拒） |
| 待确认变更 | `sh swf/bin/approve.sh Fxxx --change` | `feat/Fxxx` | 变更记录 `（待确认）` 改 `（已确认）` |
| 合并（P13） | `sh swf/bin/approve.sh Fxxx --merge`（验收报告同条回复即预览；有未勾任务/待确认变更/方案不符/审后改代码则拒） | `feat/Fxxx` | 记批准后切 `main`、`merge --no-ff`、backlog 改 `已完成` 并删分支；有冲突则撤销合并仅留批准记录；分支保护加 `--record-only` 只记批准 |

- **对话确认（`approval: chat`，默认）**：① 跑预览命令，摘要与版本码（指纹前 8 位）**原样**贴正文并结束本轮 ② 获明确确认后跑 `--chat <版本码> "<原话>"`（展示后改过内容版本码作废，须重跑重给看；含糊催促或提意见禁跑） ③ 开发者主动说“确认”时，上一条已看过同版本摘要直接记录，否则先预览。
- **窗口批准（`approval: window`，可临时加 `--window`）**：AI 跑不带 `--chat` 的命令弹出独立终端窗口（`--chat` 会被拒），回复只说“已弹出批准窗口，请在窗口里确认”（超时设 10 分钟，脚本最多等 590 秒 `SWF_APPROVE_WAIT`，超时退出码 4 时窗口仍有效，等确认后跑 `status.sh` 核对 `approval:`）。无图形界面/后台终端弹不出时退出码 3，提示改对话确认或请开发者自行运行 `… --here`；自定义终端用 `SWF_APPROVE_TERMINAL`。
- **通用约束**：只批准**已提交**版本（有未提交改动会拒）；记录写 `docs/approvals/Fxxx.md` 或 `docs.md`（`approve:` 提交，只含 `docs/` 不跑 `project-checks.sh`，提交失败自动撤回）。功能文件指纹覆盖“要做什么 / 验收标准 / 方案”三节；AI 禁编辑 `docs/approvals/`（`init.sh` 已为 Claude Code 生成 `.claude/settings.json` 的 `permissions.deny`）。
