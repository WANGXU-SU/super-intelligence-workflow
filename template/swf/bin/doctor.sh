#!/bin/sh
# SWF 一键体检（只读）：检查项目接入、钩子、换行符、转发文件、Skill 安装与会话钩子，逐项给出修复办法。
# 用法：sh swf/bin/doctor.sh        Windows PowerShell：powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/doctor.sh
# 每行以 "doctor: " 开头：ok / warn（建议处理）/ error（必须处理）；存在 error 时退出码为 1。

set -u

ERR=0
WARN=0
ok() { printf 'doctor: ok    %s\n' "$1"; }
warn() { printf 'doctor: warn  %s\n' "$1"; WARN=$((WARN + 1)); }
err() { printf 'doctor: error %s\n' "$1"; ERR=$((ERR + 1)); }

# 1. 项目根目录与接入文件
TOP=$(git rev-parse --show-toplevel 2>/dev/null) || {
  err "当前目录不是 Git 仓库 → 在项目根目录运行 sh swf/bin/init.sh（会执行 git init）"
  exit 1
}
cd "$TOP" || exit 1
ok "Git 仓库：$TOP"

if [ -f swf/VERSION ]; then
  PV=$(tr -d '\r\n' < swf/VERSION)
  ok "swf/ 已接入，版本 $PV"
else
  err "缺少 swf/ → 调用 swf-1-session 自动接入，或在 SWF 仓库运行 install/install.sh <项目目录>"
  PV=unknown
fi

if [ -f AGENTS.md ] && grep -q 'Super Intelligence Workflow' AGENTS.md; then
  ok "AGENTS.md 为 SWF 规则"
elif [ -f AGENTS.md ]; then
  err "AGENTS.md 不是 SWF 规则 → 手动合并，或在 SWF 仓库运行 install.sh --force（会先备份）"
else
  err "缺少 AGENTS.md → 调用 swf-1-session 自动接入"
fi

# 各工具的转发放在自己的目录里：Claude Code 读 .claude/CLAUDE.md（根目录 CLAUDE.md 转发了也算），Gemini CLI 按 .gemini/settings.json 读 AGENTS.md
if grep -qF '@../AGENTS.md' .claude/CLAUDE.md 2>/dev/null; then
  ok ".claude/CLAUDE.md 已转发 AGENTS.md"
elif grep -qF '@AGENTS.md' CLAUDE.md 2>/dev/null; then
  ok "根目录的 CLAUDE.md 已转发 AGENTS.md"
elif [ -f .claude/CLAUDE.md ]; then
  warn ".claude/CLAUDE.md 未转发 AGENTS.md → 在其中加一行 @../AGENTS.md"
else
  warn "缺少 .claude/CLAUDE.md → Claude Code 不会自动加载 AGENTS.md；重跑安装即可生成"
fi
if grep -qF 'AGENTS.md' .gemini/settings.json 2>/dev/null; then
  ok ".gemini/settings.json 已加载 AGENTS.md"
elif [ -f .gemini/settings.json ]; then
  warn ".gemini/settings.json 没有加载 AGENTS.md → 在 context.fileName 中加入 \"AGENTS.md\""
else
  warn "缺少 .gemini/settings.json → Gemini CLI 不会自动加载 AGENTS.md；重跑安装即可生成"
fi

# 1.1 main 分支：核心文档、功能分支的起点与合并都以 main 为准
CUR=$(git symbolic-ref --short HEAD 2>/dev/null || echo "")
if git rev-parse --verify -q refs/heads/main >/dev/null || [ "$CUR" = "main" ]; then
  ok "main 分支存在"
else
  warn "仓库没有 main 分支（当前为 ${CUR:-分离的 HEAD}），SWF 的核心文档、功能分支与合并都以 main 为准 → 经团队同意后改名，如 git branch -m ${CUR:-<分支>} main（远程仓库与分支保护同步调整）"
fi

# 2. 提交钩子
HP=$(git config core.hooksPath 2>/dev/null || echo "")
if [ "$HP" = "swf/hooks" ]; then
  ok "提交钩子已启用（core.hooksPath = swf/hooks）"
else
  err "提交钩子未启用（core.hooksPath = ${HP:-未设置}）→ 运行 sh swf/bin/init.sh"
