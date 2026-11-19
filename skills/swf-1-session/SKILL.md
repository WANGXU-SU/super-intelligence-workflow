---
name: swf-1-session
description: 【1 会话开场与交接】SWF 工作流：新会话开场查看当前阶段与下一步、换会话或换工具后接续开发某个功能、会话结束或上下文将满时收尾交接。用户问“现在到哪了”“下一步做什么”，说“继续”“下一步”“接着来”“接着做 Fxxx”“今天先到这”时使用。
---

# 1 会话开场与交接（swf-1-session）

覆盖 `swf/prompts.md` 的 P0、P8、P14。

## 前置检查（含自动接入）

1. 项目根目录（Git 仓库根；不是 Git 仓库时为当前目录）缺少 `AGENTS.md` 或 `swf/` 时，运行本 Skill 目录下的接入脚本：`sh <本 Skill 目录>/scripts/bootstrap.sh`（Windows PowerShell 找不到 `sh` 时改用 `powershell -NoProfile -File <本 Skill 目录>/scripts/sh.ps1 <本 Skill 目录>/scripts/bootstrap.sh`；不要用 `bash`，它可能是 WSL）。脚本自动定位 SWF 发布包，复制 `AGENTS.md`、`CLAUDE.md`、`GEMINI.md`、`swf/` 并运行 `swf/init.sh`。按输出中 `bootstrap:` 开头的行处理：
   - `installed`：告诉开发者“已自动接入 SWF（版本 x）”及生成的文件；新增文件**不自动提交**，提醒开发者审阅后提交。
   - `present`：已接入，继续下一步。
   - `version-mismatch <项目版本> <发布包版本>`：发布包更新。把随后的 `change` 行整理成 3–5 条“升级后有什么不同”的摘要告诉开发者，再弹一个框：
     - `upgrade-kind patch` 且 `branch main`：**升级并提交（推荐）** / 暂不升级。选升级时加 `--upgrade` 重跑，成功后只提交 SWF 自身的文件（`git add swf AGENTS.md CLAUDE.md GEMINI.md .gitattributes .gitignore`，提交说明 `chore: 升级 SWF 至 <版本>`），不夹带其他改动；
     - `upgrade-kind minor` / `major`：同样推荐升级，但摘要中提醒开发者留意行为变化；
     - 当前在功能分支：推荐“暂不升级，回到 main 后再升”，避免升级提交混进功能分支。
     不升级也可以照常继续。
   - `source-older <项目版本> <发布包版本>`：Skill 附带的发布包比项目旧，告知开发者重装 Skill（在 SWF 仓库运行 `install --user`）；照常继续，**不要**加 `--upgrade`（会被拒绝，避免降级）。
   - `warn <说明>`：原样转告开发者。
   - `blocked <原因>` 或 `failed <说明>`：停止，原样转告原因并请开发者处理；已接入的项目可再运行 `sh swf/doctor.sh` 体检，按其修复建议处理。**不要绕过**：不要手动复制文件，也不要改用 `--force`。
2. 完整阅读 `AGENTS.md`（本会话尚未读过时），运行 `sh swf/status.sh`（Windows PowerShell 找不到 `sh` 时见 `AGENTS.md` §0；会话开场已有以 `[SWF]` 开头的自动状态输出时，本轮直接使用，不必重复运行）。

## 选择子步骤

| 子步骤 | 对应 | 何时选 |
|---|---|---|
| 开场 | P0 | 默认：无参数、问当前状态或下一步 |
| 继续 | 按 `next_skill` 转交 | 开发者说“继续”“下一步”“接着来”，且没有指定其他任务 |

**“继续”的做法**：先把 `summary` 一行告诉开发者，再弹一个框：“开始：<`next_hint`>（调用 `next_skill`，对应 `next_prompt`）（推荐）/ 先不做”。开发者点开始后，**直接调用该 Skill 执行这一步**，不要求开发者再输入 Skill 名或提示词；工具不支持 Skill 时，打开 `swf/prompts.md` 中对应的 P 编号照做。`next_skill` 为 `-`（如全部完成）时，只汇报状态。`next_skill` 就是 swf-1-session 本身时（初始化、接续核对），在本 Skill 内直接执行。
| 接续 | P8 | 指定了要接续的功能编号；或 status.sh 显示功能“开发中”且本会话尚未核对基线 |
| 收尾 | P14 | 开发者表示要结束、上下文将满，或同一问题连续 2 次纠偏未果 |

## 执行方式

1. 按上表选定子步骤后，**先告诉开发者“本次执行 Px（名称）”及判断依据**，再动手；status.sh 输出的 `next_prompt` 可直接作为判定依据。无法判定或与 status.sh 的阶段不符时，说明情况并请开发者选择，不要猜。
2. 打开 `swf/prompts.md` 中对应的 Px 一节，把其中的代码块作为本次指令执行；`{编号}`、`{slug}` 等占位符从调用参数、`docs/backlog.md` 或 status.sh 输出补全，补不全时先问。Px 引用的 `swf/guide.md` 章节按需阅读。
3. **一次只执行一个子步骤**。完成后汇报结果，并按 `AGENTS.md` §3「提问与确认」给出下一步：工具有选项式提问能力时弹出选项（首项取 status.sh 的 `next_skill` / `next_prompt`，写明将调用的 Skill 与动作），否则附 Skill 名或填好的提示词。开发者点选或回复后再执行，不要自动串到下一个子步骤，下方“必须停下”的地方尤其如此。
4. **需开发者确认、选择或同意之处**（含下方“必须停下”的各点）按 `swf/guide/confirm.md` §9 引导：先给决策摘要，再给选项（推荐项在前，写明点了会执行什么）；内容多时按 §9.2 只问需拍板的关键问题；每个弹框只放一个问题，选项是该题的具体候选答案。改文件与提交由 AI 完成，不让开发者自己去文件里逐条修改；提到选项就必须实际给出。

## 必须停下

- 开场：只汇报阶段、依据和推荐的下一步，不执行任何改动（阶段 A 的初始化除外，按 P0 原文处理）。
- 接续：汇报上次进展、已排除尝试、下一步计划和基线验证结果后，等开发者确认再继续。
- 收尾：快速验证不通过时，撤回未提交改动须先征得开发者同意。

## 参数

可选：`接续 Fxxx`、`收尾`；不带参数即开场。
