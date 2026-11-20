# 更新记录

## 0.4.7

- 阶段 C 新增“本机环境核对”：方案表写好后，按方案中**实际选定的**、本机开发要用到的工具逐项只读核对（随选型而定，不预设 Java、Node 等清单）。每项写明路径与版本（找不到写“未找到”）、实际生效的配置与存储位置（配置文件、依赖缓存或本地仓库、镜像源、虚拟环境等，以工具报告的生效值为准），以及结论（满足 / 版本不符 / 未找到 / 需注意）。信息精简准确，不贴原始输出、不用默认值充数。
- 核对表与方案表一起交开发者整体审阅；不满足的项由开发者决定处理方式。审阅结果写进 `.swf.local.md` 新增的“本机环境”一节（本机路径因人而异，不进 `docs/project.md`），之后构建和测试命令按其中的路径与配置执行。起因：AI 用 PATH 中另一套 Maven 构建，依赖下载到了系统盘的默认仓库，而开发者已有的本地仓库在 D 盘。
- `AGENTS.md` §2 第 5 条“必须停下”新增：安装或升级工具链、修改用户级或全局配置（构建工具与包管理器配置、环境变量、PATH）、改变依赖缓存或本地仓库位置；§3 写明构建和测试命令按“本机环境”执行。
- 同步修改 `guide/stages.md` §3.3、`guide/confirm.md` §9.3、`prompts.md` P2、`local.example.md`、`status.sh` 下一步提示与 `swf-2-plan`。
- **弹框只用于短问题**：逐条审阅 backlog 时，每个功能的范围、依赖、排序理由全塞进弹框标题，又长又难读。现在一两句话能问清的（选择下一步、是否提交）才弹框；需要先看内容的（逐条审阅的功能、待确认事项、验收标准、需求章节，方案表，较长汇总）一律在正文中分条写清，末尾用编号文字选项作答，仍然一次一项。`guide/confirm.md` §9.2 A 给出了正文格式示例。同步修改 `AGENTS.md` §3、`guide/confirm.md` §9.2 与 §9.4、`guide/stages.md` §3.2 与 §3.4、`prompts.md` P4、`swf/README.md` 与 `swf-2-plan`。

## 0.4.6

- 修复“技术方案表没显示出来”：在 Antigravity 的 Gemini 中，AI 在同一轮里调用提问工具时省略了正文，表格只写进了文件或只在思考中列过，开发者只看到一个“完整方案表如上”的弹框。现在整体审阅这类长内容**不用弹框**：在正文中完整输出，同一条回复末尾列编号的文字选项，结束本轮等开发者回复；只写进文件、只在思考中列出不算给出，正文没有内容时不得写“如上”。
- 同步修改 `AGENTS.md` §3、`guide/confirm.md` §9.1 与 §9.4（新增“长内容不弹框”）、§9.3、`guide/stages.md` §3.3 第 7 条、`prompts.md` P2 与 P4、`status.sh` 下一步提示、`swf-2-plan`。

## 0.4.5

- 技术方案新增“编码规范”表（`docs/project.md` 第 2.4 节）：项目里每种要手写代码的语言或文件类型（Java、SQL、TypeScript / Vue / CSS 等）各一行，写明采用的规范、检查工具和本项目的补充或例外。
  - 规范必须是官方或业内广泛认可的（如《阿里巴巴 Java 开发手册》、Google Java Style Guide、Vue 官方风格指南、typescript-eslint 推荐规则、stylelint-config-standard），写明版本和链接，不得自创或只写“遵循良好实践”。
  - 能自动检查的必须配检查工具（Checkstyle / Spotless、ESLint、Prettier、Stylelint、SQLFluff 等），接入快速验证与 `scripts/project-checks.sh`；已有代码沿用现状，不一致处列为例外交开发者决定。
- 同步修改：`guide/stages.md` §3.3、`guide/templates.md` §7.3（新增 2.4 节）、`prompts.md` P2 与 P10（审查时核对编码规范）、`guide/confirm.md` §9.3、`AGENTS.md` §2 第 3 条（写代码遵守第 2.4 节、提交前运行检查工具）、`status.sh` 下一步提示与 `swf-2-plan`；“三张方案表”统一改为“全部方案表（含编码规范）”。

## 0.4.4

