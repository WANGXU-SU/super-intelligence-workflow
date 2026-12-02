# swf/guide/README.md — SWF 按需参考手册索引

> 日常各步骤的完整细则与模板已内联在 `swf/prompts/P0–P17.md`（严格两层，读 `Px.md` 即可直接执行）。本目录仅保留极少数跨步骤按需参考文档，需要某节时用 `sh swf/bin/guide.sh <节号>` 只读单节：

| 章节 | 文件 | 何时读取 |
|---|---|---|
| §8 钩子规范与 `pre-commit` 拦截明细 | [`guide/hooks.md`](hooks.md) | 编写或维护钩子、脚本及其测试，或排查拦截细项时 |
| §9.4–§9.5 弹框工具差异与 `approve.sh` 细则 | [`guide/confirm.md`](confirm.md) | 遇到跨工具弹框差异/调用失败，或使用窗口批准（`approval: window`）时 |
| §10 阶段路由规则 | [`guide/routing.md`](routing.md) | `status.sh` 无法运行或输出冲突，需要人工判定阶段与下一步时 |
| 本机配置模板 | [`guide/local.example.md`](local.example.md) | `init.sh` 生成 `.swf.local.md` 时使用 |

§0–§5 常驻规则见项目根目录 `AGENTS.md`。
