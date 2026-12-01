---
name: swf-1-session
description: 【1 会话开始与交接】SWF 工作流：新会话开始时查看进度与下一步、按下一步接着做（“继续”）、换会话或换工具后接续开发某个功能、会话结束或上下文将满时收尾交接；项目还没接入 SWF 时自动接入。开发者问“现在到哪了”“下一步做什么”“现在是什么版本”，或说“继续”“下一步”“接着来”“接着做 Fxxx”“今天先到这”时使用。
---

# 1 会话开始与交接（swf-1-session）

对应 `swf/prompts/` 中的 P0、P8、P14。

## 开始前（含自动接入）

1. 以下三种情况运行本 Skill 目录下的接入脚本 `sh <本 Skill 目录>/scripts/onboard.sh`：项目根目录（Git 仓库根；不是 Git 仓库时为当前目录）缺少 `AGENTS.md` 或 `swf/`；本会话第一次调用 SWF 的 Skill（已接入的项目由它检查要不要升级，已是最新版时它只输出 `present`）；开发者问版本或要升级。同一会话里之后再说“继续”不必重跑。Windows PowerShell 找不到 `sh` 时，改用 `powershell -NoProfile -File <本 Skill 目录>/scripts/sh.ps1 <本 Skill 目录>/scripts/onboard.sh`；不要用 `bash`，它可能指向 WSL。脚本会找到 SWF 发布包，复制 `AGENTS.md`、`.claude/CLAUDE.md`、`.gemini/settings.json`、`swf/` 并运行 `swf/bin/init.sh`。按输出中以 `onboard:` 开头的行处理：
   - `installed <版本>`：告诉开发者“已自动接入 SWF（版本 x）”和生成了哪些文件，再弹一个框：提交（推荐）/ 我先看看。选提交时只提交这次生成的文件（`git add AGENTS.md .claude/CLAUDE.md .gemini/settings.json swf docs scripts .gitignore .gitattributes`，`init.sh` 新生成了 `.claude/settings.json` 时一并加上，提交说明 `chore: 初始化工作流与项目目录`）；开发者选择之前不提交。
   - `present`：已接入，继续。
   - `version-mismatch <项目版本> <发布包版本>`：发布包比项目新。把随后的 `change` 行整理成 3–5 条“升级后有什么不同”告诉开发者，再弹一个框：
     - `upgrade-kind patch` 且 `branch main`：**升级并提交（推荐）** / 暂不升级。选升级时加 `--upgrade` 重跑脚本，成功后只提交 SWF 自己的文件（`git add swf AGENTS.md .claude/CLAUDE.md .gemini/settings.json .gitattributes .gitignore`，`init.sh` 新生成了 `.claude/settings.json` 时一并加上；有 `removed <文件>` 行时，根目录的旧转发文件已被删掉，用 `git add -u -- <文件>` 一并提交这次删除，提交说明 `chore: 升级 SWF 至 <版本>`），不夹带其他改动；
     - `upgrade-kind minor` 或 `major`：同样推荐升级，并提醒开发者留意行为上的变化；
     - 当前不在 `main`：推荐“暂不升级，回到 main 后再升”，免得升级提交混进功能分支。

     不升级也可以照常继续。随后的 `backfill` 行是新版本新增、项目在已走过的阶段需要补做的步骤：升级提交后逐条告诉开发者（写明属于哪个版本、要做什么、是否适用于本项目），弹框“现在补做（推荐）/ 以后再说”；补做时按对应的指南执行，一次一项，不适用的说明理由后跳过。
     有进行中的功能分支（`feat/Fxxx`）时，提醒开发者：该分支上的 `swf/`、`AGENTS.md` 和提交钩子仍是旧版本，回到该分支后先执行 `git merge main`（提交 `merge: Fxxx 合并 main`）再继续。
   - `source-older <项目版本> <发布包版本>`：Skill 附带的发布包比项目旧。告诉开发者在 SWF 仓库重新运行 `install --user` 更新 Skill，然后照常继续；**不要**加 `--upgrade`（会被拒绝，以免降级）。
   - `removed <文件>`：0.13.1 起各工具的转发文件放在自己的目录里（`.claude/CLAUDE.md`、`.gemini/settings.json`），根目录没改过的旧 `CLAUDE.md` / `GEMINI.md` 已删掉；告诉开发者一句即可。
   - `warn <说明>`：原样转告开发者。
   - `blocked <原因>` 或 `failed <说明>`：停止，原样转告原因，请开发者处理；已接入的项目可再运行 `sh swf/bin/doctor.sh`，按它的修复建议处理。**不要绕过**：不要手动复制文件，也不要改用 `--force`。唯一的例外是“找不到 SWF 发布包”：Skill 是用 `npx skills add` 这类只复制 `skills/` 的方式装的，弹框问开发者“下载发布包到 ~/.swf（推荐）/ 我自己处理”，同意后运行原因里给出的 `git clone` 命令，再重跑接入脚本。
2. 本会话还没读过 `AGENTS.md` 时，先完整读一遍（工具已通过 `.claude/CLAUDE.md` 或 `.gemini/settings.json` 把它自动加载进上下文时不要再读）。然后按 `AGENTS.md` §0「Skill 的执行方式」执行：重新运行 `sh swf/bin/status.sh` 取得当前状态（会话开始时的 `[SWF]` 输出只用于第一次判断），说明本次执行的 Px 与依据，按 `swf/prompts/Px.md` 执行，做完一步接着做下一步，只在确认节点停下。

## 选择子步骤

| 子步骤 | 对应 | 何时选 |
|---|---|---|
| 查看进度 | P0 | 默认：没有参数，或开发者问现在到哪了、下一步做什么 |
| 查看版本 | — | 开发者问版本、是否需要升级：运行 `sh swf/bin/version.sh`，把输出原样转告；结论要求升级或更新 Skill 时，按其中的提示给出下一步 |
| 继续 | 转交 `next_skill` | 开发者说“继续”“下一步”“接着来”，且没有指定其他任务；但有功能“开发中”、本会话还没核对过基线时，先做 P8 接续再转交 |
| 接续 | P8 | 开发者指定了要接续的功能编号；或 `status.sh` 显示有功能“开发中”，且本会话还没核对过基线 |
| 收尾 | P14 | 开发者表示要结束、上下文将满，或同一问题反复纠正仍未达到预期 |

**“继续”的做法**：上一轮以提问结束、开发者还没回答时（如审阅中的提问、需求提问、新增依赖），“继续”不算回答，也不是“进入下一步”：重问那道题，不按推荐项执行（`AGENTS.md` §3）。其余情况，“继续”就是要做下一步：用一行说明 `summary` 和将要执行的 `next_skill` / `next_prompt`，**直接调用该 Skill 执行这一步**，不再弹框确认，也不需要开发者再输入 Skill 名或提示词；工具不支持 Skill 时，按 `swf/prompts/Px.md` 执行。`next_skill` 为 `-`（如全部功能已完成）时只汇报状态；`next_skill` 就是本 Skill 时（初始化、接续核对），在本 Skill 内直接执行。

## 必须停下

- 查看进度：只汇报阶段、依据和推荐的下一步，不做任何改动（阶段 A 的初始化除外，按 P0 执行）。
- 接续：汇报上次的进展、已排除的尝试、下一步计划和基线验证结果；基线验证通过、与交接一致时直接按计划继续，不通过或对不上时停下请开发者决定。
- 收尾：快速验证不通过时，撤回未提交的改动之前必须征得开发者同意。

## 参数

可选：`继续`、`接续 Fxxx`、`收尾`、`版本`；不带参数时为查看进度。
