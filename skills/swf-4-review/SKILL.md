---
name: swf-4-review
description: 【4 代码审查】SWF 工作流：对 feat/Fxxx 做独立只读初审/复审、处理审查结论、拟定修复任务或登记免复审。触发词：“代码审查”“复审”“处理审查”“免复审”。
---

# swf-4-review（P10 / P11）

## 开始前
1. 缺 `AGENTS.md`/`swf/` 先跑 `<Skill目录>/../swf-1-session/scripts/onboard.sh`，非 `present` 按 `../swf-1-session/references/onboard.md` 处理；`blocked`/`failed` 停止。
2. 按 `AGENTS.md` §0 读规则（未自动加载时）、重跑 `status.sh` 并执行对应 `swf/prompts/Px.md`。

## 子步骤路由（看 `feat/Fxxx` 进度末行与审查记录）
| 子步骤 | 对应 | 触发条件 |
|---|---|---|
| 初审 / 复审 | P10 初审/复审 | 末行 `任务：` 开头：无审查记录→初审；有审查记录→复审（**返工一律复审**） |
| 处理审查 | P11 | 末行 `代码审查：` 开头且发现问题 |
| 免复审 | P11 免复审 | 修复完成且满足 `AGENTS.md` §4 免复审条件（核对 `fix_scope` 与 diff） |

审查方式按 `AGENTS.md` §3 与 `review_mode` 自选不询问（详 `P10.md`）。

## 必须停下
- P11 每条意见先核实；有不成立/部分成立/改方案正文列出由开发者定；全成立且不改方案直接加任务继续。
- 返工功能一律禁免复审。

参数：功能编号 | `复审` | `处理` | `免复审`（空按进度）。
