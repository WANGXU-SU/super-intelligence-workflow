# Super Intelligence Workflow（SWF）

给“单人或小团队 + AI”用的阶段化开发流程：先梳理需求、确定技术方案、拆出功能清单，再一个功能一个功能地完成“起草 → 开发 → 代码审查 → 实际验证 → 验收合并”。

- **不怕换会话**：流程的状态都记在项目 Git 仓库的文档里，换会话、换人、换 AI 工具都能接着做。
- **规则有保障**：关键规则由 Git 钩子强制检查，不全靠 AI 自觉。
- **开发者只做决定**：需要确认的地方由 AI 逐题询问，每题附推荐答案；修改文件、提交代码都由 AI 完成。
- **多种工具通用**：Claude Code、Codex、Cursor、Gemini CLI、Copilot CLI 都能用；不支持 Skill 的工具可以复制提示词使用。

流程的详细说明与图解见 [template/swf/README.md](template/swf/README.md)；想直观看一个功能怎么走、每一步谁做什么，用浏览器打开 [template/swf/flow.html](template/swf/flow.html)（从空文件夹到第一个功能合并回 main 的分步动画，点击或滚动鼠标切换步骤，悬停文件查看用途；只在本仓库里，不放进接入的项目）。

## 快速开始

1. **安装（每个工具一次）**：在你用的 AI 工具里装 SWF 插件，例如 Claude Code：

   ```
   /plugin marketplace add WANGXU-SU/super-intelligence-workflow
   /plugin install super-intelligence-workflow@swf
   ```

   Codex、Copilot CLI、Cursor、Grok、Gemini CLI、Qwen Code 等十几种工具的命令见下面的[安装](#安装)；没有插件机制的工具也有通用方式。
2. **在项目里开始**：在项目目录中打开 AI 工具，输入 `/swf-1-session`（或直接说“查看进度”）。项目还没接入 SWF 时，它会自动接入（复制规则文件并初始化），然后告诉你当前进度和下一步。
3. **往下推进**：之后说“继续”，或按 AI 给出的选项点选即可。功能批准后，AI 会一路执行任务、审查、验证，做到验收报告，中途只在需要你决定的地方停下。

## Skill 清单

按使用场景分成 6 个 Skill。Skill 名只能用小写英文，所以把序号写进名字（按名字排序就是流程顺序），中文名写在描述开头的【】里，命令补全菜单中可以看到。每个 Skill 先根据参数或 `status.sh` 判断这次要执行哪个 P 步骤，告诉开发者后再执行；做完一个步骤，不需要开发者确认就接着做下一步，遇到确认节点（需要你回答、审阅、批准或决定的地方）一定停下。

| 序号 | 中文名 | Skill 名 | 对应步骤 | 使用场景 |
|---|---|---|---|---|
| 1 | 会话开始与交接 | `swf-1-session` | P0、P8、P14 | 查看进度与下一步、“继续”往下做、换会话后接续、结束时收尾；项目未接入时自动接入 |
| 2 | 项目规划 | `swf-2-plan` | P1–P4 | 梳理需求、技术方案、功能清单，带开发者审阅、确认或修改草稿 |
| 3 | 功能开发 | `swf-3-feature` | P5、P6、P7（含功能文件的 P4 修改） | 起草功能文件、确认并建分支、执行开发任务 |
| 4 | 代码审查 | `swf-4-review` | P10、P11 | 独立初审或复审、处理审查结论、免复审 |
| 5 | 验收交付 | `swf-5-deliver` | P12、P13 | 实际验证、验收报告、确认合并 |
| 6 | 变更与异常 | `swf-6-change` | P9、P15、P16、P17 | 登记新材料或答复、导出待答复清单、解除阻塞、已完成功能的小修复、复查与返工 |

> 0.4.0 起 `swf-2-bootstrap` 改名为 `swf-2-plan`，`swf-5-ship` 改名为 `swf-5-deliver`。重新运行一次安装脚本即可，旧名字的 Skill 会被自动清理。

## 安装

### 用插件装（推荐）

在你用的 AI 工具里运行对应的命令，6 个 Skill 一起装好，以后由工具负责更新。只装一种：同一个工具既装插件又用脚本装，会读到两份 Skill。用好几个工具时，每个工具各装一次。

| 工具 | 安装命令 | 更新 |
|---|---|---|
| Claude Code | `/plugin marketplace add WANGXU-SU/super-intelligence-workflow`<br>`/plugin install super-intelligence-workflow@swf` | `claude plugin update super-intelligence-workflow@swf`，或在 `/plugin` 里打开这个市场的自动更新 |
| Codex | `codex plugin marketplace add WANGXU-SU/super-intelligence-workflow`<br>`codex plugin add super-intelligence-workflow@swf` | 在 `/plugins` 里更新 |
| GitHub Copilot CLI | `copilot plugin marketplace add WANGXU-SU/super-intelligence-workflow`<br>`copilot plugin install super-intelligence-workflow@swf` | `copilot plugin update super-intelligence-workflow` |
| Cursor | 在 Agent 对话里 `/add-plugin`，或在插件设置里从 GitHub 仓库导入 `https://github.com/WANGXU-SU/super-intelligence-workflow` | 插件设置里更新 |
| Grok Build | `grok plugin marketplace add WANGXU-SU/super-intelligence-workflow`<br>`grok plugin install super-intelligence-workflow --trust` | `grok plugin update super-intelligence-workflow` |
| Gemini CLI | `gemini extensions install https://github.com/WANGXU-SU/super-intelligence-workflow` | `gemini extensions update super-intelligence-workflow` |
| Qwen Code | `qwen extensions install WANGXU-SU/super-intelligence-workflow` | `qwen extensions update super-intelligence-workflow` |
| Antigravity CLI | `agy plugin install https://github.com/WANGXU-SU/super-intelligence-workflow` | 重新运行安装命令 |
| Devin CLI | `devin plugins install WANGXU-SU/super-intelligence-workflow` | `devin plugins update super-intelligence-workflow` |
| Factory Droid | `droid plugin marketplace add https://github.com/WANGXU-SU/super-intelligence-workflow`<br>`droid plugin install super-intelligence-workflow@swf` | 插件管理里更新 |
| Kimi Code | 在对话里 `/plugins install https://github.com/WANGXU-SU/super-intelligence-workflow` | 插件管理里更新 |

插件会把整个仓库装下来，里面有完整的发布包，`swf-1-session` 第一次在项目里用时能直接接入。Claude Code 的插件还自带会话启动钩子。

这些命令按各工具官方文档和 [obra/superpowers](https://github.com/obra/superpowers) 的做法整理，还没有逐个工具实际装过。哪个工具装不上，请提 issue，并先改用下面的通用方式。

### 其他工具：通用方式

没有插件机制的工具（OpenCode、Cline、Roo Code、Kilo Code、Kiro、Amp、Windsurf、Pi、Goose 等），任选一种：

- **[`npx skills`](https://github.com/vercel-labs/skills)**（要 Node.js 22.20 以上）：`npx skills add WANGXU-SU/super-intelligence-workflow -g -a <工具名>`，例如 `-a opencode`、`-a cline`；省略 `-a` 时会让你选。Amp 也可以用它自带的 `amp skill add WANGXU-SU/super-intelligence-workflow --global`。
  这两种方式只复制 `skills/`，不带发布包。第一次在项目里接入时，AI 会提示下载发布包到 `~/.swf`（`git clone --depth 1 https://github.com/WANGXU-SU/super-intelligence-workflow.git ~/.swf`），你同意后它再继续。
- **克隆仓库后用脚本装到 `~/.agents/skills`**：OpenCode、Roo Code、Kilo Code、Kiro、Amp、Qwen Code、Gemini CLI、Codex 都会读这个目录。

  ```powershell
  git clone https://github.com/WANGXU-SU/super-intelligence-workflow.git D:\tools\super-intelligence-workflow
  ```
  ```powershell
  powershell -File D:\tools\super-intelligence-workflow\install\install.ps1 --user --tools codex
  ```

  macOS / Linux 用 `sh install/install.sh --user --tools codex`。`--tools codex` 的效果就是装到 `~/.agents/skills`。

### 开发 SWF 本身：链接安装

修改本仓库、想马上在各个工具里试时，用链接模式，改完不用发版、不用重装：

```powershell
powershell -File install/install.ps1 --user --link
```

- `--user`：装到用户目录，所有项目都能用。不带 `--tools` 时在终端中选择工具（可以选全部）；也可以直接指定，如 `--tools all` 或 `--tools claude,codex`。
- `--link`：把各 Skill 目录链接到本仓库的 `skills/`（Windows 用目录联接，不需要管理员权限），之后修改本仓库对所有工具立即生效。代价是本仓库移动或删除后链接会失效，重新运行一次安装即可。
- 不加 `--link` 时为复制，并在 `swf-1-session/swf-dist/` 中附带一份发布包；修改本仓库后需要重新安装。
- 停用：`powershell -File install/install.ps1 --uninstall --user`。只删除各工具目录中 SWF 自己的 Skill（链接只删链接本身），已接入项目中的文件不动；配置过会话启动钩子的，按提示从 `~/.claude/settings.json` 中删除。
- 同时装了插件的工具，先卸载插件，否则会读到两份。

脚本按工具决定装到哪个目录，各工具读取的目录有重叠，只装必要的：

| 目录（用户级 `~/…`，项目级相同的相对路径） | 读取它的工具 | 什么时候安装 |
|---|---|---|
| `.claude/skills` | Claude Code、Cursor、Copilot CLI | 选了 `claude` |
| `.agents/skills` | Codex、Gemini CLI、Copilot CLI | 选了 `codex` 或 `gemini` |
| `.cursor/skills` | Cursor | 选了 `cursor`，且没选 `claude` |
| `~/.copilot/skills`（项目级为 `.github/skills`） | Copilot CLI | 选了 `copilot`，且没选 `claude`、`codex`、`gemini` |

### 只给某个项目装

在本仓库目录下运行（目标目录须是 Git 仓库或空目录）：

```powershell
powershell -File install/install.ps1 <项目目录>
```

macOS / Linux 用 `sh install/install.sh <项目目录>`。可选参数：

- `--tools`：同时把 Skill 装到项目内各工具的目录（已经装过插件或用户级 Skill 时不需要，否则同一工具会读到两份）；
- `--forward claude`、`--forward gemini`、`--forward none`：只为在用的工具生成转发文件（不加时两个都生成）；没选的工具已有的转发文件不会删；
- `--force`：覆盖已存在、但不是 SWF 生成的 `AGENTS.md` / `.claude/CLAUDE.md` / `.gemini/settings.json`（覆盖前备份为 `*.swf-bak`），以及替换不是 SWF 生成的 `swf/` 目录（先改名备份为 `swf.swf-bak/`）。不加时，`.claude/CLAUDE.md` 里有一行 `@../AGENTS.md`、`.gemini/settings.json` 里加载了 `AGENTS.md` 的，一律保留。
- 0.13.1 之前转发文件放在根目录（`CLAUDE.md`、`GEMINI.md`）。升级时没改过的会被删掉，换成上面的新位置；改过的保留不动，其中根目录 `CLAUDE.md` 已有 `@AGENTS.md` 时不再生成 `.claude/CLAUDE.md`，免得加载两遍。

升级时重复运行同一条命令：`swf/` 整体替换，`docs/`、`scripts/project-checks.sh`、`.swf.local.md` 不会被改动。

以下情况安装脚本会停止，不改动任何文件：目标目录不是 Git 仓库且不为空；目标是用户主目录、磁盘根目录或 SWF 发布仓库本身；已有 `swf/` 但不是 SWF 生成的（缺少 `swf/VERSION`，或者 `swf/bin/status.sh` 与旧版的 `swf/status.sh` 都没有），且没加 `--force`，或加了 `--force` 但 `swf.swf-bak` 已存在。

## 自动接入与升级

装好 Skill 后，在还没接入 SWF 的项目中调用任意一个 SWF Skill，都会先运行 `swf-1-session/scripts/onboard.sh` 自动接入：找到发布包（顺序为 `SWF_HOME` 环境变量 → Skill 附带的 `swf-dist/` → 插件或本仓库根目录 → `~/.swf`），复制 `AGENTS.md`、`swf/`，只为当前用的 AI 工具生成转发文件（Claude Code 生成 `.claude/CLAUDE.md`，Gemini CLI 生成 `.gemini/settings.json`；Codex、Cursor、Copilot 直接读 `AGENTS.md`，不生成；判断不出时两个都生成，用不到的可以删掉；升级时只更新项目里已有的转发文件，删掉的不会再生成），再运行 `swf/bin/init.sh`。给人看的 `swf/README.md` 和 `swf/flow.html` 只在本仓库里，不放进项目。接入后 AI 会列出生成的文件，请你选择“提交”或“我先看看”，你选择之前不会提交。

以下情况脚本会停止，不改动任何文件，交给开发者决定：已有不是 SWF 的 `AGENTS.md`；目标目录不是 Git 仓库且不为空；目标是用户主目录、磁盘根目录或 SWF 发布仓库本身；找不到发布包。已有不是 SWF 的 `.claude/CLAUDE.md` / `.gemini/settings.json` 时保留原文件，并提示怎样让它加载 `AGENTS.md`。

**已有项目接入**：做到一半或已经上线的项目也能接入，流程和新项目一样，只是范围按接下来要做的事来定：

- 梳理需求、技术方案、功能清单三步照常走，但只针对接下来要做的事（一次改动、剩下没做的功能，或优化某块老代码）。已经做完的部分不整理，也不写现有功能说明，AI 需要了解现状时直接读代码。
- 技术方案沿用现有技术栈，只记代码看不出来的东西：启动和验证命令、编码规范、不能随便动的接口和表、测试层级、生产环境权限。
- 测试默认只要求单元测试；集成测试、冒烟测试（可以对着测试环境跑）按项目条件选，自动化覆盖不到的验收标准由你在合并前试用时验证。生产环境默认不让 AI 操作，最多允许查询和新增，删改数据、改表结构一律禁止。
- 改老代码前先补测试，把现有行为固定下来；用例失败时到 `main` 上重跑，分清是原有问题还是这次改坏的；代码检查只拦新增的问题。

**升级已接入的项目**：项目里的 `swf/`、`AGENTS.md` 是提交进项目仓库的副本，不会随本仓库自动变化。本仓库每次修改规则都会升版本号；项目里调用 `swf-1-session` 时，它发现版本落后会列出“升级后有什么不同”，并推荐“升级并提交”（只提交 SWF 自己的文件）。

## 常用脚本

在已接入的项目中运行（在子目录中运行也以项目根目录为准）。Windows PowerShell 找不到 `sh` 时，改用 `powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/<脚本名>`；不要用 `bash`，它可能指向 WSL。

| 命令 | 作用 |
|---|---|
| `sh swf/bin/status.sh` | 查看阶段、下一步和一行进度（只读） |
| `sh swf/bin/doctor.sh` | 一键体检：接入文件、转发文件、`main` 分支、提交钩子、换行符、配套文件、各工具的 Skill 与版本、会话启动钩子，逐项给出修复办法；有必须处理的问题时退出码为 1 |
| `sh swf/bin/approve.sh …` | 记录四类关键确认（核心文档、功能文件、待确认的变更、试用后合并）的批准，附内容指纹：默认对话确认，AI 先运行它生成待确认内容的摘要给你看，你在对话里确认后再记下你的原话，并在同一次提交里完成对应的状态变更（功能文件批准后拉出功能分支，合并批准后合并回 `main`）；也可以在 `.swf.local.md` 设成窗口批准（更严格）。提交钩子只认它写下的批准记录（`swf/guide/confirm.md` §9.5） |
| `sh swf/bin/version.sh` | 快速查看版本：项目版本、各工具 Skill 附带的发布包版本、是否需要升级；项目落后时列出升级后的变化 |
| `sh swf/bin/check-feature.sh Fxxx` | 功能文件写完后的开发前文档检查（只读） |
| `sh swf/bin/guide.sh 9.5` | 只输出按需参考手册中的一节（只读），不必读完整个文件 |
| `sh swf/bin/export-questions.sh` | 把“待答复”的事项导出成可直接发给需求方的清单 |
| `sh swf/bin/init.sh` | 初始化或补齐项目文件、启用钩子（可重复运行）；没有 `.claude/settings.json` 时生成一份，禁止 Claude Code 用编辑工具修改 `docs/approvals/` |

## 会话启动钩子（可选）

`skills/swf-1-session/scripts/session-start.sh` 在会话开始时自动运行项目的 `swf/bin/status.sh`，把阶段、下一步和进度作为上下文交给 AI，不必再依赖 AI 记得先运行它。没有接入 SWF 的目录不输出任何内容，也不会阻断会话。

- **Claude Code 用插件安装**：已通过插件的 `hooks/hooks.json` 自动启用。
- **Claude Code 用脚本安装**：在 `~/.claude/settings.json` 中加入下面的配置（路径按实际的 Skill 目录调整）：

```json
{
  "hooks": {
    "SessionStart": [
      { "hooks": [ { "type": "command", "command": "sh \"$HOME/.claude/skills/swf-1-session/scripts/session-start.sh\"" } ] }
    ]
  }
}
```

其他工具不依赖这个钩子：AI 按 `AGENTS.md` §0 在会话开始时自己运行 `status.sh`，效果一样。

## 在不同工具中提问

工具支持选项式提问时（Claude Code、Codex、Cursor、Gemini CLI 等），提问和选择下一步都以弹框出现，一个弹框一题，点选即可；不支持时，AI 用编号的文字选项逐题提问，回复数字编号即可。

- **Codex 的默认模式不能弹框**：提问较多的阶段请切到 Plan 模式，或在 `~/.codex/config.toml` 的 `[features]` 中设置 `default_mode_request_user_input = true`（这个开关仍在开发中）。
- **Cursor** 提问较多时也建议用 Plan 模式。

**权限与沙箱**（实测会碰到，不是 SWF 规则的问题）：

- **Claude Code 自动模式**：AI 运行 `sh swf/bin/approve.sh Fxxx --merge`（合并前的确认摘要）或提交验收报告时，可能被权限检查当成“绕过监督”拦下。被拦时 AI 会停下说明，不会绕过；你在权限提示里放行，或自己在终端运行这条命令即可。
- **Codex 在 Windows 上**：沙箱不允许写 `.git`，接入时启用钩子、之后的每次提交都会失败。需要你按 Codex 的说明调整沙箱设置后再用 SWF。

## 仓库结构

| 路径 | 作用 | 是否装进项目 |
|---|---|---|
| `template/` | 复制到项目根目录的内容：`AGENTS.md`、在用工具的转发文件（`.claude/CLAUDE.md` 或 `.gemini/settings.json`）、`swf/`（不含给人看的 `README.md`、`flow.html`） | 是 |
| `skills/` | 6 个 Skill（`swf-1-session` … `swf-6-change`），只写触发条件和“该读哪一节”，不重复规则 | 按安装方式分发 |
| `.claude-plugin/`、`.codex-plugin/`、`.cursor-plugin/`、`.grok-plugin/`、`.agents/plugins/`、`.antigravity-plugin/`、`.devin-plugin/`、`.kimi-plugin/`、`gemini-extension.json` | 各工具的插件与市场清单 | 否（插件方式使用） |
| `hooks/` | 插件的会话启动钩子（Claude Code 格式） | 否（插件方式使用） |
| `install/` | 安装、升级与停用脚本 | 否 |
| `scripts/` | 维护脚本，如 `bump-version.sh` 升版本号 | 否 |
| `tests/` | 在隔离的临时仓库中运行的测试 | 否 |
| `examples/` | 示例项目（待补） | 否 |

规则只在 `template/swf/` 中维护一份。本仓库是普通的 Git 仓库，推送到 GitHub、GitLab 还是公司内网的 Git 服务，由使用者决定。

## 开发

```sh
sh tests/run.sh --changed       # 只跑和改动有关的测试（和 HEAD 比，含未提交、未跟踪的文件）
sh tests/run.sh --changed main  # 比较起点改为 main，即功能分支上的全部改动
sh tests/run.sh                 # 全部测试，各测试文件并行运行
sh tests/run.sh approval status # 只跑文件名含这些关键字的测试
SWF_TEST_LIST_ONLY=1 sh tests/run.sh --changed  # 只列出会跑哪些测试，不运行
SWF_TEST_SERIAL=1 sh tests/run.sh               # 逐个串行运行（排查问题时）
```

平时用 `--changed`，发版前再跑全部。`--changed` 按 `tests/run.sh` 里的对应表选测试：只改了页面、草稿、插件清单时只做版本检查；改了规则文档或 Skill 说明时跑 install、doctor 两个测试（约 40 秒，全部测试约 4 分钟）；改了某个脚本时跑用到它的测试；改了安装脚本、`init.sh` 或测试公共文件，或者遇到表里没有的脚本时，跑全部。新增脚本或测试时，记得在对应表里补一行。改了流程（谁在哪一步出手、哪里停下）时，同步改 `template/swf/flow.html` 里的步骤说明。

每次修改都要升版本号：运行 `sh scripts/bump-version.sh x.y.z`，它同时修改 `VERSION`、`template/swf/VERSION` 和各工具插件清单里的版本号，并用 `tests/check-version.sh` 校验一致；再在 `CHANGELOG.md` 中新增一节。插件方式安装的用户从 GitHub 的 main 分支拉取，改动推送到 main 后他们才能更新到。

**规则要能退场**：

- 因试用事故新增或收紧的规则，在 CHANGELOG 中写明触发它的模型与工具（不知道就写“未记录”）和退场条件，例如“换用 X 连续做完 N 个功能都没有再出现，就降为指引”。
- 加规则之前，先查是不是缺了合法的出路或前置条件（`template/swf/guide/hooks.md` §8）。
- 同一条规则只在一处写全，其他地方引用它的章节号：常驻规则写在 `AGENTS.md`，细则写在 `swf/guide/`，Skill 只写触发条件、子步骤和“必须停下”。
- 每次发版前，过一遍已经到了退场条件的规则；项目验收复盘（P13）里反馈的“可以删的 SWF 规则”也在这时处理。

## 许可

MIT