fi
for h in swf/hooks/pre-commit swf/hooks/commit-msg; do
  if [ ! -f "$h" ]; then
    err "缺少 $h → 重跑安装恢复 swf/"
    continue
  fi
  case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*) ;;
    *) [ -x "$h" ] || err "$h 没有可执行权限，Git 会跳过该钩子 → 运行 sh swf/bin/init.sh" ;;
  esac
  HMODE=$(git ls-files -s -- "$h" 2>/dev/null | awk '{ print $1; exit }')
  if [ -n "$HMODE" ] && [ "$HMODE" != "100755" ]; then
    warn "$h 在 Git 索引中权限为 $HMODE（非 100755），macOS/Linux 克隆后 chmod 会弄脏工作区 → 运行 git update-index --chmod=+x swf/hooks/pre-commit swf/hooks/commit-msg swf/bin/*.sh scripts/project-checks.sh 并提交"
  fi
done

# 3. 换行符：脚本与钩子含 CRLF 时，sh 会报错或静默失效
CRLF=""
for f in swf/hooks/pre-commit swf/hooks/commit-msg swf/bin/*.sh scripts/project-checks.sh; do
  [ -f "$f" ] || continue
  # 用字节数比较判断是否含 CR（部分 grep 在 Windows 上会忽略 CR）
  if [ "$(LC_ALL=C tr -d '\r' < "$f" | wc -c)" -ne "$(wc -c < "$f")" ]; then CRLF="$CRLF $f"; fi
done
if [ -n "$CRLF" ]; then
  err "以下脚本含 Windows 换行符（CRLF）：$CRLF → 确认 .gitattributes 有 '*.sh text eol=lf' 与 'swf/hooks/* text eol=lf'，再执行 git add --renormalize . 并重新检出"
else
  ok "脚本与钩子均为 LF 换行"
fi
# 文件里缺了哪些整行（去掉行尾回车后按原文比较）；一个 awk 查完一个文件，文件不存在时全部算缺
# missing_lines <文件> <行>...
missing_lines() {
  _mf=$1; shift
  [ -f "$_mf" ] || _mf=/dev/null
  WANT=$(printf '%s\n' "$@") awk 'BEGIN { n = split(ENVIRON["WANT"], w, "\n") }
    { sub(/\r$/, ""); have[$0] = 1 }
    END { for (i = 1; i <= n; i++) if (w[i] != "" && !(w[i] in have)) print w[i] }' "$_mf"
}
# 用 here-document 读结果（不用管道），warn 的计数才留在当前 shell 里
MISS=$(missing_lines .gitattributes '*.sh text eol=lf' 'swf/hooks/* text eol=lf')
while IFS= read -r rule; do
  [ -z "$rule" ] || warn ".gitattributes 缺少规则 \"$rule\" → 运行 sh swf/bin/init.sh 补齐"
done <<EOF
$MISS
EOF
MISS=$(missing_lines .gitignore 'spike/' '.swf.local.md' '.claude/settings.local.json' '*.swf-bak' 'swf.swf-bak/')
while IFS= read -r ign; do
  [ -z "$ign" ] || warn ".gitignore 缺少 \"$ign\" → 运行 sh swf/bin/init.sh 补齐"
done <<EOF
$MISS
EOF

# 4. 项目配套文件
[ -f scripts/project-checks.sh ] && ok "scripts/project-checks.sh 存在" || warn "缺少 scripts/project-checks.sh → 运行 sh swf/bin/init.sh 生成骨架"
[ -f .swf.local.md ] && ok ".swf.local.md 存在（本机个人配置）" || warn "缺少 .swf.local.md → 运行 sh swf/bin/init.sh 生成（未生成时按 auto 处理）"

# 4.1 docs/project.md §4 引用的脚本必须真的存在：否则实际验证时容易私自替换命令，“冒烟测试”名存实亡
if [ -f docs/project.md ]; then
  SCRIPTS=$(LC_ALL=C tr -d '\r' < docs/project.md \
    | awk '/^```/ { fc = !fc } !fc && /^## 4(\.|、|．| )/ { f = 1; next } !fc && /^## / { f = 0 } f' \
    | grep -o '`[^`]*`' | tr -d '`' | tr ' \t;|&' '\n\n\n\n\n' \
    | grep -E '^(\./)?[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)*\.(sh|ps1|cmd|bat|py)$' | sed 's#^\./##' | sort -u || true)
  MISSING=""
  for s in $SCRIPTS; do [ -f "$s" ] || MISSING="$MISSING $s"; done
  if [ -n "$MISSING" ]; then
    warn "docs/project.md §4 引用的脚本不存在：${MISSING# } → 在脚手架功能（或补齐验证命令的功能）中建出来，或经开发者确认后修改 §4；实际验证不得私自替换命令"
  elif [ -n "$SCRIPTS" ]; then
    ok "docs/project.md §4 引用的脚本都存在"
  fi
  # 4.2 §4 要有一键启动整个系统的命令（swf/prompts/P2.md）：没有它，冒烟测试与手工验证只能临时起停服务，验证容易中途中断
  S4=$(LC_ALL=C tr -d '\r' < docs/project.md | awk '/^```/ { fc = !fc } !fc && /^## 4(\.|、|．| )/ { f = 1; next } !fc && /^## / { f = 0 } f')
  if [ -n "$S4" ]; then
    if printf '%s\n' "$S4" | grep -Eq '^[-*] +(\*\*)?(一键)?启动'; then
      ok "docs/project.md §4 有一键启动命令"
    else
      warn "docs/project.md §4 没有“启动”一行（一键启动整个系统的命令）→ 在脚手架功能（或补齐验证命令的功能）中补上并写进 §4，实际验证要按它启动系统"
    fi
  fi
fi

# 5. status.sh 能否正常给出进度
if [ -f swf/bin/status.sh ]; then
  OUT=$(sh swf/bin/status.sh 2>&1); RC=$?
  SUM=$(printf '%s\n' "$OUT" | sed -n 's/^summary: //p' | head -n 1)
  if [ "$RC" -eq 0 ] && [ -n "$SUM" ]; then
    ok "status.sh 正常：$SUM"
  else
    err "status.sh 运行异常（退出码 $RC）→ 原始输出：$(printf '%s' "$OUT" | tail -n 3 | tr '\n' ' ')"
  fi
fi

# 6. 用户级 Skill 安装与版本（各工具读取的目录）
skill_version() {
  # 链接安装读仓库的 VERSION，复制安装读附带发布包的 VERSION
  d=$1
  if [ -f "$d/swf-dist/VERSION" ]; then tr -d '\r\n' < "$d/swf-dist/VERSION"; return; fi
  real=$(cd "$d" 2>/dev/null && pwd -P) || return
  [ -f "$real/../../VERSION" ] && tr -d '\r\n' < "$real/../../VERSION"
}
FOUND=0
if [ -n "${HOME:-}" ]; then
  for udir in "$HOME/.claude/skills" "$HOME/.agents/skills" "$HOME/.cursor/skills" "$HOME/.copilot/skills"; do
    [ -d "$udir/swf-1-session" ] || continue
    FOUND=1
    N=$(ls -d "$udir"/swf-[1-6]-* 2>/dev/null | wc -l | tr -d ' ')
    SV=$(skill_version "$udir/swf-1-session")
    MODE=复制
    [ -L "$udir/swf-1-session" ] && MODE=链接
    if [ "$N" -ne 6 ]; then
      warn "$udir 只有 $N 个 SWF Skill → 在 SWF 仓库重跑 install --user"
    elif [ -n "$SV" ] && [ "$PV" != "unknown" ] && [ "$SV" != "$PV" ]; then
      warn "$udir：6 个 Skill（$MODE），Skill 版本 $SV 与项目版本 $PV 不同 → 调用 swf-1-session 按提示升级（或重装 Skill）"
    else
      ok "$udir：6 个 Skill（$MODE${SV:+，版本 $SV}）"
    fi
  done
fi
[ "$FOUND" -eq 1 ] || warn "未在用户级目录找到 SWF Skill（如用项目级或插件安装可忽略）→ 在 SWF 仓库运行 install --user"

# 7. Claude Code 会话启动钩子（可选）
if [ -n "${HOME:-}" ] && grep -q 'session-start.sh' "$HOME/.claude/settings.json" 2>/dev/null; then
  ok "Claude Code 会话启动钩子已配置"
else
  warn "未配置 Claude Code 会话启动钩子（可选）→ 配置方法见 SWF 仓库 README“会话启动钩子”"
fi

printf 'doctor: 完成：%s 项需处理（error），%s 项建议处理（warn）\n' "$ERR" "$WARN"
[ "$ERR" -eq 0 ]
