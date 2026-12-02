# Super Intelligence Workflow（SWF）总览

SWF 是一套给“单人或小团队 + AI”用的阶段化开发流程：先把需求、技术方案、功能清单定下来，再一个功能一个功能地完成“起草 → 开发 → 审查 → 验证 → 验收”。流程的状态全部记在 Git 仓库的文档里，换会话、换人、换 AI 工具都能接着做；关键规则由 Git 钩子强制检查。

本目录 `swf/`、项目根目录的 [AGENTS.md](../AGENTS.md)，以及各工具目录里的转发文件 [.claude/CLAUDE.md](../.claude/CLAUDE.md)（Claude Code）、`.gemini/settings.json`（Gemini CLI）是通用文件，升级时整体覆盖。根目录只放 `AGENTS.md` 一个规则文件，Codex、Cursor、Copilot 等工具直接读它；其他不会自动加载 `AGENTS.md` 的工具，在它自己的配置目录里仿照放一个转发文件即可。项目自己的文件（`docs/`、`scripts/project-checks.sh`、`.swf.local.md`、`.claude/settings.json`）由 `sh swf/bin/init.sh` 生成在它们之外，升级不会动。

## 文件一览

`swf/` 按用途分成几组：

```
swf/
├─ README.md    本文件：流程总览
├─ flow.html    流程演示，用浏览器打开
├─ VERSION      SWF 版本号
├─ bin/         脚本
├─ hooks/       提交钩子
├─ prompts/     P0–P17 提示词
└─ guide/       细则手册
```

**给人看的**（只在 SWF 仓库里，接入的项目不带这两个文件）

| 文件 | 是什么 | 什么时候用 |
|---|---|---|
| [README.md](README.md) | 流程总览（本文件） | 想了解整个流程、术语和文件归属时 |
| [flow.html](flow.html) | 流程演示（从空文件夹到第一个功能合并的分步动画） | 想直观了解一个功能怎么走、哪几步要你出手时，用浏览器打开；AI 不需要读 |

**脚本：`bin/`**

| 文件 | 是什么 | 什么时候用 |
|---|---|---|
| [bin/status.sh](bin/status.sh) | 进度检查（只读） | 每个会话开始时运行，输出阶段、下一步和一行进度 |
| [bin/approve.sh](bin/approve.sh) | 记录开发者的批准 | 四类关键确认时由 AI 运行，开发者确认后写入 `docs/approvals/` 并完成状态变更 |
| [bin/init.sh](bin/init.sh) | 初始化脚本 | 接入时自动运行；新克隆仓库后也运行一次，生成项目目录并启用钩子（可重复运行） |
| [bin/doctor.sh](bin/doctor.sh) | 一键体检（只读） | 出现异常、换电脑或换工具后运行，逐项给出修复办法 |
| [bin/version.sh](bin/version.sh) | 查看版本（只读） | 想知道项目和各工具 Skill 的版本、是否需要升级时运行 |
| [bin/guide.sh](bin/guide.sh) | 只输出按需参考手册中的一节（只读） | 只需要某一节时运行，如 `sh swf/bin/guide.sh 9.5` |
| [bin/check-feature.sh](bin/check-feature.sh) | 开发前文档检查（只读） | 功能文件写完、开发者确认（P6）之前运行：`sh swf/bin/check-feature.sh Fxxx` |
| [bin/export-questions.sh](bin/export-questions.sh) | 导出待需求方答复的清单（只读） | 要把待确认事项发给需求方时运行 |
| [bin/approval-hash.sh](bin/approval-hash.sh) | 计算内容指纹（只读） | 由批准、钩子和进度检查调用，不用手动运行 |
| [bin/sh.ps1](bin/sh.ps1) | Windows PowerShell 下运行 `.sh` 脚本的包装 | PowerShell 找不到 `sh` 时，如 `powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/status.sh` |

**规则与提示词：`hooks/`、`prompts/`、`guide/`**