- 修复“开发者的疑问被当成修改意见”：审阅技术方案时，开发者在一条回复里写了“去掉 Docker，作为单体应用”和“Kingbase 有没有 MySQL 模式”，AI 执行了前者，却把后者改写成“按 Kingbase（MySQL 模式）调整后再确认”的选项，没有回答。现在 `AGENTS.md` §3、`guide/confirm.md` §9.1 第 6 条、`guide/stages.md` §3.3 第 7 条统一要求：祈使句是修改，照做；问句是疑问，先在正文中回答（事实类写出来源或标“未核实”），再给“据此调整 / 保持原方案”的选项。
- 技术方案调整后再次确认时，同样先列出更新后的完整方案表。

## 0.4.3

- 0.4.2 只改了起草方案时（P2）的输出，换会话后说“继续”走的是 P4 审阅 project 草稿，那条路上没有这条规则，AI 仍只在弹框里给摘要。现在补齐：
  - `AGENTS.md` §3「提问与确认」新增通用规则：要开发者审阅的内容先在正文完整给出（如三张方案表的所有行和列），再弹框；弹框只放问题和选项。
  - `status.sh`：`docs/project.md` 为草稿时，下一步提示改为“先在回复中完整列出三张方案表，再请开发者整体采用或指出要调整的项”。
  - `prompts.md` P4 带我审阅：补上 project 的审阅方式（先完整列表、再提问）。
  - `swf-2-plan`：首次审阅、换会话后继续审阅、调整后再次确认，都要重新列出完整的表。

## 0.4.2

- 技术方案审阅改为**先给完整方案表、再提问**：原来规则写的是“给出三张表的摘要”，AI 只在弹框里列了几行框架级选型，开发者选“我要调整”后才看到完整表格。现在 `guide/stages.md` §3.3 第 7 条、`prompts.md` P2、`guide/confirm.md` §9.3 与 `swf-2-plan` 统一要求：先在回复正文中完整列出后端 / 前端 / 基础设施三张表（所有行和列），表格输出完后再弹框，弹框只放问题和选项。
- `guide/confirm.md` §9.1 第 1 条补充通用规则：要整体审阅的内容先在正文完整给出，不压缩进弹框标题，也不等开发者选了“调整”才给出。

## 0.4.1

修复“AI 自行定稿、开发者没有参与”的一类问题。实际使用中，AI 起草 open-questions 后只挑了 2 个问题来问，其余事项和临时方案没有和开发者逐条对，阶段 C 的方案因此缺少可靠的基础。原因是 0.2.x 引入的“只问关键问题、其余整体确认”被写进了所有确认点。

- `guide/confirm.md` §9.2 改为按文档类型选择审阅方式：需求说明、open-questions、backlog 和验收标准**逐条确认**（每条一个弹框、具体候选答案，不提供“其余全部按推荐”，除非开发者自己说“够了”）；技术方案整体审阅；其他内容精简确认，并必须单独列出 AI 自己做的默认假设。去掉“用最少的回答把文档定下来”这一目标。
- open-questions 的每个事项都给出具体候选，其中包括“先按临时方案做：<具体内容>”“我知道答案”“这项不用问需求方，删除”；开发者能直接答的改为“已答复”。
- 阶段 B 新增两处停下询问：概括系统目标后先确认 AI 的理解；起草 open-questions 之前，先列出 AI 发现的疑点并问开发者有没有补充。访谈整理出的 `requirements.md` 写完后逐章确认。
- 阶段 C 以已确认的 open-questions 为基础：已答复的结论作为约束，待答复的事项按确认过的临时方案设计；方案表新增“依赖的待确认事项”一列。
- 阶段 D 的 backlog 逐个功能确认范围与拆分、排序和依赖；功能文件的每条 AC 都必须确认，不得归为“无需确认”。
- 统一接入后的提交方式：自动接入和 `init.sh` 之后都列出生成的文件，由开发者选择“提交 / 我先看看”。
- `AGENTS.md`、6 个 Skill、`prompts.md`（P1、P2、P3、P4 带我审阅）与 §9.3 确认点清单同步修改。

## 0.4.0

