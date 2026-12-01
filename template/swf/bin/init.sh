#!/bin/sh
# 阶段 A 的初始化脚本：新项目、已有项目、新克隆的仓库都可以放心重复运行。
# 作用：在 swf/ 之外生成项目需要的目录、脚本与本地配置，并启用提交钩子。
# 用法：sh swf/bin/init.sh

set -eu
# 以项目根目录（swf/bin/ 的上两级）为准，在子目录中运行也不会把文件生成到子目录
cd "$(dirname "$0")/../.." || exit 1

# 1. 初始化 git 仓库（存量仓库不动历史）
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git init -b main
  printf '[init] 已初始化 git 仓库（默认分支 main）\n'
fi

# 2. 一次建好项目会用到的全部目录（用不到的就空着；旧版的 --with-ui、--with-standards 参数已不需要，传了也不影响）
PROJECT_DIRS="docs/inputs/ui/exact docs/inputs/ui/reference docs/standards docs/features docs/approvals scripts"
# shellcheck disable=SC2086
mkdir -p $PROJECT_DIRS

# 3. 自动生成 docs/inputs/README.md（已存在则不覆盖）
if [ ! -f docs/inputs/README.md ]; then
  cat <<'EOF' > docs/inputs/README.md
# 需求材料

把原始需求材料放在这里，只放不改；放好后在最后的“材料说明”里登记，再调用 `swf-2-plan`（或发 `swf/prompts/P1.md`）梳理需求。
如果是自研/内部项目、没有现成需求文档，可以直接调用 `swf-2-plan`（或发 `swf/prompts/P1.md`），由 AI 通过访谈生成 `docs/inputs/requirements.md`。本文件的清单部分不要删。

## 关键信息（有现成材料时建议提供）

| 类别 | 内容 | 例子 |
|---|---|---|
| 需求 | 系统要做什么、有哪些功能、给谁用 | 需求说明书、PRD、设计方案、业务流程说明 |
| 约束 | 必须遵守的规范、对技术的限制，以及验收时的硬性指标 | 性能（并发、响应时间）/安全或等保/合规要求、必须通过的第三方测试、要交付的文档、指定技术栈或依赖限制 |
| 环境 | 部署在哪里、运行与网络条件、要对接哪些已有系统 | 部署说明、网络拓扑、已有系统的接口文档 |

## 有就放

会议纪要、需求方的答复、界面原型或截图、示例数据（如导入导出模板、接口样例）、已有系统的数据库表结构、工期与里程碑安排（只作参考，AI 不据此排期）。

## 设计图放 docs/inputs/ui/（没有前端界面就空着）

- `docs/inputs/ui/exact/`：**1:1 严格还原**（高保真定稿：布局、间距、配色与交互元素都与设计图一致，建议带功能编号命名如 `F003-login.png`）。
- `docs/inputs/ui/reference/`：**风格还原**（仅提取配色、字体、圆角与视觉语言，内容与布局按需求文档调整）。
- 线上设计稿（Figma / 蓝湖等）或大体积源文件（`.fig` / `.psd`）不入 Git，直接在下方“材料说明”登记链接并注明“1:1 还原”或“风格参考”。

## 标准与协议放 docs/standards/

行业标准、通信协议、第三方接口规范（没有就空着）。

## 不要放

- 和这个系统无关的内容：商务报价、资质证明等。整本文件里只有部分章节相关的，只放相关章节，或者在下面的“材料说明”里注明看哪几章。
- 同一份文件的多个版本：只放最新版。
- 其他项目的资料、网上搜来的参考文章、开发设计文档（放 `docs/`）。
- 密码、密钥、账号：环境说明里用“（另行提供）”代替。

文件名写清楚内容和日期，例如 `需求说明书-2026-06-29.pdf`。

## 材料说明

| 文件 / 链接 | 内容与还原要求（1:1 还原 / 风格参考） | 重点看哪些章节 / 关联功能 |
|---|---|---|
| | | |
EOF
  printf '[init] 已生成 docs/inputs/README.md\n'
fi

# 4. 自动生成项目专属检查脚本骨架 scripts/project-checks.sh（与 swf/ 解耦，已存在不覆盖）
if [ ! -f scripts/project-checks.sh ]; then
  cat <<'EOF' > scripts/project-checks.sh
#!/bin/sh
# 项目专属提交前检查扩展（由 swf/hooks/pre-commit 自动调用）
# 本文件归属当前业务项目并纳入 Git；升级通用 swf/ 目录时不会被覆盖。
# 可在工程脚手架阶段（如 F001）按 docs/project.md §5 补充项目红线扫描与轻量快速检查。
# 只改 docs/ 的提交不会调用本脚本；其余提交里，每项检查只在暂存区改到对应目录时才运行，
# 不要无条件启动 Maven / Gradle / npm 等构建工具（每次提交都要多等十几秒）。

set -eu

STAGED=$(git diff --cached --name-only 2>/dev/null || true)

# 示例：只在改了后端代码时运行后端的格式与规范检查
# if printf '%s\n' "$STAGED" | grep -Eq '^backend/.*\.java$'; then
#   mvn -f backend/pom.xml -q spotless:check checkstyle:check
# fi

