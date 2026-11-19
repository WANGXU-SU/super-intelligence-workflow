# Super Intelligence Workflow（SWF）

面向单人或小团队 + AI 串行开发的阶段化工作流：需求梳理 → 技术方案 → 功能清单 → 功能开发闭环（起草、任务、独立审查、实际验证、验收合并）。
流程状态全部落在 Git 仓库的文档里，换会话、换人、换 AI 工具都能无缝接续；关键规则由 Git 钩子强制兜底。

## 仓库结构

| 路径 | 作用 | 是否安装进项目 |
|---|---|---|
| `template/` | 原样复制到项目根目录的内容（`AGENTS.md`、`CLAUDE.md`、`GEMINI.md`、`swf/`） | 是 |
| `skills/` | 6 个按场景合并的标准 SKILL.md（`swf-1-session` … `swf-6-change`，覆盖 P0–P16，见下方清单） | 按 `--tools` 分发 |
| `.claude-plugin/` | Claude Code 插件与插件市场清单 | 否（插件方式安装） |
| `install/` | 安装 / 升级脚本 | 否 |
| `tests/` | 在隔离临时仓库中运行的钩子与 status.sh 测试 | 否 |
| `examples/` | 示例项目 | 否 |

规则只在 `template/swf/` 维护一份；`skills/` 里只写触发条件和“去读哪一节”，不重复规则。

## 兼容方式（四层）

| 层 | 内容 | 适用范围 |
|---|---|---|
| 门禁 | Git 钩子 + `swf/status.sh` | 所有人、所有工具（Git 执行） |
| 规则 | `AGENTS.md`（Claude 经 `CLAUDE.md`、Gemini 经 `GEMINI.md` 转发） | 主流 AI 编码工具 |
| 能力 | `skills/swf-*`（只用 `name`、`description` 标准字段） | 支持 SKILL.md 的工具 |
| 兜底 | `swf/prompts.md` 手动复制提示词 | 任何工具 |

## 安装 / 升级

在 SWF 仓库目录下执行（目标项目须为 Git 仓库或空目录）：

```sh
sh install/install.sh <项目目录> --tools claude,codex
```

Windows PowerShell：

```powershell
powershell -File install/install.ps1 <项目目录> --tools claude
```

可选参数：

- `--tools`：把 Skill 分发到对应工具的项目级目录，可选 `claude`、`codex`、`cursor`、`gemini`、`copilot`（目录去重规则见下方表格）；
- `--with-standards`：生成 `docs/standards/`；
- `--with-ui`：生成 `docs/inputs/ui/{exact,reference}/`；
- `--force`：覆盖已存在且非 SWF 生成的 `AGENTS.md` / `CLAUDE.md` / `GEMINI.md`（覆盖前备份为 `*.swf-bak`）。不加时，含自定义内容的 `CLAUDE.md` / `GEMINI.md` 一律保留，只要其中有一行 `@AGENTS.md` 即可。

升级时重复执行同一命令即可：`swf/` 整包替换，`docs/`、`scripts/project-checks.sh`、`.swf.local.md` 不会被改动。

### 用户级安装 Skill（一次装到全部工具）

```powershell
powershell -File install/install.ps1 --user --link
```

- `--user`：装到用户目录，所有项目可用；不带 `--tools` 时默认全部五个工具，可用 `--tools claude,codex` 限定。
- `--link`（推荐）：把各 Skill 目录链接到本仓库的 `skills/`（Windows 用目录联接，无需管理员权限），**之后修改本仓库即对所有工具生效**，无需重装。代价：本仓库移动或删除后链接失效，重跑一次即可。
- 不加 `--link` 时为复制，并在 `swf-1-session/swf-dist/` 附带发布包；改了仓库须重跑。
- 停用：`powershell -File install/install.ps1 --uninstall --user`，只删除各工具目录中 SWF 自己的 Skill（链接只删链接本身），已接入项目中的文件不动；如配置过会话启动钩子，按提示从 `~/.claude/settings.json` 删除。

各工具读取的 Skill 目录有重叠，安装时只装必要的目录，避免同一工具读到两份：

| 目录（用户级 `~/…` / 项目级） | 读取的工具 | 何时安装 |
|---|---|---|
| `.claude/skills` | Claude Code、Cursor、Copilot CLI | 选了 `claude` |
| `.agents/skills` | Codex、Gemini CLI、Copilot CLI | 选了 `codex` 或 `gemini` |
| `.cursor/skills` | Cursor | 选了 `cursor` 且未选 `claude` |
| `~/.copilot/skills` / `.github/skills` | Copilot CLI | 选了 `copilot` 且未选 `claude`、`codex`、`gemini` |

Gemini CLI 的 Agent Skills 如尚未启用，需在其设置中开启。全选时 Copilot CLI 会读到 `.claude/skills` 与 `.agents/skills` 两处的同名 Skill，它如何处理同名尚未核实；只用 Copilot 时可单独 `--tools copilot`。

**升级已接入的项目**：项目里的 `swf/`、`AGENTS.md` 是提交进项目仓库的副本，不会随本仓库自动变化。本仓库每次改规则都要升版本号（`VERSION`、`template/swf/VERSION`、`.claude-plugin/plugin.json`），项目开场时 `swf-1-session` 检测到版本不同会询问是否升级。