- **重命名（不兼容）**：Skill `swf-2-bootstrap` 改为 `swf-2-plan`（中文名“项目规划”），`swf-5-ship` 改为 `swf-5-deliver`；接入脚本 `bootstrap.sh` 改为 `onboard.sh`，输出前缀 `bootstrap:` 改为 `onboard:`，消除 bootstrap 一词的两种含义。安装脚本会自动清理旧名字的 Skill（只删 SWF 自己的条目），重新运行一次安装即可。
- 全面修订文字：给 AI 看的规则（`AGENTS.md`、6 个 Skill、`swf/guide/`、`prompts.md`）改为更准确、可直接执行的写法，会话开始时的流程改为分步列出，“开场”“硬暂停”“零碰壁”等含糊说法改为直白的表述；6 个 Skill 的公共段落统一为同一份文字。给人看的 `README.md` 按“快速开始 → Skill 清单 → 安装 → 常用脚本”重新组织；`status.sh` 给出的下一步提示改为不含文件路径的通顺说法。
- `swf/README.md` 的流程图：节点换行改用 `<br/>`（原来的 `\n` 在 GitHub 等处会原样显示），统一配色，人机分工图改为纵向排列；8 张图均已实际渲染检查。
- 修复：`swf-1-session` 的子步骤表被一段说明插在中间，导致“接续”“收尾”两行不在表格中。
- 修复：接入脚本判断 SWF 文件时用了 GNU 专有的 `grep '\|'` 写法，macOS 的 BSD grep 不支持；改为 `grep -E`。

## 0.3.0

- 拆分 `swf/guide.md`：按章拆到 `swf/guide/` 下 6 个文件（`stages.md` §3、`feature.md` §4 与 §6、`templates.md` §7、`hooks.md` §8、`confirm.md` §9、`routing.md` §10），章节号不变；`guide.md` 改为 15 行的索引，AI 只读当前需要的那一份。全仓库引用改为直接指向对应文件。
- 新增 `swf/doctor.sh` 一键体检（只读）：检查接入文件、`CLAUDE.md` / `GEMINI.md` 转发、提交钩子、脚本换行符（按字节数判断，不依赖 grep 对 CR 的处理）、`.gitattributes` / `.gitignore` 规则、配套文件、`status.sh` 输出、各工具用户级 Skill 数量与版本、会话启动钩子，每项给出修复办法，有必须处理的问题时退出码为 1。

## 0.2.8

- 升级提示附带变更摘要：接入脚本在 `version-mismatch` 后输出 `upgrade-kind`、当前分支与两个版本之间的 `change` 摘要；补丁升级且在 main 上时，swf-1-session 默认推荐“升级并提交”，只提交 SWF 自身文件；在功能分支上推荐回到 main 再升。用户级复制安装同时附带 CHANGELOG。
- 开场一行进度：`status.sh` 新增 `summary`，如“阶段 E 功能开发｜功能 3/12 已完成｜F004 导出（开发中），任务 2/5｜下一步：…”，AI 开场先原样告知开发者。
- 新增 `swf/export-questions.sh`：把 open-questions 中“待答复”的事项导出为可直接发给需求方的清单（优先项在前，附临时方案与答复栏）；回复整段贴回后按 P15 逐条登记。
- 一句“继续”往下走：swf-1-session 识别“继续 / 下一步 / 接着来”，确认后直接调用 `next_skill` 执行下一步。
- 新增 `install.sh --uninstall --user`：只删除各工具目录中 SWF 自己的 Skill（链接只删链接本身），并提示移除会话钩子。

## 0.2.7

- 技术方案改为“整体出方案、开发者调整”，不再逐项弹框：AI 按后端 / 前端 / 基础设施三张表出细化方案，每个相关能力单独一行（如 Excel 导出、权限、加密、日志、文件存储；前端的组件库、状态管理、请求、图表等），写明选型、精确版本、维护与安全核查结果、推荐理由与备选；开发者整体审阅后只调整被点名的项。
- 新增选型硬性条件：仍在维护（近 12 个月有发布、未归档弃用）、稳定版或 LTS、所选版本无未修复高危漏洞、满足性能与部署 / 国产化 / 许可等约束；版本与漏洞须查官方源核实并写出来源，无法核实的标注“未核实”。
- 只在缺少会根本改变方案的硬约束时才提问；`docs/project.md` 模板的技术栈改为后端 / 前端 / 基础设施三张细化表。`guide.md` §3.3、§9.2、§9.3、P2 提示词、swf-2-bootstrap 与 `AGENTS.md` 同步。

## 0.2.6

