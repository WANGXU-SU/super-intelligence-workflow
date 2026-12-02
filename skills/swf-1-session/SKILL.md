---
name: swf-1-session
description: 【1 会话开始与交接】SWF 工作流：查进度、继续下一步、换会话接续、收尾交接、查版本与自动接入。输入 /swf-1-session，或说“查看进度”“下一步”“继续”“接着来”“接着做 Fxxx”“今天先到这”“什么版本”。
---

# swf-1-session（P0 / P8 / P14）

## 开始前
1. 缺 `AGENTS.md`/`swf/`、本会话首调 SWF Skill、问版本或升级时，跑 `sh <Skill目录>/scripts/onboard.sh`（PowerShell 无 `sh` 用 `<Skill目录>/scripts/sh.ps1`，禁 `bash`；同会话后续“继续”不重跑）。输出 `present` 继续，**非 `present` 先读 `<Skill目录>/references/onboard.md` 处理**。
2. 未读过 `AGENTS.md` 先读全，再按 `AGENTS.md` §0 重跑 `status.sh` 执行对应 `swf/prompts/Px.md`。

## 子步骤路由
| 子步骤 | 对应 | 触发条件 |
|---|---|---|
| 查看进度 | P0 | 无参数，或问进度/下一步 |
| 查看版本 | — | 问版本/升级：跑 `sh swf/bin/version.sh` 原样转告并按提示给下一步 |
| 继续 | 转 `next_skill` | 说“继续/下一步/接着来”且未指定其他任务（开发中未核对基线先 P8 再转交） |
| 接续 | P8 | 指定功能编号，或开发中且本会话未核对基线 |
| 收尾 | P14 | 结束会话、上下文将满或同问题反复未达预期 |

- **“继续”判定**：上轮以提问或确认节点结束且未答时，“继续”不算答复也不算确认，重问当前题。其余一行报 `summary` 与 `next_skill`/`next_prompt`，**直接调用该 Skill**（不弹窗）；`next_skill` 为 `-` 只汇报，为本 Skill 直接执行。

## 必须停下
- P0 只汇报不改动（阶段 A 初始化除外）；P8 基线失败或与交接不符停下请开发者决定；P14 快速验证不通过时，撤回未提交改动前须征得同意。

参数：`继续` | `接续 Fxxx` | `收尾` | `版本`（空=P0）。
