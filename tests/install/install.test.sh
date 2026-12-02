#!/bin/sh
# 安装脚本测试：工具选择、目录去重、复制 / 链接模式切换。
# 安全约束：所有用例都对临时目录里的仓库副本执行，链接只指向该副本，绝不触碰本仓库。
. "$(dirname "$0")/../lib.sh"

R=$(mktemp -d) || abort "无法创建临时目录"
case "$R" in ""|"$ROOT"|"$ROOT"/*) abort "临时目录位置异常：$R" ;; esac
SRC="$R/src"
mkdir -p "$SRC" && cp -R "$ROOT/install" "$ROOT/skills" "$ROOT/template" "$ROOT/VERSION" "$ROOT/CHANGELOG.md" "$SRC/" || abort "复制仓库副本失败"
rm -rf "$SRC"/skills/*/swf-dist
INS="$SRC/install/install.sh"

# fresh：换一个新的 HOME；inst：以当前 HOME 运行安装脚本（非交互）
fresh() { export HOME="$R/home$1"; mkdir -p "$HOME"; }
inst() { sh "$INS" "$@" < /dev/null > "$R/out" 2>&1; }
count() { ls -d "$1"/swf-* 2>/dev/null | wc -l | tr -d ' '; }
is_link() { [ -L "$1" ]; }
no_dir() { [ ! -e "$1" ]; }

# 1. 非交互且未指定 --tools：默认全部，只装两个去重后的目录
fresh 1; inst --user
expect_ok "默认全部：~/.claude/skills 有 6 个 Skill" test "$(count "$HOME/.claude/skills")" = 6
expect_ok "默认全部：~/.agents/skills 有 6 个 Skill" test "$(count "$HOME/.agents/skills")" = 6
expect_ok "默认全部：不重复安装到 ~/.cursor/skills" no_dir "$HOME/.cursor/skills"
expect_ok "默认全部：不重复安装到 ~/.copilot/skills" no_dir "$HOME/.copilot/skills"

# 2. 单选各工具时装到其自身读取的目录
fresh 2; inst --user --tools cursor
expect_ok "只选 cursor 时装到 ~/.cursor/skills" test "$(count "$HOME/.cursor/skills")" = 6
expect_ok "只选 cursor 时不装 ~/.claude/skills" no_dir "$HOME/.claude/skills"
fresh 3; inst --user --tools copilot
expect_ok "只选 copilot 时装到 ~/.copilot/skills" test "$(count "$HOME/.copilot/skills")" = 6
fresh 4; inst --user --tools gemini
expect_ok "只选 gemini 时装到 ~/.agents/skills" test "$(count "$HOME/.agents/skills")" = 6
fresh 5; inst --user --tools all
expect_ok "--tools all 等同全部" test "$(count "$HOME/.agents/skills")" = 6
fresh 6
expect_fail "未知工具时报错退出" inst --user --tools vscode

# 3. 交互选择：序号多选、a 为全部、无法识别时重问
fresh 7
printf '2, 4\n' | SWF_INSTALL_PROMPT=1 sh "$INS" --user > /dev/null 2>&1
expect_ok "交互选 2,4 时装 codex 与 cursor" test "$(count "$HOME/.agents/skills")" = 6 -a "$(count "$HOME/.cursor/skills")" = 6
expect_ok "交互选 2,4 时不装 claude" no_dir "$HOME/.claude/skills"
fresh 8
printf 'x\na\n' | SWF_INSTALL_PROMPT=1 sh "$INS" --user > /dev/null 2>&1
expect_ok "交互输入无法识别后重选 a 为全部" test "$(count "$HOME/.claude/skills")" = 6 -a "$(count "$HOME/.agents/skills")" = 6

# 4. 链接模式：指向仓库副本，不在仓库里生成附带发布包，链接安装的 Skill 能自动接入项目
fresh 9; inst --user --link --tools claude
expect_ok "链接模式：Skill 目录为链接" is_link "$HOME/.claude/skills/swf-1-session"
expect_ok "链接模式：内容来自仓库" cmp -s "$HOME/.claude/skills/swf-3-feature/SKILL.md" "$SRC/skills/swf-3-feature/SKILL.md"
expect_ok "链接模式：不在仓库里生成 swf-dist" no_dir "$SRC/skills/swf-1-session/swf-dist"
mkdir -p "$R/proj" && (cd "$R/proj" && git init -q -b main)
(cd "$R/proj" && sh "$HOME/.claude/skills/swf-1-session/scripts/onboard.sh") > "$R/out" 2>/dev/null
expect_ok "链接安装的 Skill 能定位仓库并自动接入项目" grep -q '^onboard: installed' "$R/out"
# 接入时一次建好全部项目目录，空目录里有 .gitkeep，能提交进 Git
for d in docs/inputs/ui/exact docs/inputs/ui/reference docs/standards docs/features docs/approvals; do
  expect_ok "接入后已建好 $d（含 .gitkeep）" test -f "$R/proj/$d/.gitkeep"