- 技术选型改由开发者拍板（参考 Spec Kit plan 的“决策 / 理由 / 替代方案”）：`guide.md` §3.3 重写为“先逐题问偏好与约束 → 列决策清单 → 每项调研并核实版本后给 2–3 个候选与推荐 → 一题一弹由开发者选择”，AI 不得默认代定技术栈、依赖、部署方式或组件库；前端约定同样给候选让开发者选。
- `docs/project.md` 模板新增第 7 节“技术选型记录”（选择、理由、比较过的方案、未选原因），技术栈一节注明均为开发者拍板的结果。
- §9.2 明确技术决策一律归入“需开发者拍板”；§9.3 新增“技术选型”确认点；`AGENTS.md` 写明每题都必须给出推荐项、技术决策不得默认代定；P2 提示词与 swf-2-bootstrap 同步。

## 0.2.5

- 提问改为“一题一弹”（参考 grill-me、Spec Kit clarify）：每个弹框只放一个问题，答完再问下一题，下一题按上一题的答案调整；文字形式同样一次一题。“打包提问”统一改称“逐题提问”。
- `AGENTS.md`「提问与确认」重新点名各工具的提问工具（Claude Code `AskUserQuestion`、Codex `request_user_input`、Cursor `AskQuestion`、Gemini CLI / Copilot CLI `ask_user`），避免模型对不上“选项式提问能力”。
- 写明 Codex 默认模式不能弹框的办法：提问较多的阶段切到 Plan 模式，或开启 `default_mode_request_user_input`（仍在开发中）；Cursor 同样建议用 Plan 模式。

## 0.2.4

- 新增动工前一致性检查（参考 Spec Kit 的 analyze）：`swf/check-feature.sh Fxxx` 机械检查功能文件的必备章节、AC 与任务格式、每条 AC 是否被任务覆盖、任务是否写明验证方式、模板占位内容与 backlog 状态；`guide.md` 新增 §4.6，补充 AC 可验证性、范围、待确认事项临时方案、红线与前端约定冲突等语义自查。P5 起草收尾时执行，P6 确认摘要附检查结果。功能文件模板的任务行改为写明“覆盖 ACx”。
- 新增会话启动钩子（参考 Superpowers）：`swf-1-session/scripts/session-start.sh` 在会话开始时自动运行 `swf/status.sh` 并把结果作为上下文；未接入 SWF 的目录不输出。插件方式通过 `hooks/hooks.json` 自动启用，用户级安装按 README 在 `~/.claude/settings.json` 中配置。`AGENTS.md` §0 与各 Skill 写明已有 `[SWF]` 自动输出时不必重复运行。

## 0.2.3

- 修复：安装时含自定义内容的 `CLAUDE.md` / `GEMINI.md` 会被整体覆盖（只要含 `@AGENTS.md` 就当作 SWF 文件）。现在只有 `AGENTS.md` 会整体更新，转发文件与模板不完全一致时一律保留；`--force` 覆盖前先备份为 `*.swf-bak`。
- 修复：Windows PowerShell 找不到 `sh`（Git 的 sh 通常不在 PATH，`bash` 可能是 WSL），Codex、Cursor 等工具无法运行 `status.sh` 与接入脚本。新增 `swf/sh.ps1` 与 `swf-1-session/scripts/sh.ps1`，自动定位 Git 自带的 sh 并以 UTF-8 输出；`AGENTS.md` §0 与各 Skill 写明 Windows 下的命令。
- 修复：接入脚本只判断版本是否相等，Skill 附带的发布包比项目旧时也会提示“升级”，实际会降级。现在按数字逐段比较版本，发布包更旧时输出 `source-older` 并拒绝 `--upgrade`。
- 修复：`commit-msg` 用子串匹配功能编号，`feat/F1` 上写 `F12` 也会放行。现在要求完整编号，前后不能紧贴字母或数字。

## 0.2.2

- `docs/project.md` 模板新增可选的第 6 节“前端约定”（组件库、主题色、页面骨架、常用页面写法、设计图），用于保证各功能页面前后一致，不要求开发者懂设计：阶段 C 只请开发者拍板组件库，其余给推荐默认值，页面骨架由首个带界面的功能回填。`guide.md` §3.3、P2 提示词同步；P10 审查新增“是否遵循前端约定”一项。

## 0.2.1

- 精简常驻规则：`AGENTS.md` 由 90 行减至 76 行。§0 改为“以 `status.sh` 输出为准”加一张阶段摘要表，阶段判定与“开发中”细分路由移至 `guide.md` 新增的 §10；§3 的“打包提问”“下一步”两行及各工具说明压缩为一条“提问与确认”原则，工具差异、数量、文字形式与失败兜底移至 `guide.md` 新增的 §9.4。
- 同步更新 6 个 Skill、`prompts.md` P0、`status.sh` 注释与 `swf/README.md` 中的引用。

