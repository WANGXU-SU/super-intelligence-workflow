# swf/guide/hooks.md — 钩子编写与跨平台测试规范

> SWF 按需配套手册的一部分（索引见 `swf/guide/README.md`），随 `swf/` 复制到项目中。章节号沿用索引中的编号。

## 8. 钩子编写与跨平台测试规范

- **`pre-commit` 拦截明细**：拦截提交 `spike/`、功能分支改 `docs/backlog.md`、状态行与状态列不合规、已确认核心文档改回草稿或删除、进度行写法不规范、事实记录或批准后已有任务被删改、不在实际验证时勾选 AC、未登记变更改 AC、在 `main` 上改开发中/已完成功能的方案、登记验证或验收报告的提交夹带代码、以及无对应批准记录的四类关键确认；存在 `scripts/project-checks.sh` 且含 `docs/` 外改动时，运行项目红线与快速检查。`commit-msg` 要求 `feat/Fxxx` 非合并提交首行含 `Fxxx`。
- **用 POSIX `sh` 编写**：钩子和脚本须兼容 Windows Git Bash、macOS（BSD）和 Linux。禁用 GNU 专有写法（如基本正则 `\|`，改用 `grep -E 'a|b'`）；`tr -d '\r'` 统一加 `LC_ALL=C`；检测 CRLF 比较字节数而非 `grep '\r'`。
- **项目专属检查放 `swf/` 之外**：写进 `scripts/project-checks.sh`（`init.sh` 生成骨架，升级不覆盖）；红线扫描排除检查脚本本身和测试文件。只改 `docs/` 的提交不调用它；其余提交按暂存区目录决定是否跑，避免无条件启动构建导致超时轮询。
- **换行符与执行权限**：钩子与脚本保持 LF 换行，用 `git add --chmod=+x` 登记可执行权限（比 `git update-index` 兼容 Windows PowerShell 通配符）。
- **确认权靠批准记录保证**：关键状态变更由 `pre-commit` 核对 `docs/approvals/` 批准记录与内容指纹（`approval-hash.sh`），记录由 `approve.sh` 在开发者确认后写入并在同次提交改状态。新增需开发者确认的状态须接入批准记录，不只靠文档约束。
- **历史改写不进钩子拦截**：`pre-commit` 不查 reflog（避免误伤正常 rebase），由 `AGENTS.md` §1 约束、`status.sh` 的 `dropped_records`（按 `git patch-id` 跳过内容未变提交）提醒登记。
- **工具权限**：`init.sh` 生成 `.claude/settings.json` 用 `permissions.deny` 禁止 Claude Code 编辑 `docs/approvals/`；能在工具层挡住的越权优先这样配。
- **测试与治理原则**：每条检查在隔离临时仓库做正反用例验证。规则被反复违反先查是否缺合法出路或前置条件，补出路优先于加检查；确需检查做成脚本而非文档重复强调。
