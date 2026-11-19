# Super Intelligence Workflow（SWF）通用 AI 开发工作流总览

本目录（`swf/`）与根目录的 [AGENTS.md](../AGENTS.md)、[CLAUDE.md](../CLAUDE.md) 共同构成一套 **100% 纯通用、可整包覆盖升级的只读资产包**。新项目、存量项目或新克隆仓库只需复制这三项并运行 `sh swf/init.sh`，即可自动在外部生成项目与本地配套文件（`scripts/project-checks.sh`、`.swf.local.md`、`docs/inputs/README.md` 等），升级 `swf/` 时零误伤。

| 文件 | 定位 | 何时使用 |
|---|---|---|
| [AGENTS.md](../AGENTS.md) | 工作流常驻核心规范（约 76 行） | 每次会话必读（AI 工具自动加载，渐进式披露） |
| [guide.md](guide.md) | 按需配套手册索引：章节号 → 文件 | 先看索引，再只读需要的那一份 |
| [guide/](guide/) | `stages.md`（§3 阶段 A–D）、`feature.md`（§4 阶段 E 细则、§6 功能文件模板）、`templates.md`（§7 核心文档模板）、`hooks.md`（§8 钩子）、`confirm.md`（§9 确认引导）、`routing.md`（§10 路由规则） | 引用写作 `swf/guide/<文件>` §x.y，按需读对应文件 |
| [prompts.md](prompts.md) | 提示词速查手册 | 分“日常主线”和“按需工具箱”，平时 AI 自动填好 |
| [init.sh](init.sh) | 阶段 A 一键初始化与脚手架生成脚本 | 自动生成外部配套文件并启用钩子（幂等可重跑） |
| [status.sh](status.sh) | 当前阶段自动检查脚本 | 每次新会话开场只读运行，秒级定位进度 |
| [doctor.sh](doctor.sh) | 一键体检（只读） | 出现异常、换电脑或换工具后：`sh swf/doctor.sh`，逐项给出修复办法 |
| [export-questions.sh](export-questions.sh) | 导出待需求方答复的清单（只读） | 要把待确认事项发给需求方时：`sh swf/export-questions.sh`（细则见 swf/guide/stages.md §3.2 第 6 条） |
| [check-feature.sh](check-feature.sh) | 动工前一致性检查（只读） | 功能文件起草完成、开发者确认（P6）前运行：`sh swf/check-feature.sh Fxxx`（细则见 swf/guide/feature.md §4.6） |
| [sh.ps1](sh.ps1) | Windows PowerShell 下运行上述 `.sh` 脚本的包装 | PowerShell 找不到 `sh` 时，如 `powershell -NoProfile -File swf/sh.ps1 swf/status.sh` |
| [local.example.md](local.example.md) | 个人能力配置只读模板源 | `init.sh` 自动据此生成根目录 `.swf.local.md`（不入 Git） |
| [hooks/pre-commit](hooks/pre-commit) | 通用提交前门禁钩子 | 拦截违规提交并自动调用外部 `scripts/project-checks.sh` |
| [hooks/commit-msg](hooks/commit-msg) | 通用提交信息门禁钩子 | 强制 `feat/Fxxx` 分支提交说明包含 `Fxxx` |

### 常见术语速查