## 0.2.0

- `swf-1-session` 新增自动接入脚本 `scripts/bootstrap.sh`：项目缺少 `AGENTS.md` 或 `swf/` 时自动复制并初始化，不安全的情况停止交给开发者；其他 5 个 Skill 的前置检查改为转交该脚本。
- `install.sh` 新增 `--user`：用户级安装 Skill 并附带发布包。
- 修正插件市场清单中的插件名为 `super-intelligence-workflow`，与安装命令一致。
- 修正 `install.ps1`：改为纯 ASCII，避免 Windows PowerShell 5.1 按 GBK 读取时解析失败；`sh.exe` 改为从 `git.exe` 所在目录向上查找，兼容 Git 位于 `mingw64/bin` 下的情况。
- 常驻规则接入 Skill：`AGENTS.md` §0 路由表改为“下一步（Skill / 提示词）”，新增 P 编号与 Skill 对照；回复末尾的“下一步”写明 Skill 名与 P 编号。
- `status.sh` 新增 `next_skill` / `next_prompt` / `next_hint`，阶段 A–E（含“开发中”细分路由）的下一步由脚本算出；钩子未启用时优先提示初始化。
- 打包提问与下一步支持点选：`AGENTS.md` §3 新增“打包提问”“下一步”两行，有选项式提问能力的工具（Claude Code、Codex、Cursor、Gemini CLI、Copilot CLI 等）弹出选项，否则用统一格式的文字；打包提问不再写死题数，每次题数与选项数按当前工具上限；`.swf.local.md` 新增 `ask_ui: auto | off`。
- 6 个 Skill、`prompts.md` P0 与 `init.sh` 生成的 `docs/inputs/README.md` 统一为“Skill 名（P 编号）”的说法。
- 人工确认点统一引导：`guide.md` 新增 §9（通用做法、逐项审阅、确认点清单）。所有需开发者确认、选择或同意之处先给决策摘要再给选项，内容多时按实际单元数逐项过（优先项在前、每轮题数按工具上限，可批量接受剩余项），改文件与提交由 AI 完成；提到选项必须实际给出。`AGENTS.md` §3、阶段 B–D 步骤、6 个 Skill、`status.sh` 提示与 `prompts.md`（新增 P4 逐项审阅）同步；swf-2 / swf-3 新增“引导审阅”子步骤。
- `install.sh --user` 支持全部工具（默认 claude,codex,gemini,cursor,copilot），按各工具实际读取的用户级目录去重安装（`~/.claude/skills` 与 `~/.agents/skills` 即覆盖全部五个工具）；新增 `--link`，把 Skill 链接到本仓库 `skills/`（Windows 用目录联接），改仓库即对所有工具生效。项目级 `--tools` 同样去重。删除旧安装时遇到链接只删链接本身。
- 选项式提问失败兜底：调用报错、返回不可用、被跳过、被取消或未拿到答案时，同一回复改用编号文字选项并不再调用；未拿到答案不视为同意。注明已知限制：Codex 的 `request_user_input` 仅 Plan 等模式可用（默认模式视为不具备），Cursor 的 `AskQuestion` 主要在 Plan 模式可用。
- 澄清提问改为“只问关键问题”（参考 GitHub Spec Kit 的 clarify）：`guide.md` §9.2 不再逐条过全部内容，而是先把内容分为“需开发者拍板 / 只能等需求方答复 / 无需确认”三类，待需求方事项列清单整体确认，只按影响大小提问需拍板的问题；每题标题即问题本身、选项为该题的具体候选答案并附推荐理由，不再使用“临时方案可行 / 保持”等每题相同的通用选项；答一题写一题，开发者可随时说“够了”。
- 版本号升至 0.2.0，已接入 0.1.0 的项目开场时会收到升级提示。

## 0.1.0

- 从 small-watershed-ews 项目抽离通用工作流，资产包目录定名为 `swf/`。
- 新增 6 个按场景合并的跨工具 Skill（`swf-1-session` … `swf-6-change`，覆盖 P0–P16，带序号，描述开头附中文名，人工确认点强制停下）。
- Claude Code 插件名为 `super-intelligence-workflow`，避免与 Skill 前缀重复。
- 新增安装 / 升级脚本 `install/install.sh` 与 Windows 包装 `install/install.ps1`。
- `status.sh` 新增 `swf_version` 输出。
- 新增钩子与 status.sh 的隔离仓库测试（不绑定任何代码托管平台）。
