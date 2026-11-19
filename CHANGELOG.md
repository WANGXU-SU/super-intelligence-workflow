# 更新记录

## 0.1.0（未发布）

- 从 small-watershed-ews 项目抽离通用工作流，资产包目录定名为 `swf/`。
- 新增 6 个按场景合并的跨工具 Skill（`swf-1-session` … `swf-6-change`，覆盖 P0–P16，带序号，描述开头附中文名，人工确认点强制停下）。
- Claude Code 插件名为 `super-intelligence-workflow`，避免与 Skill 前缀重复。
- 新增安装 / 升级脚本 `install/install.sh` 与 Windows 包装 `install/install.ps1`。
- `status.sh` 新增 `swf_version` 输出。
- 新增钩子与 status.sh 的隔离仓库测试（不绑定任何代码托管平台）。
