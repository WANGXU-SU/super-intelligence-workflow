# swf/guide/hooks.md — 钩子编写与跨平台测试规范

> SWF 按需配套手册的一部分（索引见 `swf/guide.md`），随 `swf/` 复制到项目中。章节号沿用索引中的编号。

## 8. 钩子编写与跨平台测试规范

- **用 POSIX `sh` 编写**：钩子和脚本要能在 Windows 的 Git Bash、macOS（BSD 工具）和 Linux 上运行。不要使用 GNU 专有的写法，例如基本正则里的 `\|`（改用 `grep -E 'a|b'`）；使用 `tr -d '\r'` 时统一加 `LC_ALL=C`；判断文件是否含 Windows 换行符时比较字节数，不要依赖 `grep` 匹配 `\r`（Windows 上的 grep 可能会忽略它）。
- **项目专属检查放在 `swf/` 之外**：项目红线与快速检查写进 `scripts/project-checks.sh`（由 `init.sh` 生成骨架，升级 `swf/` 时不会被覆盖）；扫描红线时，排除检查脚本本身和测试文件。
- **换行符与执行权限**：钩子和脚本保持 LF 换行，用 `git update-index --chmod=+x` 登记可执行权限。
- **确认权由批准记录兜底**：关键状态变更（核心文档“已确认”、功能“开发中”“已完成”、变更“（人确认）”）在 `pre-commit` 中核对 `docs/approvals/` 的批准记录与内容指纹（`swf/approval-hash.sh`），记录由 `swf/approve.sh` 根据开发者在批准窗口里的作答写入。新增需要人确认的状态时，同样接入批准记录，而不是只在文档里要求“等开发者确认”。
- **只追加要防住改写历史**：和上一次提交比较的检查，挡不住 `git reset` / `commit --amend` / `rebase` 撤掉提交后重新提交。`pre-commit` 因此还查功能分支的 reflog：已不可达、改过本功能文件的提交，必须在功能文件中写明提交号才放行；`status.sh` 用 `dropped_records` 给出同样的提醒。
- **测试**：每条检查都要在隔离的临时仓库中，用正反两类用例验证。同一条规则被 AI 反复违反时，优先把它做成脚本检查，而不是在文档里反复强调。