Claude Code 用户也可以用插件市场安装 Skill：`/plugin marketplace add <本仓库的 Git 地址或本地路径>`，再 `/plugin install super-intelligence-workflow@swf`。插件包含完整发布包，`swf-1-session` 可直接自动接入项目。

### 一键体检

在已接入的项目中运行 `sh swf/doctor.sh`（Windows PowerShell：`powershell -NoProfile -File swf/sh.ps1 swf/doctor.sh`），一次检查接入文件、转发文件、提交钩子、换行符、配套文件、`status.sh`、各工具的用户级 Skill 与版本、会话启动钩子，每项给出修复办法；有必须处理的问题时退出码为 1。

### 会话启动钩子（Claude Code，可选）

`skills/swf-1-session/scripts/session-start.sh` 在会话开始时自动运行项目的 `swf/status.sh`，把阶段与下一步作为上下文交给 AI，不再依赖 AI 记得“开场先跑 status.sh”；未接入 SWF 的目录不输出任何内容，也不会阻断会话。

- **插件方式安装**：已随插件的 `hooks/hooks.json` 自动启用。
- **用户级安装**（`--user`）：在 `~/.claude/settings.json` 中加入（路径按实际 Skill 目录调整）：

```json
{
  "hooks": {
    "SessionStart": [
      { "hooks": [ { "type": "command", "command": "sh \"$HOME/.claude/skills/swf-1-session/scripts/session-start.sh\"" } ] }
    ]
  }
}
```

其他工具没有对应机制，仍按 `AGENTS.md` §0 由 AI 开场运行。

本仓库只是普通 Git 仓库，推送到 GitHub、GitLab 还是公司内网 Git 服务由使用者自行决定。

## Skill 清单

按使用场景合并为 6 个 Skill。Skill 名称只能用小写英文，所以序号写进名称（`swf-1` … `swf-6`，按名称排序即按流程顺序），中文名写在描述开头的【】里，命令补全菜单中可见。每个 Skill 先按参数或 `status.sh` 判定本次执行哪个 P 步骤、告知开发者后再执行，一次只执行一个步骤，人工确认点必须停下。

| 序号 | 中文名 | Skill 名称 | 覆盖步骤 | 使用场景 |
|---|---|---|---|---|
| 1 | 会话开场与交接 | `swf-1-session` | P0、P8、P14 | 开场查状态与下一步、换会话接续、结束收尾 |
| 2 | 项目启动 | `swf-2-bootstrap` | P1–P4 | 梳理需求、技术方案、功能清单、确认或修改草稿 |
| 3 | 功能开发 | `swf-3-feature` | P5、P6、P7（含功能文件 P4 要改） | 起草功能文件、确认建分支、执行任务 |
| 4 | 代码审查 | `swf-4-review` | P10、P11 | 独立初审或复审、处理审查、免复审 |
| 5 | 验收交付 | `swf-5-ship` | P12、P13 | 实际验证、验收报告、确认合并 |
| 6 | 变更与异常 | `swf-6-change` | P9、P15、P16 | 解除阻塞、新材料或答复、已完成功能小修复 |

## 开始使用

安装后在项目里让 AI 调用 `swf-1-session`（或直接说“运行 sh swf/status.sh 并告诉我下一步”），按提示推进即可。`swf/status.sh` 末尾的 `next_skill` / `next_prompt` 给出下一步该调用的 Skill 与对应提示词；工具支持选项式提问时（如 Claude Code、Codex、Cursor、Gemini CLI），提问和下一步会以选项弹出，一个弹框一题，点选即可推进，否则以统一格式的文字逐题给出。**Codex 默认模式不能弹框**：提问较多的阶段请切到 Plan 模式，或在 `~/.codex/config.toml` 的 `[features]` 中开启 `default_mode_request_user_input = true`（仍在开发中）；Cursor 提问较多时同样建议用 Plan 模式。

### 自动接入（无需先跑安装脚本）

以用户级（`--user`）或插件方式安装 Skill 后，在任何还没接入 SWF 的项目里调用 `swf-1-session`（其他 5 个 Skill 同样会转交），它会运行 `scripts/bootstrap.sh`：自动定位发布包（`SWF_HOME` > Skill 附带的 `swf-dist/` > 插件或本仓库根目录），复制 `AGENTS.md`、`CLAUDE.md`、`GEMINI.md`、`swf/` 并运行 `swf/init.sh`。新增文件不会自动提交。

以下情况脚本会停止且不改动任何文件，交给开发者决定：已有非 SWF 的 `AGENTS.md`；目标不是 Git 仓库且目录非空；目标是用户主目录、磁盘根目录或 SWF 发布仓库本身；找不到发布包。已有非 SWF 的 `CLAUDE.md` / `GEMINI.md` 时保留原文件并提示补一行 `@AGENTS.md`。已接入但版本不同时只提示，开发者同意后才加 `--upgrade` 升级。流程总览见 `template/swf/README.md`。

## 开发

```sh
sh tests/run.sh
```

改版本时同时修改 `VERSION`、`template/swf/VERSION` 和 `.claude-plugin/plugin.json`，`tests/check-version.sh` 会校验三者一致。

## 许可

MIT
