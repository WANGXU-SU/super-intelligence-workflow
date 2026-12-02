---
name: swf-2-plan
description: 【2 项目规划】SWF 工作流阶段 B–D：梳理需求、定技术方案、拆功能清单，及草稿审阅/确认/修改。触发词：“梳理需求”“定技术方案”“拆功能”“确认草稿”“修改 open-questions/project/backlog”。
---

# swf-2-plan（P1–P4，三份核心文档）

## 开始前
1. 缺 `AGENTS.md`/`swf/` 先跑 `<Skill目录>/../swf-1-session/scripts/onboard.sh`，非 `present` 按 `../swf-1-session/references/onboard.md` 处理；`blocked`/`failed` 停止。
2. 按 `AGENTS.md` §0 读规则（未自动加载时）、重跑 `status.sh` 并执行对应 `swf/prompts/Px.md`。

## 子步骤路由
| 子步骤 | 对应 | 触发条件 |
|---|---|---|
| 梳理需求 | P1 | 阶段 A（无材料访谈）或阶段 B 且 `docs/open-questions.md` 不存在（有材料时读完直接起草，理解放审阅第 0 项） |
| 技术方案 | P2 | 阶段 C 且 `docs/project.md` 不存在 |
| 功能清单 | P3 | 阶段 D 且 `docs/backlog.md` 不存在 |
| 审阅/确认/修改 | P4 审阅/确认/要改 | 当前核心文档为 `草稿`（无指令/刚提交→审阅；明确确认→确认；提意见→要改） |

## 必须停下
- 每份草稿提交后停下带审阅（P4），**禁连做 P1→P3**。
- 审阅 `docs/project.md`（首次/换会话/调整复核）**每次须正文重列全部方案表、§4 测试层级与生产环境权限、本机环境核对表**，末尾编号文字选项禁弹窗；**禁跳过审阅定稿**。
- P2 生产环境权限单独一题并醒目警告，删改数据与改表结构不设选项。
- `草稿→已确认` 必须经 `approve.sh docs/xxx.md --chat`，禁手工改状态。

参数：`确认 <文件>` | `修改 <文件>：<点>` | P2 约束偏好（空按 `status.sh`）。
