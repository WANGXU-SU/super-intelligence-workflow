# swf/prompts/README.md — SWF 提示词索引

> 与 `AGENTS.md` 配合使用，随 `swf/` 复制。**每个提示词文件 `swf/prompts/Px.md` 均自包含该步细则、模板与进度行格式，只读当前要执行的那一份即可直接执行**（`status.sh` 的 `next_prompt_file` 直接指明文件）。无 Skill 工具复制代码块发送。
> **占位符**：`{编号}`（如 `F003`）、`{功能名}`、`{slug}`（英文短名）；功能文件 `docs/features/{编号}-{slug}.md`，分支 `feat/{编号}`。

## 速查

- **主线**：启动 `P0` → `P1` → `P2` → `P3`（草稿审阅/确认/修改用 `P4`）；开发循环 `P5` → `P6` → `P7` → `P10` → `P11` → `P12`（全通过同提交附验收报告）→ `P13`（试用后合并）
- **按需**：换会话 `P8`/`P14`/`P5 续写`；阻塞与变更 `P9`/`P15`/`P16`/`P17`

| 编号 | 文件 | 对应 Skill | 内容 |
|---|---|---|---|
| P0 | `swf/prompts/P0.md` | `swf-1-session` | 查看进度与阶段 A 初始化 |
| P1 | `swf/prompts/P1.md` | `swf-2-plan` | 梳理需求与 `open-questions.md` 模板 |
| P2 | `swf/prompts/P2.md` | `swf-2-plan` | 确定技术方案、编码规范、本机核对与 `project.md` 模板 |
| P3 | `swf/prompts/P3.md` | `swf-2-plan` | 拆分功能清单与 `backlog.md` 模板 |
| P4 | `swf/prompts/P4.md` | `swf-2-plan` / `swf-3-feature` | 确认 / 修改 / 带我审阅（A/B/C 与整体审阅规则） |
| P5 | `swf/prompts/P5.md` | `swf-3-feature` | 起草/续写功能文件、开发前检查、模板与一次审阅 |
| P6 | `swf/prompts/P6.md` | `swf-3-feature` | 确认功能文件并建分支 |
| P7 | `swf/prompts/P7.md` | `swf-3-feature` | 执行任务（连续 / 单个） |
| P8 | `swf/prompts/P8.md` | `swf-1-session` | 换会话/换工具接续 |
| P9 | `swf/prompts/P9.md` | `swf-6-change` | 标记阻塞、解除阻塞与恢复 |
| P10 | `swf/prompts/P10.md` | `swf-4-review` | 独立只读代码审查（初审 / 复审）与审查表格式 |
| P11 | `swf/prompts/P11.md` | `swf-4-review` | 处理审查结论 / 登记免复审 |
| P12 | `swf/prompts/P12.md` | `swf-5-deliver` | 实际验证（全通过同提交附验收报告） |
| P13 | `swf/prompts/P13.md` | `swf-5-deliver` | 验收报告（补出）/ 试用反馈 / 确认并合并 |
| P14 | `swf/prompts/P14.md` | `swf-1-session` | 会话收尾 |
| P15 | `swf/prompts/P15.md` | `swf-6-change` | 收到新需求材料或外部答复 |
| P16 | `swf/prompts/P16.md` | `swf-6-change` | 已完成功能的小修复 |
| P17 | `swf/prompts/P17.md` | `swf-6-change` | 已完成功能的复查与返工 |