# 示例：只在改了前端代码时运行前端检查
# if printf '%s\n' "$STAGED" | grep -Eq '^frontend/.*\.(ts|tsx|vue|js)$'; then
#   npm --prefix frontend run lint:check
# fi

# 示例：禁止提交某些红线写法（扫描时注意排除本脚本与测试目录）
# if git diff --cached -- src/ | grep -q 'FORBIDDEN_PATTERN'; then
#   printf '[project-checks] 命中项目红线：FORBIDDEN_PATTERN\n' >&2
#   exit 1
# fi

exit 0
EOF
  chmod +x scripts/project-checks.sh 2>/dev/null || true
  printf '[init] 已生成 scripts/project-checks.sh（项目专属门禁骨架）\n'
fi

# 5. 自动生成个人本地能力配置 .swf.local.md（不入 Git，已存在不覆盖）
if [ ! -f .swf.local.md ] && [ -f swf/guide/local.example.md ]; then
  {
    printf '# 本机个人工作流配置（由 swf/guide/local.example.md 生成，不入 Git，可自由修改）\n\n'
    sed -n '/^subagent:/,$p' swf/guide/local.example.md
  } > .swf.local.md
  printf '[init] 已生成 .swf.local.md（仅本机生效，已由 .gitignore 忽略）\n'
fi

# 6. 空目录补 .gitkeep，让它们能提交进 Git
for dir in $PROJECT_DIRS; do
  if [ -d "$dir" ] && [ -z "$(ls -A "$dir")" ]; then
    : > "$dir/.gitkeep"
  fi
done

# 7. 确保 .gitignore 包含 SWF 自己产生、不该提交的文件：探索代码 spike/、本机配置 .swf.local.md、
#    Claude Code 的本机设置 .claude/settings.local.json、安装 --force 留下的备份 *.swf-bak 与 swf.swf-bak/
#    （构建产物、IDE 文件随技术栈而定，由工程脚手架功能补齐，这里不管）
touch .gitignore
# 原文件末尾没有换行时先补一个，免得追加的规则接在最后一行后面
[ ! -s .gitignore ] || [ -z "$(tail -c 1 .gitignore)" ] || printf '
' >> .gitignore
for ign in 'spike/' '.swf.local.md' '.claude/settings.local.json' '*.swf-bak' 'swf.swf-bak/'; do
  if ! LC_ALL=C tr -d '\r' < .gitignore 2>/dev/null | grep -Fqx "$ign"; then
    printf '%s\n' "$ign" >> .gitignore
    printf '[init] 已在 .gitignore 追加 %s\n' "$ign"
  fi
done

# 8. 确保 .gitattributes 配置 LF 换行
#    .gitattributes 中后面的规则优先：通配的 “* text=auto” 插到最前面，不盖掉项目已有的规则（如 *.dat -text）；
#    两条 LF 规则追加到末尾，保证脚本与钩子始终为 LF
touch .gitattributes
if ! LC_ALL=C tr -d '\r' < .gitattributes | grep -Fqx '* text=auto'; then
  { printf '* text=auto\n'; cat .gitattributes; } > .gitattributes.swf-tmp && mv .gitattributes.swf-tmp .gitattributes
fi
[ ! -s .gitattributes ] || [ -z "$(tail -c 1 .gitattributes)" ] || printf '\n' >> .gitattributes
for rule in 'swf/hooks/* text eol=lf' '*.sh text eol=lf'; do
  if ! LC_ALL=C tr -d '\r' < .gitattributes 2>/dev/null | grep -Fqx "$rule"; then
    printf '%s\n' "$rule" >> .gitattributes
  fi
done

# 8.5 Claude Code 的项目权限：禁止用编辑工具改批准记录（AGENTS.md §1；approve.sh 由脚本写入，不受影响）
#     没有 .claude/settings.json 时生成；已有的不改，只在缺少这条规则时提示开发者自己加
if [ ! -f .claude/settings.json ]; then
  mkdir -p .claude
  cat <<'EOF' > .claude/settings.json
{
  "permissions": {
    "deny": [
      "Edit(/docs/approvals/**)",
      "Edit(docs/approvals/**)"
    ]
  }
}
EOF
  printf '[init] 已生成 .claude/settings.json（Claude Code 中禁止用编辑工具修改 docs/approvals/）\n'
elif ! grep -q 'docs/approvals' .claude/settings.json; then
  printf '[init] 提示：.claude/settings.json 已存在，未自动修改；建议在 permissions.deny 中加入 "Edit(/docs/approvals/**)" 与 "Edit(docs/approvals/**)"\n'
fi

# 9. 启用通用提交钩子
git config core.hooksPath swf/hooks
chmod +x swf/hooks/pre-commit swf/hooks/commit-msg swf/bin/init.sh swf/bin/status.sh swf/bin/check-feature.sh swf/bin/export-questions.sh swf/bin/doctor.sh swf/bin/version.sh swf/bin/approve.sh swf/bin/approval-hash.sh swf/bin/guide.sh scripts/project-checks.sh 2>/dev/null || true
printf '[init] 已启用提交钩子：core.hooksPath = swf/hooks\n'
printf '[init] 初始化完成。\n'