done
expect_ok "接入后脚本在 swf/bin/" test -f "$R/proj/swf/bin/status.sh"
expect_ok "swf/ 顶层不再平铺脚本" test ! -e "$R/proj/swf/status.sh"

# 5. 链接与复制互相切换：只删链接本身，仓库副本完好
inst --user --tools claude
expect_ok "链接改为复制后仓库副本的 Skill 仍完整" test "$(count "$SRC/skills")" = 6 -a -f "$SRC/skills/swf-1-session/SKILL.md"
expect_fail "链接改为复制后不再是链接" is_link "$HOME/.claude/skills/swf-1-session"
expect_ok "链接改为复制后附带发布包" test -f "$HOME/.claude/skills/swf-1-session/swf-dist/template/swf/VERSION"
inst --user --link --tools claude
expect_ok "复制改回链接后为链接" is_link "$HOME/.claude/skills/swf-1-session"
inst --user --link --tools claude
expect_ok "重复链接安装后仓库副本仍完整" test "$(count "$SRC/skills")" = 6 -a -f "$SRC/skills/swf-6-change/SKILL.md"

# 5a. 改名前的旧 Skill（swf-2-bootstrap、swf-5-ship）在重装时被清理，同名的非 SWF 目录不动
mkdir -p "$HOME/.claude/skills/swf-5-ship" && echo "SWF 工作流旧版" > "$HOME/.claude/skills/swf-5-ship/SKILL.md"
mkdir -p "$HOME/.claude/skills/swf-2-bootstrap" && echo "别人的同名 Skill" > "$HOME/.claude/skills/swf-2-bootstrap/SKILL.md"
inst --user --link --tools claude
expect_ok "重装时清理旧名字的 SWF Skill" no_dir "$HOME/.claude/skills/swf-5-ship"
expect_ok "同名但不是 SWF 的目录不删" test -f "$HOME/.claude/skills/swf-2-bootstrap/SKILL.md"
rm -rf "$HOME/.claude/skills/swf-2-bootstrap"

# 5b. 停用：只删 SWF 自己的条目，其他 Skill 与仓库副本都不动
mkdir -p "$HOME/.claude/skills/my-own-skill" && echo keep > "$HOME/.claude/skills/my-own-skill/SKILL.md"
inst --uninstall --user
expect_ok "停用后不再有 SWF Skill" test "$(count "$HOME/.claude/skills")" = 0
expect_ok "停用不删其他 Skill" test -f "$HOME/.claude/skills/my-own-skill/SKILL.md"
expect_ok "停用链接安装后仓库副本仍完整" test "$(count "$SRC/skills")" = 6 -a -f "$SRC/skills/swf-1-session/SKILL.md"
fresh 10; inst --user --tools claude,codex; inst --uninstall --user
expect_ok "停用复制安装的全部工具目录" test "$(count "$HOME/.claude/skills")" = 0 -a "$(count "$HOME/.agents/skills")" = 0

# 6. 项目级 --tools 同样去重
mkdir -p "$R/p2" && (cd "$R/p2" && git init -q -b main)
sh "$INS" "$R/p2" --tools all > /dev/null 2>&1
expect_ok "项目级全选：.claude/skills 与 .agents/skills 各 6 个" test "$(count "$R/p2/.claude/skills")" = 6 -a "$(count "$R/p2/.agents/skills")" = 6
expect_ok "项目级全选：不重复生成 .cursor/skills 与 .github/skills" test ! -e "$R/p2/.cursor/skills" -a ! -e "$R/p2/.github/skills"

# 7. 入口文件：根目录只放 AGENTS.md，转发文件在 .claude/、.gemini/；改过的不被覆盖，--force 先备份
P3="$R/p3"; mkdir -p "$P3" && (cd "$P3" && git init -q -b main)
printf '# 我的团队约定
- 接口统一返回 Result