| 文件 | 是什么 | 什么时候用 |
|---|---|---|
| [AGENTS.md](../AGENTS.md) | 常驻规则（在项目根目录，AI 每次会话自动加载） | 每个会话都会读 |
| [hooks/pre-commit](hooks/pre-commit) | 提交前检查钩子 | 每次提交自动运行，并调用项目的 `scripts/project-checks.sh`（只改 `docs/` 的提交不调用） |
| [hooks/commit-msg](hooks/commit-msg) | 提交说明检查钩子 | 在 `feat/Fxxx` 上提交时，要求提交说明包含 `Fxxx` |
| [prompts/](prompts/) | P0–P17 各一个文件，索引是 [prompts/README.md](prompts/README.md) | 平时由 AI 自动选用；不支持 Skill 的工具复制使用（只读当前那一份） |
| [guide/](guide/) | 按需参考手册，索引是 [guide/README.md](guide/README.md)：`hooks.md`（§8 钩子规范与 `pre-commit` 拦截明细）、`confirm.md`（§9.4–§9.5 弹框差异与 `approve.sh` 细则）、`routing.md`（§10 人工路由规则）；各步骤细则与模板已内联到对应 `prompts/Px.md` | 仅遇对应少见场景时用 `guide.sh` 按节读取 |
| [guide/local.example.md](guide/local.example.md) | 个人配置的模板 | `init.sh` 据此生成 `.swf.local.md`（不入 Git） |

## 常用术语

