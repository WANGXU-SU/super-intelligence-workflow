# swf/guide/hooks.md — 钩子编写与跨平台测试规范

> SWF 按需配套手册的一部分（索引见 `swf/guide.md`），随 `swf/` 复制至新项目。章节号与原 guide.md 保持一致。

## 8. 钩子编写与跨平台测试规范

- 钩子入口采用 POSIX `sh`（兼容 Windows Git Bash、macOS BSD 工具链与 Linux），禁止使用 GNU 专属正则扩展（如 `sed` 中的 `\|`），涉及 `tr -d '\r'` 统一加 `LC_ALL=C` 前缀。
- 项目专属红线与快速检查放入与 `swf/` 物理隔离的 `scripts/project-checks.sh`（由 `init.sh` 自动生成骨架，升级 `swf/` 时不会被覆盖），扫描红线时须排除检查脚本本身及测试文件。
- 钩子脚本须保持 LF 换行并用 `git update-index --chmod=+x` 记录可执行权限；每项检查须在隔离临时仓库完成正反用例验证。同一规则若被 AI 反复违反，优先沉淀为脚本门禁，而非在文档中重复强调。