| 术语 / 缩写 | 含义 |
|---|---|
| **AC** | 验收标准（Acceptance Criteria），功能文件中 `## 验收标准` 下的编号条目（AC1、AC2…） |
| **Fxxx / T1..Tn** | 功能编号（如 `F001`）与功能拆出的原子开发任务编号（如 `T1`、`T2`） |
| **P0–P16** | 提示词编号，对应 [prompts.md](prompts.md) 中的标准指令（用自然语言触发同样生效） |
| **backlog** | 功能清单（`docs/backlog.md`），记录所有功能的排期与唯一状态列 |
| **spike/** | 探索代码目录，用于设计阶段试探陌生协议/算法，`.gitignore` 已忽略，不纳入 Git |
| **diff** | 代码差异（`git diff` 输出的净改动或增量改动） |
| **pre-commit** | Git 提交前钩子，每次 `git commit` 自动触发的硬门禁检查脚本 |
| **merge --no-ff** | 非快进合并，把功能分支合回 `main` 时保留完整合并节点，便于追溯和按功能回滚 |
| **冒烟测试** | 一键启动系统并按 AC 编号自动逐条校验的核心回归测试，只输出“ACx 通过 / 不通过” |
| **PR / MR** | Pull Request / Merge Request，主干启用分支保护时的代码合并请求 |

---

## 一、全局阶段全景

整个项目分为**一次性启动（阶段 A–D，均在 `main`）**与**功能迭代循环（阶段 E，`main` + `feat/Fxxx`）**：

```mermaid
flowchart LR
    A["阶段 A：准备材料\ninit.sh 初始化"] --> B["阶段 B：梳理需求\nopen-questions.md"]
    B --> C["阶段 C：技术方案\nproject.md"]
    C --> D["阶段 D：功能清单\nbacklog.md"]
    D --> E["阶段 E：功能开发循环\n一次聚焦 1 个功能"]
    E -->|"下一个功能"| E
```

> [!NOTE]
> 阶段 B、C、D 每份文档都须经人审阅并用 **P4 确认**（状态由 `草稿` 改为 `已确认`）后，才进入下一阶段。

---

## 二、功能生命周期状态机（迭代与阻塞恢复）

功能状态**唯一记录**在 `main` 分支的 `docs/backlog.md` 中，主干严格单向流转：

```mermaid
stateDiagram-v2
    direction LR
    [*] --> 未开始

    未开始 --> Active: P5 起草

    state "活跃推进（全局仅允许 1 个）" as Active {
        direction LR
        设计中 --> 待确认: 写完功能文件
        待确认 --> 开发中: P6 确认并建分支
    }

    Active --> 阻塞: 卡住 / 等外部答复
    阻塞 --> Active: P15 登记 + P9 恢复原状态

    Active --> 已完成: P13 验收合并回 main
    已完成 --> [*]
```

- **一次写完**：P5 一次写完功能文件直接进入 `待确认`；仅中途中断收尾时才暂存为 `设计中`（下次 `P5 续写`）。
- **阻塞让路**：标为 `阻塞` 后不占“活跃推进”名额，可立刻切去做下一个 `未开始` 功能；恢复时必须回到阻塞前状态，不跳过人确认。
- **已完成不重开**：合并到 `main` 后发现小问题走 **P16 小修复**；需求变更或大改走 **P15** 在 `backlog.md` 新建功能。

---

## 三、单功能协作时序图（人机分工 + 双会话 + 修复闭环）

一个功能从起草到合并，由 **人（决策者）**、**开发会话（强模型）**、**审查会话（独立会话，可换便宜模型）** 与 **Git / 钩子** 协同完成：

```mermaid
sequenceDiagram
    actor Human as 人（决策与验收）
    participant Dev as 开发会话
    participant Rev as 独立审查会话
    participant Git as Git / pre-commit

    rect rgba(99, 155, 255, 0.12)
        Note over Human,Git: ① 起草与确认（main 分支）
        Human->>Dev: P5 起草功能文件
        Dev-->>Human: 逐题提问（一题一弹，带推荐答案）
        Human->>Dev: 回答或“全按建议”
        Dev->>Git: 提交功能文件，backlog 改 待确认
        Human->>Dev: P6 确认并建分支
        Dev->>Git: backlog 改 开发中，拉出 feat/Fxxx
    end

    rect rgba(72, 199, 142, 0.12)
        Note over Human,Git: ② 任务循环（feat/Fxxx 分支）
        loop 每个未勾选任务 T1..Tn
            Human->>Dev: P7 单个 / 连续
            Dev->>Dev: 编码 + 快速验证
            Dev->>Git: 勾选任务并提交（触发 pre-commit）
        end
    end

    rect rgba(255, 180, 70, 0.12)
        Note over Human,Git: ③ 独立审查与修复闭环
        Human->>Rev: 新开会话发 P10 初审
        Rev->>Git: 只读代码差异（diff），追加审查记录并提交
        alt 审查有问题
            Human->>Dev: P11 处理审查 -> P7 修复
            Dev->>Git: 修复并提交
            alt 变动了业务逻辑（哪怕 1 行）
                Dev->>Dev: 必须补/更新单元测试
                Human->>Rev: 回审查会话发 P10 复审（仅审增量）
                Rev->>Git: 追加复审结论
            else 未变动业务逻辑（格式/重命名/文案等）
                Dev-->>Human: 展示 diff 摘要，询问是否仍需补测试/复审
                alt 人认为需要
                    Human->>Rev: 补测试后走 P10 复审
                else 人确认不需要
                    Human->>Dev: 发 P11 免复审（仍须走 P12 实际验证）
                end
            end
        end
    end

    rect rgba(167, 130, 255, 0.12)
        Note over Human,Git: ④ 实际验证与验收合并
        Human->>Dev: P12 实际验证（全量 + 冒烟测试 + 手工）
        alt 验收标准（AC）不通过
            Dev->>Git: 新增修复任务（回 ② 修复 -> 复审 -> 重验）
        else 全部通过（含人接受的遗留）
            Human->>Dev: P13 提交验收报告
            Dev->>Git: 新约定同步到 docs/project.md
            Human->>Dev: 试用确认后发 P13 确认合并
            Dev->>Git: 非快进合并（merge --no-ff）回 main，改 已完成，删分支
        end
    end
```

---

## 四、四层质量验证防线

```mermaid
flowchart LR
    L1["1. 提交前硬门禁\npre-commit 钩子\n拦格式/分支/探索代码(spike)/红线"] --> L2["2. 任务快速验证\n每个任务(T)必跑\n只测改动部分"]
    L2 --> L3["3. 独立代码审查\nP10 独立会话\n查验收标准(AC)/红线/逻辑/单测"]
    L3 --> L4["4. 实际验证与回归\nP12 全量 + 累计冒烟测试\n所有已完成 AC 一起跑"]
```

---

## 五、核心机制详解

### 1. 如何衔接（换会话、换人、换 AI 工具零丢失）

流程不依赖聊天记忆，而是把状态固化在 Git 仓库的三层事实源中，换会话或换 AI 工具时按下面时序无缝接力：

```mermaid
sequenceDiagram
    participant Old as 旧会话
    participant Repo as Git 仓库（三层事实源）
    participant New as 新会话 / 新 AI 工具

    rect rgba(99, 155, 255, 0.12)
        Note over Old,Repo: 收尾封存（P14 / AGENTS.md §5）
        Old->>Old: 跑快速验证（不通则撤回，不留坏代码）
        Old->>Repo: 覆写 ## 交接（只留最新一份）并补全 ## 已排除尝试后提交
    end

    rect rgba(72, 199, 142, 0.12)
        Note over Repo,New: 冷启动恢复（P0 + P8）
        New->>Repo: P0 运行 sh swf/status.sh（不切分支）
        Repo-->>New: 返回阶段 / 钩子状态 / 活跃功能 / 待人确认变更数 / 未勾选任务数 / 进度末行
        New->>Repo: P8 切至 feat/Fxxx，读交接与已排除尝试，跑快速验证
        New->>New: 确认基线健康 -> 继续 P7
    end
```

| 层级 | 事实源位置 | 记录内容 | 作用 |
|---|---|---|---|
| **项目阶段** | `main` 上 `open-questions.md`、`project.md`、`backlog.md` 前 10 行 | `状态：草稿` 或 `状态：已确认` | 决定处于阶段 A–D 还是 E |
| **功能状态** | `main` 上 `docs/backlog.md`“状态”列（唯一修改点） | 6 个合法状态值 | 决定阶段 E 当前活跃的功能 |
| **任务与工序** | `feat/Fxxx` 上 `docs/features/Fxxx-slug.md` | 任务勾选、进度末行前缀、交接、审查记录 | 决定开发中的精确落点 |

---

### 2. 如何迭代（双轨演进与数据流边界）

`main` 管全局事实（需求答复、功能排期、已验收代码），`feat/Fxxx` 管单功能微循环（任务迭代、方案变更、新约定沉淀），两条轨道各司其职、互不冲突：

```mermaid
flowchart LR
    subgraph Main["main 分支（全局事实源）"]
        M1["P15 登记答复\ndocs/open-questions.md"]
        M2["更新排期与状态\ndocs/backlog.md"]
        M3["已验收代码与文档"]
    end

    subgraph Feat["feat/Fxxx 分支（单功能沙盒）"]
        F1["P7 任务循环\n1 任务 1 Commit"]
        F2["途中方案变更\n标（待人确认）->（人确认）"]
        F3["P13 沉淀新约定\ndocs/project.md"]
        F1 --> F2 --> F3
    end

    M2 -->|"P6 拉出分支"| F1
    M1 -.->|"P9 / P16 同步主干\ngit merge main"| F1
    F3 -->|"P13 验收通过\nmerge --no-ff"| M3
```

- **任务粒度（P5 / P7）**：每个任务须可独立验证并遵循 1 任务 1 Commit；可自动化的验收标准（AC）须先写冒烟检查并确认“实现前不通过”，再编写业务代码。
- **方案动态演进**：开发中途需调整方案或发生需求变更时，暂停编码并在 `feat/Fxxx` 修订功能文件、于“变更记录”标注 `（待人确认）`，经确认改为 `（人确认）` 后继续，不将 `backlog.md` 退回 `待确认`。
- **约定与答复分离**：开发中沉淀的新工程约定随功能分支在 P13 更新 `docs/project.md`；外部答复一律走 P15 在 `main` 更新 `docs/open-questions.md`，避免合并冲突。

---

### 3. 如何修复（4 种粒度的分流决策）

不同阶段暴露的问题按粒度分流，避免“小改动走重流程”或“核心逻辑绕过测试与审查”：

```mermaid
flowchart TD
    Bug(["发现问题"]) --> Where{"发生在哪个阶段？"}

    Where -->|"任务编码中（P7）"| Fix1["当场修复 + 跑快速验证"]
    Fix1 -->|"连续 3 次未解"| Blk["标 阻塞 停下汇报（swf/guide/feature.md §4.3）"]

    Where -->|"代码审查（P10）"| Fix2["开发会话 P11 决策 -> 加任务 P7 修复"]
    Fix2 --> BizCheck{"是否变动了业务逻辑？"}
    BizCheck -->|"是（哪怕只改 1 行）"| ReRev["必补/更新单测 -> 回审查会话 P10 复审 -> P12"]
    BizCheck -->|"否（仅格式/重命名/文案）"| AskDev{"AI 询问开发者：仍需测试/复审？"}
    AskDev -->|"需要"| ReRev
    AskDev -->|"不需要"| Fast["人发 P11 免复审 -> 直接走 P12 全量与冒烟"]

    Where -->|"实际验证（P12）"| Fix3["不勾选 AC -> 加任务 P7 修复\n必须先 P10 复审 -> 再 P12 重验"]

    Where -->|"已完成功能（main）"| Cond{"同时满足 4 个小修复条件？"}
    Cond -->|"是"| Hotfix["P16 小修复（红->绿回归测试）\n全量+冒烟 -> 切回在研分支 merge main"]
    Cond -->|"否 / 中途超界"| NewFeat["立即撤回 -> P15 在 backlog 新建功能\n（不重开已完成功能）"]
```

| 问题场景 | 核心约束 |
|---|---|
| **任务内报错** | 同一问题连续 **3 次**未解立即熔断转“阻塞”，不死磕消耗上下文 |
| **审查问题** | 凡变动业务逻辑（不论行数）必补单测并走 `P10 复审`；仅格式/重命名/文案等非业务改动，须由 AI 展示 diff 并询问开发者，确认不需要后才可 `P11 免复审`；期间合过 `main` 时复审结合 `git log --no-merges` 过滤无关改动 |
| **验证不通过** | 严禁删测试、放宽断言或改写 AC；缺条件无法验证项由人决定补条件或接受为遗留并追加进度行 |
| **已完成功能 Bug** | **4 条件缺一不可**：不改表/接口/协议/配置、不改 AC、改少数文件、能写复现回归测试 |

---

### 4. 如何协作（人机边界、多工具自适应与脚本兜底）

```mermaid
flowchart LR
    subgraph Human["人（决策与把关）"]
        H1["唯一确认权：草稿 -> 已确认"]
        H2["拍板权：答复逐题提问 / 裁决建议与遗留"]
        H3["最终验收权：试用、防复发复盘并确认合并"]
    end

    subgraph AI["AI（按工具能力自动适配，零碰壁降级）"]
        A1["开发主会话：可自主推进机械任务，高风险变更硬暂停"]
        A2["子代理优先（支持时）：隔离调研 / 跑测试 / 只读审查"]
        A3["优雅回退（不支持时）：主会话安静模式 + 人工新开审查会话"]
    end

    subgraph Gate["脚本门禁（机器强制兜底）"]
        G1["pre-commit + commit-msg\n格式 / backlog / 分支 / spike / Fxxx 编号"]
        G2["scripts/project-checks.sh（项目外部扩展）\n项目红线扫描 + 快速验证"]
    end

    Human <-->|"逐题提问（一题一弹）\n或 .swf.local.md"| AI
    AI -->|"每次 commit 自动触发"| Gate
```

- **不同开发者与模型零碰壁适配**：项目内开发者使用的 IDE/模型能力各异。AI 先读根目录个人配置 `.swf.local.md`（由 `init.sh` 按 [local.example.md](local.example.md) 自动生成，不入 Git），未配置时默认 `auto`——**先自检当前工具列表再决定是否派子代理**，绝不盲目试错报错：
  - **调研 / 跑测试 / 独立审查**：支持子代理时隔离上下文防长日志污染；不支持时静默回退为主会话精准搜索、安静参数截断日志，进入审查时在**同一次回复**中直接给出两选一（回复“是”当前会话审 / 另开会话复制附好的 P10 提示词，并提醒完成后回本会话告知审查或复测是否通过）。
  - **并行热修 / 审查**：个人偏好开启 `worktree: on` 时使用 `git worktree` 隔离目录，默认保持单目录零心智负担。
- **防污染与自进化**：同一问题连续 2 次纠偏未达预期强制 `P14` 收尾重置上下文（并记入 `## 已排除尝试`）；每个功能验收时用 1 行“防复发复盘”把踩过的坑沉淀为 `docs/project.md` 红线或钩子检查。

> [!TIP]
> **主干保护分支适配**：默认面向单人或小团队 + AI 串行开发；若仓库启用了 `main` 分支保护（要求 PR/MR + CI），只需将 **P13 合并** 改为提 PR 合并后再更新 backlog、将 **P16 小修复** 改为从 `main` 拉短分支 `fix/Fxxx` 提 PR，其余流程完全不变。
