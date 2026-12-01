# swf/guide/README.md — SWF 配套手册索引

> 配套手册按章拆成多个文件，**只读当前需要的那一份**，不必全部读完。看到“§9.2”这类引用时，运行 `sh swf/bin/guide.sh 9.2` 只输出那一节（Windows PowerShell：`powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/guide.sh 9.2`），或按下表找到它所在的文件。

| 章节 | 文件 | 什么时候读 |
|---|---|---|
| §3 项目启动（阶段 A–D） | [`guide/stages.md`](guide/stages.md) | 准备材料、梳理需求、确定技术方案、拆分功能清单时 |
| §4 阶段 E 操作细则 | [`guide/feature.md`](guide/feature.md) | 写审查记录与进度、处理需求变更、阻塞与恢复、小修复、使用 Worktree、做开发前文档检查、复查与返工已完成的功能、合并前试用发现问题时 |
| §6 功能文件模板 | [`guide/feature.md`](guide/feature.md) | 新建功能文件时 |
| §7 其他核心文档模板 | [`guide/templates.md`](guide/templates.md) | 编写 open-questions、project、backlog 等核心文档时 |
| §8 钩子编写与跨平台测试规范 | [`guide/hooks.md`](guide/hooks.md) | 编写或修改钩子、脚本及其测试时 |
| §9 人工确认点引导 | [`guide/confirm.md`](guide/confirm.md) | 需要开发者回答、选择或确认时：提问方式、澄清提问、确认点清单、各工具的弹框差异、关键确认的批准记录（approve.sh） |
| §10 阶段路由规则 | [`guide/routing.md`](guide/routing.md) | `status.sh` 无法运行或输出可疑，需要人工判定阶段与下一步时 |

§1、§2、§5 的内容在 `AGENTS.md` 中。