| 术语 | 含义 |
|---|---|
| **AC** | 验收标准（Acceptance Criteria），功能文件 `## 验收标准` 下的编号条目（AC1、AC2……） |
| **Fxxx / T1…Tn** | 功能编号（如 `F001`），以及功能拆出的开发任务编号（如 `T1`、`T2`） |
| **P0–P17** | 提示词编号，对应 [prompts/](prompts/) 中同名文件的指令；用自然语言说出同样的意思也可以 |
| **backlog** | 功能清单 `docs/backlog.md`，功能的排期和状态只记在这里 |
| **spike/** | 探索代码目录，用来试验陌生的协议或算法；已被 `.gitignore` 忽略，不入 Git |
| **冒烟测试** | 启动系统（或对着测试环境）按 AC 编号逐条自动检查，只输出“ACx 通过 / 不通过”；可选，技术方案里按项目条件决定做不做 |
| **merge --no-ff** | 非快进合并：功能分支合回 `main` 时保留一个合并节点，便于追溯和按功能回滚 |
| **PR / MR** | Pull Request / Merge Request；`main` 启用分支保护时用它合并 |

---

## 一、整体阶段

项目分两段：**一次性的启动（阶段 A–D，都在 `main` 上）**，和**按功能循环的开发（阶段 E，`main` 加 `feat/Fxxx`）**。

```mermaid
flowchart LR
    A["<b>A 准备材料</b><br/>init.sh 初始化"] --> B["<b>B 梳理需求</b><br/>open-questions.md"]
    B --> C["<b>C 技术方案</b><br/>project.md"]
    C --> D["<b>D 功能清单</b><br/>backlog.md"]
    D --> E["<b>E 功能开发</b><br/>一次只做一个功能"]
    E -->|下一个功能| E

    classDef setup fill:#EEF4FF,stroke:#4C7BF4,color:#1F2A44
    classDef build fill:#ECFDF3,stroke:#22A06B,color:#14532D
    class A,B,C,D setup
    class E build
```

> [!TIP]
> **已有项目**也走 A–E，只是 B、C、D 的范围按接下来要做的事来定：需求只梳理这次要做的；技术方案沿用现有技术栈，只记代码看不出来的命令、规范、红线、测试层级和生产环境权限；功能清单只列要做的事（含优化老代码）。已经做完的部分不整理，需要时直接读代码。

> [!NOTE]
> 阶段 B、C、D 的每份文档，都要由 AI 带开发者审阅；最后 AI 运行 `sh swf/bin/approve.sh docs/xxx.md`，把待确认内容的摘要原样给开发者看，开发者在对话里确认后记录批准，脚本在同一次提交里把状态从“草稿”改为“已确认”，进入下一阶段（四类关键确认都这样做；也可以设成更严格的窗口批准，见 `swf/guide/confirm.md` §9.5）。

---

## 二、功能的状态

功能状态**只记录**在 `main` 的 `docs/backlog.md` 中，按下面的方向流转：

```mermaid
stateDiagram-v2
    direction LR
    [*] --> 未开始
    未开始 --> Active: P5 起草

    state "进行中（同一时间只有 1 个）" as Active {
        direction LR
        设计中 --> 待确认: 写完功能文件
        待确认 --> 开发中: P6 确认并建分支
    }

    Active --> 阻塞: 卡住 / 等外部答复
    阻塞 --> Active: P15 登记答复，P9 恢复
    Active --> 已完成: P13 验收并合并回 main
    已完成 --> Active: P17 返工（重开原功能）
    已完成 --> [*]
```

- **一次写完**：P5 一次写完功能文件，直接进入“待确认”；只有中途要结束会话时，才先存为“设计中”，下次用 P5 续写。
- **阻塞功能不阻塞全局**：标为“阻塞”后不计入进行中的功能，可以马上去做下一个“未开始”的功能；恢复时回到阻塞前的状态，不跳过人工确认。
- **已完成的怎么改**：合并到 `main` 之后发现小问题，走 P16 小修复；实现偏离方案、验证不实这类问题，走 P17 重开原功能返工（改回“开发中”，从执行任务重走，重新审查和验收）；需求本身变了，走 P15 在 backlog 中新建功能。

---

## 三、一个功能的协作过程

一个功能从起草到合并，由**开发者**、**开发会话**、**审查子代理**（不能派子代理时由开发会话以审查人视角审查）和 **Git / 钩子**配合完成：

```mermaid
sequenceDiagram
    autonumber
    actor Human as 开发者
    participant Dev as 开发会话
    participant Rev as 审查会话
    participant Git as Git / 钩子

    rect rgba(76, 123, 244, 0.10)
        Note over Human,Git: ① 起草与确认（main）
        Human->>Dev: P5 起草功能文件
        Dev-->>Human: 逐题提问，每题附推荐答案
        Human->>Dev: 逐题选择
        Dev->>Dev: 开发前文档检查（check-feature.sh）
        Dev->>Git: 提交功能文件，backlog 改为“待确认”
        Human->>Dev: P6 看过待确认内容的摘要后确认
        Dev->>Git: backlog 改为“开发中”，拉出 feat/Fxxx
    end

    rect rgba(34, 160, 107, 0.10)
        Note over Human,Git: ② 完成任务（feat/Fxxx，批准后自动连续执行）
        loop 每个未勾选的任务
            Dev->>Dev: P7 编码，跑快速验证
            Dev->>Git: 勾选任务并提交（触发 pre-commit）
        end
    end

    rect rgba(245, 158, 11, 0.10)
        Note over Human,Git: ③ 独立审查与修复（自动推进，需要确认时才停）
        Dev->>Rev: P10 初审（默认只读子代理；不能派时当前会话以审查人视角）
        Rev-->>Dev: 只读 diff，带回问题表与“AC 核对”表
        Dev->>Git: 写入审查记录并提交
        opt 审查发现问题
            Dev->>Dev: P11 逐条核实（有不成立或要改方案的，请开发者决定）
            Dev->>Git: P7 修复并提交
            alt 涉及多个文件、接口或设计
                Dev->>Rev: P10 复审（只审新改动）
            else 只改一处逻辑（补复现测试并验证通过），或只改格式、文案
                Dev->>Git: 自查后登记免复审，写明理由
            end
        end
    end

    rect rgba(139, 92, 246, 0.10)
        Note over Human,Git: ④ 实际验证与验收合并
        Dev->>Dev: P12 实际验证（全量验证，加上选定的冒烟测试、手工验证；有子代理时全量验证在审查期间并行跑完）
        alt 有 AC 不通过
            Dev->>Git: 新增修复任务，回到 ② → 按需复审 → 重新验证（手工只重做受影响的 AC）
        else 全部通过（含开发者接受的遗留）
            Dev->>Git: 同一次提交写验收报告，附上合并摘要，停下等开发者试用
            alt 试用发现问题
                Dev->>Git: 进度追加“试用反馈”，加任务，回到 ② → 按需复审 → 重新验证
            else 试用通过
                Human->>Dev: 试用通过，看过摘要后确认合并
                Dev->>Git: merge --no-ff 回 main，标“已完成”，删除分支
            end
        end
    end
```

---

## 四、四道质量关

```mermaid
flowchart LR
    L1["<b>① 提交前检查</b><br/>pre-commit 钩子<br/>格式、分支、spike、项目红线"] --> L2["<b>② 任务快速验证</b><br/>每个任务都跑<br/>只测改动的部分"]
    L2 --> L3["<b>③ 独立代码审查</b><br/>P10，只读子代理或当前会话只读审查<br/>AC、红线、逻辑、单测"]
    L3 --> L4["<b>④ 实际验证</b><br/>P12，全量验证<br/>选了冒烟测试时已完成的 AC 一起跑"]

    classDef gate fill:#FFF7E6,stroke:#F59E0B,color:#5C3B00
    class L1,L2,L3,L4 gate
```

---

## 五、关键机制

### 1. 怎样接着做（换会话、换人、换工具不丢进度）

流程不依赖聊天记录，而是把状态记在 Git 仓库的三层文件里。换会话或换工具时，按下面的顺序接力：

```mermaid
sequenceDiagram
    participant Old as 旧会话
    participant Repo as Git 仓库
    participant New as 新会话 / 新工具

    rect rgba(76, 123, 244, 0.10)
        Note over Old,Repo: 收尾（P14）
        Old->>Old: 跑快速验证（不通过就撤回，不留坏代码）
        Old->>Repo: 覆写“交接”，补全“已排除尝试”，提交
    end

    rect rgba(34, 160, 107, 0.10)
        Note over Repo,New: 新会话开始（P0 + P8）
        New->>Repo: 运行 status.sh（Claude Code 可由会话启动钩子自动运行）
        Repo-->>New: 阶段、下一步、一行进度、进行中的功能与任务情况
        New->>Repo: P8 切到 feat/Fxxx，读“交接”和“已排除尝试”，跑快速验证
        New->>New: 基线正常，继续 P7
    end
```

| 层级 | 记在哪里 | 记什么 | 用来判断 |
|---|---|---|---|
| **项目阶段** | `main` 上 `open-questions.md`、`project.md`、`backlog.md` 的前 10 行 | `状态：草稿` 或 `状态：已确认` | 处于阶段 A–D 中的哪一个，还是 E |
| **功能状态** | `main` 上 `docs/backlog.md` 的“状态”列（只在这里改） | 6 种状态之一 | 阶段 E 中哪个功能在进行 |
| **任务进展** | `feat/Fxxx` 上的 `docs/features/Fxxx-slug.md` | 任务勾选、进度的最后一行、交接、审查记录 | 开发进行到哪一步 |

### 2. 怎样迭代（两条分支各管各的）

`main` 管全局的事实（需求答复、功能排期、已验收的代码），`feat/Fxxx` 管单个功能内部的循环（任务、方案变更、新约定）：

```mermaid
flowchart LR
    subgraph Main["main：全局事实"]
        M1["P15 登记答复<br/>open-questions.md"]
        M2["排期与状态<br/>backlog.md"]
        M3["已验收的代码与文档"]
    end

    subgraph Feat["feat/Fxxx：单个功能"]
        F1["P7 逐个完成任务<br/>每个任务一次提交"]
        F2["中途改方案<br/>标“待确认”，确认后继续"]
        F3["P13 写回新约定<br/>project.md"]
        F1 --> F2 --> F3
    end

    M2 -->|P6 拉出分支| F1
    M1 -.->|"P9 / P16 同步<br/>git merge main"| F1
    F3 -->|"P13 验收通过<br/>merge --no-ff"| M3

    classDef main fill:#EEF4FF,stroke:#4C7BF4,color:#1F2A44
    classDef feat fill:#ECFDF3,stroke:#22A06B,color:#14532D
    class M1,M2,M3 main
    class F1,F2,F3 feat
```

- **任务粒度（P5 / P7）**：每个任务都能单独验证，每个任务一次提交；按层或模块拆，同一模块的同类工作合成一个任务，一个功能一般 3–5 个；每个任务只跑快速验证或本任务相关的测试，全量验证留给实际验证；能自动化验证的 AC 要有对应的测试或冒烟检查，和实现写在同一个任务里、一起运行，不要求先跑出失败；修复缺陷时，先写能复现问题的测试并确认它失败。
- **审查只读代码（P10）**：审查人不重跑全量构建和测试，测试是否通过以各任务的验证和实际验证为准；怀疑某个用例时只单独跑那一个。
- **方案随开发调整**：开发中需要改方案或需求变了，就停下来，在 `feat/Fxxx` 上修订功能文件，在“变更记录”中标注“（待确认）”，你同意后 AI 运行 `sh swf/bin/approve.sh Fxxx --change` 把待确认的变更给你看，你确认后脚本记录批准并改为“（已确认）”，再继续；不把 backlog 退回“待确认”。
- **约定与答复分开**：开发中形成的新工程约定，随功能分支在 P13 写进 `docs/project.md`；外部答复一律走 P15，在 `main` 上更新 `docs/open-questions.md`，避免合并冲突。

### 3. 发现问题怎么办（按场景分流）

不同阶段发现的问题，按大小走不同的路，既不让小改动走重流程，也不让核心逻辑绕过测试和审查：

```mermaid
flowchart TD
    Bug(["发现问题"]) --> Where{"在哪个阶段？"}

    Where -->|编码中（P7）| Fix1["当场修复，跑快速验证"]
    Fix1 -->|连续 3 次没解决| Blk["标为阻塞，停下汇报"]

    Where -->|代码审查（P10）| Fix2["P11 决策，加任务，P7 修复"]
    Fix2 --> Biz{"修复的范围？"}
    Biz -->|多个文件、接口或设计| ReRev["补测试 → P10 复审 → P12"]
    Biz -->|只改一处逻辑| Self["补复现测试并验证 → 自查<br/>→ 免复审 → P12"]
    Biz -->|只改格式、文案，或只改测试与验证脚本| Skip["免复审（写明理由）→ P12"]

    Where -->|实际验证（P12）| Fix3["不勾选 AC，加任务修复<br/>按需复审，再重新验证<br/>（手工只重做受影响的 AC）"]
    Where -->|试用中、还没合并（P13）| Fix4["进度追加“试用反馈”<br/>加任务 → 按需复审 → 重新验证"]

    Where -->|已完成的功能| Cond{"同时满足<br/>4 项小修复条件？"}
    Cond -->|是| Hotfix["P16 小修复<br/>先写复现测试再修复"]
    Cond -->|否，方案与 AC 基本不变| Rework["P17 返工<br/>重开原功能，从 P7 重走"]
    Cond -->|否，需求变了| NewFeat["撤回改动<br/>P15 新建功能"]

    classDef stop fill:#FEF2F2,stroke:#EF4444,color:#7F1D1D
    classDef ok fill:#ECFDF3,stroke:#22A06B,color:#14532D
    class Blk,NewFeat stop
    class ReRev,Self,Skip,Hotfix,Rework,Fix4 ok
```

| 场景 | 关键约束 |
|---|---|
| **编码中报错** | 同一问题连续 **3 次**没解决就转为“阻塞”，避免无效重试消耗上下文 |
| **审查发现问题** | 改动了业务逻辑就要补测试；涉及多个文件、接口、数据结构或设计的走 P10 复审；只改一处逻辑（补充了复现测试并验证通过）、只改格式、命名、文案，或只改测试与验证脚本（没动业务代码和配置）的，AI 自查后登记免复审并写明理由（只改测试与验证脚本时 `status.sh` 的 `fix_scope` 会直接提示），你有异议可以要求复审；期间合并过 `main` 时，复审用 `git log --no-merges` 排除无关改动 |
| **验证不通过** | 不得删测试、放宽断言或改写 AC；缺少条件无法验证的项，由开发者决定补条件还是接受为遗留；补条件需要改代码时，先建任务、复审，再验证（只补测试或验证脚本的免复审）；重新验证时自动化部分整套重跑，手工验证只重做 `status.sh` 的 `reverify_ac`，其余沿用上次证据 |
| **试用发现问题（合并前）** | 进度追加“试用反馈：第 N 次”，之前的审查、验证记录和验收报告都保留；开发者指出的问题不记成“代码审查” |
| **所有记录** | 功能文件的进度、审查记录、验证记录、验收报告、问题、变更记录只追加，`pre-commit` 逐项比对上一次提交 |
| **已完成功能的问题** | **4 项条件缺一不可**：不改表结构、接口、协议和配置；不改 AC；只改少数文件；能写出复现问题的回归测试 |

### 4. 人、AI 与脚本的分工

```mermaid
flowchart TB
    subgraph Human["开发者：决策与把关"]
        direction LR
        H1["确认文档：草稿 → 已确认"]
        H2["回答提问，决定建议与遗留"]
        H3["试用验收，确认合并"]
    end

    subgraph AI["AI：按工具能力选择做法"]
        direction LR
        A1["批准后连续推进到验收报告<br/>遇到确认节点停下"]
        A2["有子代理时（默认）：隔离调研、测试、审查"]
        A3["没有子代理或关闭时：主会话安静运行<br/>审查也在当前会话"]
    end

    subgraph Gate["脚本：强制检查"]
        direction LR
        G1["pre-commit / commit-msg<br/>格式、backlog、单功能并发、分支、spike、记录只追加、Fxxx"]
        G2["scripts/project-checks.sh<br/>项目红线与快速检查"]
    end

    Human <-->|逐题提问与确认| AI
    AI -->|每次提交自动触发| Gate

    classDef human fill:#F5F3FF,stroke:#8B5CF6,color:#3B1D7A
    classDef ai fill:#EEF4FF,stroke:#4C7BF4,color:#1F2A44
    classDef gate fill:#FFF7E6,stroke:#F59E0B,color:#5C3B00
    class H1,H2,H3 human
    class A1,A2,A3 ai
    class G1,G2 gate
```

- **适配不同的工具**：开发者用的 IDE 和模型能力各不相同。AI 先读个人配置 `.swf.local.md`（由 `init.sh` 按 [guide/local.example.md](guide/local.example.md) 生成，不入 Git），未配置的项按 `auto` 处理（默认 `subagent: auto`，不想用子代理时改为 `off`）：**先看当前工具有没有对应能力，再决定怎么做**，不去试调用不存在的工具。
  - **调研、测试、审查**：有子代理时交给子代理，避免长日志挤占上下文；派子代理审查时主会话同时跑全量自动化验证，审查后没改代码就直接用这次结果。没有子代理或关闭时，在主会话精准检索、用安静参数在前台运行，审查在当前会话直接进行、不再询问（`review_mode: new_session` 时改为另开会话）。
  - **提问与确认**：一次一题；短问题能弹框就弹框，需要先看内容的（审阅的条目、方案表）在正文中列清楚、用编号的文字选项作答；每题都附推荐答案，没拿到答案不算同意。
  - **并行修复与审查**：在个人配置中开启 `worktree: on` 时用 `git worktree` 另开目录，默认在同一目录操作。
- **避免越改越乱**：同一问题反复纠正仍未达到预期时，建议用 P14 收尾、开新会话（并记进“已排除尝试”）；每个功能验收时写“复盘”：反复踩的坑考虑做成 `docs/project.md` 中的红线或钩子检查；没起作用或碍事的规则也提出来，项目自己的删改，SWF 的反馈给 SWF 维护者。

> [!TIP]
> **`main` 启用了分支保护时**：默认面向单人或小团队与 AI 串行开发。如果仓库要求通过 PR / MR（以及 CI）合并，只需把 **P13 合并** 改为提 PR、合并后再更新 backlog，把 **P16 小修复** 改为从 `main` 拉短分支 `fix/Fxxx` 提 PR，其余流程不变。