@AGENTS.md
' > "$P3/CLAUDE.md"
printf '# 只给 Gemini 的说明
' > "$P3/GEMINI.md"
sh "$INS" "$P3" < /dev/null > /dev/null 2>&1
expect_ok "根目录含自定义内容且转发 AGENTS.md 的 CLAUDE.md 被保留" grep -q '接口统一返回 Result' "$P3/CLAUDE.md"
expect_ok "根目录 CLAUDE.md 已转发时不再生成 .claude/CLAUDE.md" test ! -e "$P3/.claude/CLAUDE.md"
expect_ok "根目录含自定义内容的 GEMINI.md 被保留" grep -q '只给 Gemini 的说明' "$P3/GEMINI.md"
expect_ok "生成 .gemini/settings.json，同时加载 AGENTS.md 与 GEMINI.md" cmp -s "$P3/.gemini/settings.json" "$SRC/template/.gemini/settings.json"
sh "$INS" "$P3" < /dev/null > /dev/null 2>&1
expect_ok "重复安装后根目录 CLAUDE.md 仍被保留" grep -q '接口统一返回 Result' "$P3/CLAUDE.md"
rm -f "$P3/CLAUDE.md"; mkdir -p "$P3/.claude" && printf '# 我自己的 Claude 说明
' > "$P3/.claude/CLAUDE.md"
sh "$INS" "$P3" < /dev/null > "$R/out" 2>&1
expect_ok "未转发的 .claude/CLAUDE.md 被保留" grep -qx '# 我自己的 Claude 说明' "$P3/.claude/CLAUDE.md"
expect_ok "未转发的 .claude/CLAUDE.md 给出提示" grep -q '跳过 .claude/CLAUDE.md' "$R/out"
sh "$INS" "$P3" --force < /dev/null > /dev/null 2>&1
expect_ok "--force 覆盖 .claude/CLAUDE.md 为模板" cmp -s "$P3/.claude/CLAUDE.md" "$SRC/template/.claude/CLAUDE.md"
expect_ok "--force 覆盖前备份原 .claude/CLAUDE.md" grep -q '我自己的 Claude 说明' "$P3/.claude/CLAUDE.md.swf-bak"
# 0.13.1 之前的项目：根目录没改过的 CLAUDE.md / GEMINI.md 换成新位置
P3B="$R/p3b"; mkdir -p "$P3B" && (cd "$P3B" && git init -q -b main)
printf '%s

@AGENTS.md
' '本项目通用开发规范见 `AGENTS.md`，开始任何任务前须先完整阅读并严格遵守；项目级技术约定见 `docs/project.md`（阶段 C 生成，按需加载）。请勿在本文件内追加额外规范。' > "$P3B/CLAUDE.md"
cp "$P3B/CLAUDE.md" "$P3B/GEMINI.md"
sh "$INS" "$P3B" < /dev/null > /dev/null 2>&1
expect_ok "旧版根目录转发文件被删掉" test ! -e "$P3B/CLAUDE.md" -a ! -e "$P3B/GEMINI.md"
expect_ok "旧版项目升级后生成 .claude/CLAUDE.md 与 .gemini/settings.json" test -f "$P3B/.claude/CLAUDE.md" -a -f "$P3B/.gemini/settings.json"
inst "$P3"
expect_ok "已接入项目重复安装（升级）照常替换 swf/" test -f "$P3/swf/bin/status.sh" -a ! -e "$P3/swf.swf-bak"
expect_ok "给人看的 swf/README.md、swf/flow.html 不放进项目" test ! -e "$P3/swf/README.md" -a ! -e "$P3/swf/flow.html"

# 7b. --forward：只为在用的工具生成转发文件；没选的不生成，已有的也不删
P7="$R/p7"; mkdir -p "$P7" && (cd "$P7" && git init -q -b main)
inst "$P7" --forward claude
expect_ok "--forward claude 只生成 .claude/CLAUDE.md 与 .claude/settings.json" test -f "$P7/.claude/CLAUDE.md" -a -f "$P7/.claude/settings.json" -a ! -e "$P7/.gemini"
P7B="$R/p7b"; mkdir -p "$P7B" && (cd "$P7B" && git init -q -b main)
inst "$P7B" --forward gemini
expect_ok "--forward gemini 只生成 .gemini/settings.json，不生成 .claude/" test -f "$P7B/.gemini/settings.json" -a ! -e "$P7B/.claude"
P7C="$R/p7c"; mkdir -p "$P7C" && (cd "$P7C" && git init -q -b main)
inst "$P7C" --forward none
expect_ok "--forward none 两个转发文件都不生成" test ! -e "$P7C/.claude" -a ! -e "$P7C/.gemini" -a -f "$P7C/AGENTS.md"
inst "$P3" --forward claude
expect_ok "升级时没选的工具已有的转发文件不删" test -f "$P3/.gemini/settings.json"
expect_fail "--forward 写错工具名时停止" inst "$P7C" --forward vscode

