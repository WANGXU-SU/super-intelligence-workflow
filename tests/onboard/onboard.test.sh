#!/bin/sh
# swf-1-session 自动接入脚本测试：全部在临时目录中运行，HOME 也指向临时目录
. "$(dirname "$0")/../lib.sh"
BS="$ROOT/skills/swf-1-session/scripts/onboard.sh"

R=$(mktemp -d) || abort "无法创建临时目录"
case "$R" in ""|"$ROOT"|"$ROOT"/*) abort "临时目录位置异常：$R" ;; esac
export HOME="$R/home"
mkdir -p "$HOME"

# run <目录> [参数...]：在目录中运行脚本，输出写入 $R/out
run() { d=$1; shift; (cd "$d" && sh "$BS" "$@") > "$R/out" 2>/dev/null; echo $? > "$R/rc"; }
says() { grep -q "^onboard: $1" "$R/out"; }
rc_is() { [ "$(cat "$R/rc")" = "$1" ]; }
newgit() { mkdir -p "$1" && (cd "$1" && git init -q -b main); }

# 1. 空 Git 仓库：自动接入
newgit "$R/p1"
run "$R/p1"
expect_ok "空 Git 仓库自动接入" says "installed $(cat "$ROOT/VERSION")"
expect_ok "接入后直接提示停下请开发者选择 1. 提交 / 2. 我先看看" says "next 停止本轮.*1\. 提交（推荐）/ 2\. 我先看看"
expect_ok "接入后生成 AGENTS.md 与 swf/" test -f "$R/p1/AGENTS.md" -a -f "$R/p1/swf/bin/status.sh"
expect_ok "接入后钩子已启用" test "$(cd "$R/p1" && git config core.hooksPath)" = "swf/hooks"

# 2. 子目录中运行：定位到仓库根，且再次运行为 present
mkdir -p "$R/p1/src/deep"
run "$R/p1/src/deep"
expect_ok "已接入时输出 present（子目录定位到仓库根）" says "present"
expect_fail "子目录中不会重复生成 AGENTS.md" test -f "$R/p1/src/deep/AGENTS.md"

# 3. 版本不同：只提示，--upgrade 才升级
printf '0.0.0\n' > "$R/p1/swf/VERSION"
run "$R/p1"
expect_ok "版本不同时提示 version-mismatch" says "version-mismatch 0.0.0 $(cat "$ROOT/VERSION")"
# 升级类型与变更摘要：用固定版本号的临时发布包（SWF_HOME），不依赖本仓库当前版本
FAKE="$R/fake-src"
mkdir -p "$FAKE" && cp -R "$ROOT/install" "$ROOT/template" "$FAKE/"
printf '9.9.5\n' > "$FAKE/template/swf/VERSION"
printf '# 更新记录\n\n## 9.9.5（未发布）\n\n- 新功能甲。细节\n- 甲二\n- 甲三\n- 甲四\n- 甲五\n- 甲六\n- 甲七\n\n## 9.9.2\n\n- 修复乙：细节\n- 补做：已过阶段 C 的项目，在 .swf.local.md 补写本机环境核对\n\n## 9.9.1\n\n- 旧内容\n- 补做：旧版本的补做项\n' > "$FAKE/CHANGELOG.md"
printf '9.9.1\n' > "$R/p1/swf/VERSION"
(cd "$R/p1" && SWF_HOME="$FAKE" sh "$BS") > "$R/out" 2>/dev/null
expect_ok "同一次版本内升级标为 patch" says "upgrade-kind patch"
expect_ok "升级提示附带新版本的变更摘要" says "change \[9.9.5\] 新功能甲$"
expect_ok "新版本超过 5 条时中间版本的变更仍会列出" says "change \[9.9.2\] 修复乙$"
expect_ok "每个版本最多逐条列出 5 条" says "change \[9.9.5\] 甲五$"
expect_fail "超出 5 条的不逐条列出" says "change \[9.9.5\] 甲六$"
expect_ok "超出的条目合成一行" says "change \[9.9.5\] 另有 2 条，见 CHANGELOG$"
expect_fail "未超出的版本没有“另有”行" says "change \[9.9.2\] 另有"
expect_fail "不列出项目已有版本的变更" says "change \[9.9.1\]"
expect_ok "升级提示列出需要补做的步骤" says "backfill \[9.9.2\] 已过阶段 C 的项目，在 .swf.local.md 补写本机环境核对$"
expect_fail "补做项不混进变更摘要" says "change \[9.9.2\] 补做"
expect_fail "不列出项目已有版本的补做项" says "backfill \[9.9.1\]"
expect_ok "升级提示附带当前分支" says "branch main"
printf '9.8.0\n' > "$R/p1/swf/VERSION"
(cd "$R/p1" && SWF_HOME="$FAKE" sh "$BS") > "$R/out" 2>/dev/null
expect_ok "次版本不同标为 minor" says "upgrade-kind minor"
printf '0.0.0\n' > "$R/p1/swf/VERSION"
expect_ok "未加 --upgrade 不改动 swf/" grep -qx '0.0.0' "$R/p1/swf/VERSION"
# 模拟 0.13.0 之前的目录：脚本平铺在 swf/ 下，索引是 swf/guide.md
mv "$R/p1/swf/bin/"* "$R/p1/swf/" && rmdir "$R/p1/swf/bin" && mv "$R/p1/swf/guide/README.md" "$R/p1/swf/guide.md"
# 开发者删掉了用不到的 .gemini/：升级判断不出工具时也不重新生成，只更新已有的 .claude/CLAUDE.md
rm -rf "$R/p1/.gemini" && echo old > "$R/p1/.claude/CLAUDE.md"
run "$R/p1" --upgrade
expect_ok "升级不重新生成开发者删掉的 .gemini/settings.json" test ! -e "$R/p1/.gemini"
expect_ok "升级仍处理项目里已有的 .claude/CLAUDE.md" says "warn .claude/CLAUDE.md 已存在且未转发"
expect_fail "升级不输出“没能判断当前用的 AI 工具”" says "warn 没能判断"
cp "$ROOT/template/.claude/CLAUDE.md" "$R/p1/.claude/CLAUDE.md"
expect_ok "加 --upgrade 后完成升级" says "installed $(cat "$ROOT/VERSION")"
expect_fail "--upgrade 不输出首次接入的“停止本轮，1. 提交 / 2. 我先看看”" says "next 停止本轮"
expect_ok "--upgrade 输出升级提交指引" says "next 已按开发者确认完成 SWF 升级"
expect_ok "从旧目录升级后脚本在 swf/bin/" test -f "$R/p1/swf/bin/status.sh"
expect_ok "从旧目录升级后不留旧位置的脚本和索引" sh -c "test ! -e '$R/p1/swf/status.sh' && test ! -e '$R/p1/swf/guide.md'"

# 3b. 项目比发布包新：只提示重装 Skill，--upgrade 被拒且不降级；按数字比较（0.10.0 > 0.9.0）
printf '99.0.0\n' > "$R/p1/swf/VERSION"
run "$R/p1"
expect_ok "项目版本更新时提示 source-older" says "source-older 99.0.0"
run "$R/p1" --upgrade
expect_ok "项目版本更新时 --upgrade 被拒" rc_is 10
expect_ok "被拒后项目版本保持不变" grep -qx '99.0.0' "$R/p1/swf/VERSION"
# 发布包已是 0.10 以上：0.9.0 按字符串比较会被当成更新，按数字逐段比较应当更旧
printf '0.9.0\n' > "$R/p1/swf/VERSION"
run "$R/p1"
expect_ok "版本按数字逐段比较（0.9.0 比 0.10.x 旧）" says "version-mismatch 0.9.0"
printf '0.0.0\n' > "$R/p1/swf/VERSION"
run "$R/p1" --upgrade

# 4. 空的非 Git 目录：接入并初始化 Git
mkdir -p "$R/p2"
run "$R/p2"
expect_ok "空的非 Git 目录自动接入" says "installed"
expect_ok "空的非 Git 目录接入后已是 Git 仓库" test -d "$R/p2/.git"

# 5. 非空的非 Git 目录：拒绝且不改动
mkdir -p "$R/p3" && echo x > "$R/p3/a.txt"
run "$R/p3"
expect_ok "非空的非 Git 目录被拒（退出码 10）" rc_is 10
expect_fail "被拒时不生成 swf/" test -d "$R/p3/swf"

# 6. 已有非 SWF 的 AGENTS.md：拒绝且原文件不变
newgit "$R/p4" && echo '# 我自己的规则' > "$R/p4/AGENTS.md"
run "$R/p4"
expect_ok "已有非 SWF 的 AGENTS.md 被拒" says "blocked"
expect_ok "原 AGENTS.md 未被改动" grep -qx '# 我自己的规则' "$R/p4/AGENTS.md"

# 7. 根目录已有自己的 CLAUDE.md：保留原文件，照常生成 .claude/CLAUDE.md；.claude/CLAUDE.md 是别人的且未转发时给出 warn
newgit "$R/p5" && echo '# 团队约定' > "$R/p5/CLAUDE.md"
run "$R/p5"
expect_ok "根目录原 CLAUDE.md 保留" grep -qx '# 团队约定' "$R/p5/CLAUDE.md"
expect_ok "照常生成 .claude/CLAUDE.md" grep -qF '@../AGENTS.md' "$R/p5/.claude/CLAUDE.md"
expect_fail "根目录 CLAUDE.md 不影响时不给 warn" says "warn \.claude/CLAUDE.md"
newgit "$R/p5b" && mkdir -p "$R/p5b/.claude" && echo '# 团队约定' > "$R/p5b/.claude/CLAUDE.md"
run "$R/p5b"
expect_ok "已有未转发的 .claude/CLAUDE.md 时给出 warn" says "warn .claude/CLAUDE.md"
expect_ok "原 .claude/CLAUDE.md 保留" grep -qx '# 团队约定' "$R/p5b/.claude/CLAUDE.md"
newgit "$R/p5c" && mkdir -p "$R/p5c/.gemini" && echo '{}' > "$R/p5c/.gemini/settings.json"
run "$R/p5c"
expect_ok "已有没加载 AGENTS.md 的 .gemini/settings.json 时给出 warn" says "warn .gemini/settings.json"
# 0.13.1 之前的项目：根目录与旧模板一样的转发文件被删掉，输出 removed 行，Skill 据此一并提交删除
newgit "$R/p5d"
printf '%s\n\n@AGENTS.md\n' '本项目通用开发规范见 `AGENTS.md`，开始任何任务前须先完整阅读并严格遵守；项目级技术约定见 `docs/project.md`（阶段 C 生成，按需加载）。请勿在本文件内追加额外规范。' > "$R/p5d/CLAUDE.md"
cp "$R/p5d/CLAUDE.md" "$R/p5d/GEMINI.md"
run "$R/p5d"
expect_ok "删掉旧版根目录转发文件时输出 removed 行" sh -c "grep -qx 'onboard: removed CLAUDE.md' '$R/out' && grep -qx 'onboard: removed GEMINI.md' '$R/out'"

# 7b. 只为在用的 AI 工具生成转发文件：Claude Code（CLAUDECODE=1）只生成 .claude/，Gemini CLI（GEMINI_CLI=1）只生成 .gemini/；
#     判断不出时两个都生成并提示；给人看的 swf/README.md、swf/flow.html 不放进项目
newgit "$R/p7a"
(CLAUDECODE=1; export CLAUDECODE; run "$R/p7a")
expect_ok "Claude Code 里接入生成 .claude/CLAUDE.md 与 .claude/settings.json" test -f "$R/p7a/.claude/CLAUDE.md" -a -f "$R/p7a/.claude/settings.json"
expect_ok "Claude Code 里接入不生成 .gemini/" test ! -e "$R/p7a/.gemini"
expect_fail "Claude Code 里接入不提示判断不出工具" says "warn 没能判断"
newgit "$R/p7b"
(GEMINI_CLI=1; export GEMINI_CLI; run "$R/p7b")
expect_ok "Gemini CLI 里接入只生成 .gemini/settings.json" test -f "$R/p7b/.gemini/settings.json" -a ! -e "$R/p7b/.claude"
newgit "$R/p7d"
(CODEX_THREAD_ID=test-thread; export CODEX_THREAD_ID; run "$R/p7d")
expect_ok "Codex CLI（环境变量）里接入不生成转发文件" test ! -e "$R/p7d/.claude" -a ! -e "$R/p7d/.gemini"
expect_fail "Codex CLI（环境变量）里接入不提示判断不出工具" says "warn 没能判断"
newgit "$R/p7c"
run "$R/p7c"
expect_ok "判断不出工具时两个转发文件都生成" test -f "$R/p7c/.claude/CLAUDE.md" -a -f "$R/p7c/.gemini/settings.json"
expect_ok "判断不出工具时提示用不到的可以删掉" says "warn 没能判断当前用的 AI 工具"
expect_ok "接入的项目里没有给人看的 swf/README.md 与 swf/flow.html" test ! -e "$R/p7c/swf/README.md" -a ! -e "$R/p7c/swf/flow.html"
# 7c. 没有环境变量时按 Skill 所在目录判断：几个工具共用的目录（~/.claude/skills、~/.agents/skills）判断不出，两个都生成并提示；
#     只有 Codex 读的目录不生成转发文件
for d in .claude/skills .agents/skills .codex/skills; do
  mkdir -p "$R/sk/$d" && cp -R "$ROOT/skills/swf-1-session" "$R/sk/$d/"
done
skrun() { (cd "$2" && SWF_HOME="$ROOT" sh "$R/sk/$1/swf-1-session/scripts/onboard.sh") > "$R/out" 2>/dev/null; }
for d in .claude/skills .agents/skills; do
  newgit "$R/p7-$d"
  skrun "$d" "$R/p7-$d"
  expect_ok "从共用目录 $d 运行时两个转发文件都生成" test -f "$R/p7-$d/.claude/CLAUDE.md" -a -f "$R/p7-$d/.gemini/settings.json"
  expect_ok "从共用目录 $d 运行时提示判断不出工具" says "warn 没能判断当前用的 AI 工具"
done
newgit "$R/p7-codex"
skrun .codex/skills "$R/p7-codex"
expect_ok "从 Codex 的目录运行时不生成转发文件" test ! -e "$R/p7-codex/.claude/CLAUDE.md" -a ! -e "$R/p7-codex/.gemini"
expect_fail "从 Codex 的目录运行时不提示判断不出工具" says "warn 没能判断"

# 8. SWF 发布仓库本身、用户主目录：拒绝
newgit "$R/p6" && mkdir -p "$R/p6/template/swf" "$R/p6/install" && : > "$R/p6/install/install.sh"
run "$R/p6"
expect_ok "SWF 发布仓库本身被拒" says "blocked"
run "$HOME"
expect_ok "用户主目录被拒" says "blocked"

# 9. 用户级安装：Skill 附带发布包，脱离本仓库也能自动接入
sh "$ROOT/install/install.sh" --user >/dev/null 2>&1
UB="$HOME/.claude/skills/swf-1-session/scripts/onboard.sh"
expect_ok "用户级安装附带发布包" test -f "$HOME/.claude/skills/swf-1-session/swf-dist/template/swf/VERSION"
expect_ok "用户级安装包含全部 6 个 Skill" test "$(ls -d "$HOME"/.claude/skills/swf-* | wc -l | tr -d ' ')" = 6
newgit "$R/p7"
(cd "$R/p7" && sh "$UB") > "$R/out" 2>/dev/null
expect_ok "用户级 Skill 用附带发布包自动接入" says "installed"

# 10. 找不到发布包：拒绝
mkdir -p "$R/lone/scripts" && cp "$BS" "$R/lone/scripts/" && newgit "$R/p8"
(cd "$R/p8" && sh "$R/lone/scripts/onboard.sh") > "$R/out" 2>/dev/null
expect_ok "找不到发布包时被拒" says "blocked 找不到 SWF 发布包"

finish
