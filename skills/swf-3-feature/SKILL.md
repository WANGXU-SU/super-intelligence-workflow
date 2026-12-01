---
name: swf-3-feature
description: 【3 功能开发】SWF 工作流阶段 E：起草/续写/修改功能文件、审阅确认建 feat/Fxxx 分支、执行开发任务。触发词：“开始做 Fxxx”“功能文件确认了”“继续写代码”“执行下一个任务”。
---

# swf-3-feature（P5 / P6 / P7 / 功能文件 P4）

## 开始前
1. 缺 `AGENTS.md`/`swf/` 先跑 `<Skill目录>/../swf-1-session/scripts/onboard.sh`，非 `present` 按 `../swf-1-session/references/onboard.md` 处理；`blocked`/`failed` 停止。
2. 按 `AGENTS.md` §0 读规则（未自动加载时）、重跑 `status.sh` 并执行对应 `swf/prompts/Px.md`。

## 子步骤路由
| 子步骤 | 对应 | 触发条件 |
|---|---|---|
| 起草 / 续写 | P5 / P5 续写 | 无进行中功能选最前依赖满足项→起草；状态 `设计中`→续写 |
| 审阅 / 修改 | P5 一次审阅 / P4 要改 | 状态 `待确认`：未确认未提意见→一次审阅；提意见→修改 |
| 确认建分支 | P6 | 状态 `待确认` 且明确确认（`approve.sh --chat` 建分支后自动连做 P7） |
| 执行任务 | P7 连续/单个 | 状态 `开发中` 且有未勾选任务（默认连续，要求时单个） |

- `pending_change > 0` 先逐条确认变更记录标 `（待确认）` 项并走 `approve.sh Fxxx --change`，确认前不执行任务。
- `开发中` 无未勾选任务转 `swf-4-review` 或 `swf-5-deliver`。

## 必须停下
- **调研分工**：本功能需求章节主会话自读原文，不交子代理概括。
- **起草收尾**：backlog 改 `待确认` → `check-feature.sh` 与语义检查（先修必须改）→ 提交并同条回复贴 `approve.sh` 摘要一次审阅 → **停下等明确确认，不写正式代码**。
- **P7**：遇 `AGENTS.md` §2 第 5 条即停。

参数：功能编号 | `确认` | `修改：<点>` | `连续`（空按 `status.sh`）。
