# swf/guide.md — SWF 按需配套手册索引

> 本手册按章拆成多个文件，**只读当前需要的那一份**，不必整套读完。章节号保持不变：看到“§9.2”这类引用，按下表找到对应文件。

| 章节 | 文件 | 何时读 |
|---|---|---|
| §3 项目启动（阶段 A–D，每项目仅执行一次，均在 `main` 分支） | [`guide/stages.md`](guide/stages.md) | 阶段 A–D 启动：准备材料、梳理需求、技术方案、功能清单 |
| §4 阶段 E 操作细则（按需查阅） | [`guide/feature.md`](guide/feature.md) | 阶段 E：审查记录格式、需求变更、阻塞恢复、小修复、Worktree、动工前一致性检查 |
| §6 功能文件模板 | [`guide/feature.md`](guide/feature.md) | 新建功能文件时 |
| §7 其他核心文档模板 | [`guide/templates.md`](guide/templates.md) | 编写 open-questions、project、backlog 等核心文档时 |
| §8 钩子编写与跨平台测试规范 | [`guide/hooks.md`](guide/hooks.md) | 编写或修改钩子、跨平台测试时 |
| §9 人工确认点引导（所有需开发者确认之处通用） | [`guide/confirm.md`](guide/confirm.md) | 需要开发者回答、选择或确认时（提问方式、澄清提问、确认点清单、各工具弹框差异） |
| §10 阶段路由规则（`status.sh` 的判定依据） | [`guide/routing.md`](guide/routing.md) | `status.sh` 无法运行或输出存疑时，人工判定阶段与下一步 |

§1、§2、§5 的内容已并入 `AGENTS.md`。
