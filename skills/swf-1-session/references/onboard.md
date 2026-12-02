# SWF 接入与升级输出处理（`onboard.sh` 非 `present` 时读）

按 `onboard.sh` 输出中以 `onboard:` 开头的行逐项处理：

- **`installed <版本>`**：告知“已自动接入 SWF（版本 x）”与生成的文件，给出编号选项（可弹窗）：`1. 提交（推荐）/ 2. 我先看看`。
  - **开发者选择前停止本轮，禁止提交也禁止继续 P1 或后续步骤**；选 `2` 同样停下，等开发者看完后再问是否提交。
  - 选 `1`：只提交本次生成文件 `git add AGENTS.md swf docs scripts .gitignore .gitattributes`，加上实际生成的转发文件 `.claude/CLAUDE.md`、`.gemini/settings.json` 与 `.claude/settings.json`（只接入在用工具的，不存在的路径不写，否则 `git add` 会报错），接着登记脚本执行权限 `git add --chmod=+x swf/hooks/pre-commit swf/hooks/commit-msg swf/bin/*.sh scripts/project-checks.sh`（用 `git add` 而非 `git update-index`，Windows PowerShell 下也能展开通配符），提交说明 `chore: 初始化工作流与项目目录`；提交后重跑 `sh swf/bin/status.sh`，按其下一步接着做。
- **`version-mismatch <项目版本> <发布包版本>`**：将后续 `change` 行整理成 3–5 条“升级后有什么不同”告知开发者，按 `upgrade-kind` 与 `branch` 给出编号选项（可弹窗）：
  - `branch main` 且 `patch`：`1. 升级并提交（推荐）/ 2. 暂不升级`；
  - `branch main` 且 `minor`/`major`：`1. 升级并提交（推荐，留意行为变化）/ 2. 暂不升级`；
  - 不在 `main`：`1. 暂不升级，回到 main 后再升（推荐，避免升级提交混进功能分支）/ 2. 在当前分支升级并提交`。
  - 选升级：加 `--upgrade` 重跑脚本，成功后只提交 SWF 文件 `git add swf AGENTS.md .gitattributes .gitignore`（项目里有的 `.claude/CLAUDE.md`、`.gemini/settings.json`、`.claude/settings.json` 一并加上，不存在的不写；有 `removed <文件>` 行用 `git add -u -- <文件>` 一并提交删除），接着登记脚本执行权限 `git add --chmod=+x swf/hooks/pre-commit swf/hooks/commit-msg swf/bin/*.sh`；`main` 分支提交说明 `chore: 升级 SWF 至 <版本>`，在 `feat/Fxxx` 分支上须带功能编号（如 `chore: Fxxx 升级 SWF 至 <版本>`），不夹带其他改动。不升级可照常继续。
  - `backfill` 行（新版本需在已走过阶段补做的步骤）：升级提交后逐条告知（版本、做什么、是否适用于本项目），给出编号选项（可弹窗）：`1. 现在补做（推荐）/ 2. 以后再说`；补做一次一项，不适用说明理由跳过。
  - 若存在进行中功能分支 `feat/Fxxx`，提醒：回到该分支后先执行 `git merge main`（提交 `merge: Fxxx 合并 main`）再继续。
- **`source-older <项目版本> <发布包版本>`**：告知在 SWF 仓库重跑 `install --user` 更新 Skill，照常继续；**禁止**加 `--upgrade`（防降级）。
- **`removed <文件>`**：告知一句根目录未改动的旧 `CLAUDE.md`/`GEMINI.md` 已删并迁入各自工具目录。
- **`warn <说明>`**：原样转告开发者。
- **`blocked <原因>` / `failed <说明>`**：停止并原样转告；已接入项目可跑 `sh swf/bin/doctor.sh` 按建议处理。**禁止绕过**（禁手动复制、禁 `--force`）。
  - **唯一例外**：原因提示“找不到 SWF 发布包”（如 `npx skills add` 仅复制了 `skills/`）时，给出编号选项（可弹窗）：`1. 下载发布包到 ~/.swf（推荐）/ 2. 我自己处理`，选 `1` 后执行原因中给出的 `git clone` 命令，再重跑接入脚本。