# 8. 目标目录检查：不是 Git 仓库且非空时停止，空目录可以安装
mkdir -p "$R/p4" && echo keep > "$R/p4/notes.txt"
expect_fail "非 Git 仓库且非空目录时停止" inst "$R/p4"
expect_ok "停止时不写入任何文件" test ! -e "$R/p4/swf" -a ! -e "$R/p4/AGENTS.md"
mkdir -p "$R/p5"
expect_ok "空目录可以安装" inst "$R/p5"
expect_fail "目标是发布仓库本身时停止" inst "$SRC"
expect_ok "发布仓库本身不被写入" test ! -e "$SRC/swf" -a ! -e "$SRC/AGENTS.md"

# 9. 已有非 SWF 的 swf/：不加 --force 时停止且不删；--force 先备份为 swf.swf-bak/，旧备份存在时停止
P6="$R/p6"; mkdir -p "$P6/swf" && (cd "$P6" && git init -q -b main) && echo mine > "$P6/swf/data.txt"
expect_fail "已有非 SWF 的 swf/ 时停止" inst "$P6"
expect_ok "停止时保留原 swf/ 与其内容" grep -q mine "$P6/swf/data.txt"
expect_ok "停止时不生成 AGENTS.md" test ! -e "$P6/AGENTS.md"
expect_ok "--force 时替换非 SWF 的 swf/" inst "$P6" --force
expect_ok "--force 替换前备份为 swf.swf-bak/" grep -q mine "$P6/swf.swf-bak/data.txt"
expect_ok "--force 后 swf/ 为 SWF 发布内容" test -f "$P6/swf/bin/status.sh"
rm -rf "$P6/swf" && mkdir -p "$P6/swf" && echo mine2 > "$P6/swf/data.txt"
expect_fail "swf.swf-bak 已存在时停止，不覆盖旧备份" inst "$P6" --force
expect_ok "旧备份与当前 swf/ 都不变" grep -q mine "$P6/swf.swf-bak/data.txt"
expect_ok "当前非 SWF 的 swf/ 未被删除" grep -q mine2 "$P6/swf/data.txt"

# Windows：install.ps1 能找到 Git 自带的 sh、中文输出不乱码；在交互式 PowerShell 里写 --tools claude,codex 会被拆成数组，要拼回逗号
if command -v powershell.exe >/dev/null 2>&1 && command -v cygpath >/dev/null 2>&1; then
  PS1=$(cygpath -w "$SRC/install/install.ps1")
  P8="$R/p8"; mkdir -p "$P8" && (cd "$P8" && git init -q -b main)
  powershell.exe -NoProfile -File "$PS1" "$(cygpath -w "$P8")" < /dev/null > "$R/out" 2>&1
  expect_ok "install.ps1 安装到项目" test -f "$P8/swf/bin/status.sh"
  expect_ok "install.ps1 的中文输出不乱码" sh -c "tr -d '\r' < '$R/out' | grep -q '已安装 swf/'"
  powershell.exe -NoProfile -File "$PS1" "$(cygpath -w "$P8")" --tools foo < /dev/null > "$R/out" 2>&1; RC=$?
  expect_ok "install.ps1 传入认不出的工具名时退出码为 2" test "$RC" -eq 2
  P9="$R/p9"; mkdir -p "$P9" && (cd "$P9" && git init -q -b main)
  powershell.exe -NoProfile -Command "& '$PS1' '$(cygpath -w "$P9")' --tools claude,codex" < /dev/null > "$R/out" 2>&1
  expect_ok "交互式写法 --tools claude,codex 拼回逗号后两个工具都装上" test -d "$P9/.claude/skills/swf-1-session" -a -d "$P9/.agents/skills/swf-1-session"
fi

# 清理：先拆掉链接，再删除临时目录
for d in "$R"/home*/.claude/skills "$R"/home*/.agents/skills; do
  for l in "$d"/swf-*; do [ -L "$l" ] && { MSYS2_ARG_CONV_EXCL="*" cmd /c rmdir "$(cygpath -w "$l" 2>/dev/null)" >/dev/null 2>&1 || rm -f "$l"; }; done
done
finish
