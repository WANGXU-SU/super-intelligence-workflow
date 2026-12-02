#!/bin/sh
# 一键体检（swf/bin/doctor.sh）与 guide 拆分后的结构检查
. "$(dirname "$0")/../lib.sh"
enter_new_repo
# 体检会扫用户目录（~/.claude/skills 等）：只在运行体检时换成临时的 HOME，结果不受本机已装的 Skill 影响
# （git 本身仍用原来的 HOME，读得到本机的全局配置）
mkdir -p "$R/.home" && printf '.home/\n' >> .git/info/exclude

doc() { HOME="$R/.home" sh swf/bin/doctor.sh > "$R/.doc" 2>&1; }
says() { grep -q "^doctor: $1" "$R/.doc"; }

expect_ok "健康项目体检通过" doc
expect_ok "version.sh 输出项目版本" sh -c "sh swf/bin/version.sh | grep -q '项目（swf/VERSION）：$(cat "$ROOT/VERSION")'"
expect_ok "version.sh 输出结论" sh -c "sh swf/bin/version.sh | grep -q '^结论：'"
expect_fail "健康项目没有 error" says "error"
expect_ok "体检汇报 status 进度" says "ok    status.sh 正常：阶段 A"

git config --unset core.hooksPath
expect_fail "钩子未启用时体检失败" doc
expect_ok "钩子未启用时给出修复办法" says "error 提交钩子未启用"
git config core.hooksPath swf/hooks

git update-index --chmod=-x swf/hooks/pre-commit swf/hooks/commit-msg
doc
expect_ok "钩子 Git 索引为 100644 时体检提醒" says "warn  swf/hooks/pre-commit 在 Git 索引中权限为 100644"
git update-index --chmod=+x swf/hooks/pre-commit swf/hooks/commit-msg
doc
expect_fail "钩子 Git 索引改为 100755 后不再提醒" says "warn  swf/hooks/pre-commit 在 Git 索引中权限为"

printf 'x\r\n' >> scripts/project-checks.sh
doc
expect_ok "脚本含 CRLF 时报错" says "error 以下脚本含 Windows 换行符"
git checkout -q -- scripts/project-checks.sh

# init.sh：生成 Claude Code 的禁止规则；已有 .claude/settings.json 时不改，只提示
expect_ok "init.sh 生成禁止编辑 docs/approvals/ 的 .claude/settings.json" grep -q 'Edit(docs/approvals/\*\*)' .claude/settings.json
printf '{}\n' > .claude/settings.json
sh swf/bin/init.sh > "$R/.init" 2>&1
expect_ok "已有 .claude/settings.json 时不覆盖" sh -c "test \"\$(cat .claude/settings.json)\" = '{}'"
expect_ok "已有 .claude/settings.json 但缺少规则时给出提示" grep -q 'permissions.deny' "$R/.init"
git checkout -q -- .claude/settings.json

# init.sh：.gitignore 忽略本机设置与安装备份；原文件末尾没有换行时不把规则接在最后一行后面
expect_ok ".gitignore 忽略 Claude Code 本机设置" grep -Fqx '.claude/settings.local.json' .gitignore
expect_ok ".gitignore 忽略安装备份" sh -c "grep -Fqx '*.swf-bak' .gitignore && grep -Fqx 'swf.swf-bak/' .gitignore"
mkdir -p .claude && echo '{}' > .claude/settings.local.json && : > x.swf-bak
expect_ok "本机设置与备份文件不出现在 git status 里" test -z "$(git status --porcelain -- .claude/settings.local.json x.swf-bak)"
rm -f .claude/settings.local.json x.swf-bak
printf 'target/' > .gitignore
sh swf/bin/init.sh > /dev/null 2>&1
expect_ok "末尾没有换行的 .gitignore 追加后原规则不被弄坏" sh -c "grep -Fqx 'target/' .gitignore && grep -Fqx 'spike/' .gitignore"
git checkout -q -- .gitignore
# Windows 上 core.autocrlf 检出的 CRLF 文件：不重复追加，体检也不误报
LC_ALL=C sed 's/$/\r/' .gitignore > .gitignore.crlf && mv .gitignore.crlf .gitignore
N0=$(wc -l < .gitignore)
sh swf/bin/init.sh > /dev/null 2>&1
expect_ok "CRLF 的 .gitignore 不重复追加规则" test "$(wc -l < .gitignore)" -eq "$N0"
doc
expect_fail "CRLF 的 .gitignore 体检不误报缺规则" says "warn  .gitignore 缺少"
git checkout -q -- .gitignore
wcount() { sed -n 's/^doctor: 完成：.*，\([0-9]*\) 项建议处理（warn）$/\1/p' "$R/.doc"; }
doc; W0=$(wcount)
grep -v '^spike/$' .gitignore > .gitignore.tmp && mv .gitignore.tmp .gitignore
doc
expect_ok ".gitignore 缺了规则时体检提醒" says 'warn  .gitignore 缺少 "spike/"'
expect_ok "缺规则的提醒计入建议处理的项数" test "$(wcount)" = "$((W0 + 1))"
git checkout -q -- .gitignore

# init.sh：补 “* text=auto” 时不能盖掉项目原有的规则；在子目录运行也以仓库根目录为准
printf '*.dat -text\n' > .gitattributes
sh swf/bin/init.sh >/dev/null 2>&1
expect_ok "init.sh 不覆盖项目已有的 -text 规则" sh -c "git check-attr text -- a.dat | grep -q 'text: unset'"
expect_ok "init.sh 仍让 .sh 使用 LF" sh -c "git check-attr eol -- a.sh | grep -q 'eol: lf'"
git checkout -q -- .gitattributes
mkdir -p sub
(cd sub && sh ../swf/bin/init.sh >/dev/null 2>&1)
expect_ok "在子目录运行 init.sh 不会在子目录生成 docs/" test ! -e sub/docs
expect_ok "在子目录运行 init.sh 不会在子目录生成 scripts/" test ! -e sub/scripts

doc
expect_ok "体检确认 .claude/CLAUDE.md 已转发" says "ok    .claude/CLAUDE.md 已转发 AGENTS.md"
printf '{}\n' > .gemini/settings.json
doc
expect_ok ".gemini/settings.json 没加载 AGENTS.md 时提醒" says "warn  .gemini/settings.json 没有加载 AGENTS.md"
git checkout -q -- .gemini/settings.json
# 转发文件只为在用的工具生成：不在 Gemini CLI 里运行时缺 .gemini/ 不提醒，在 Gemini CLI 里运行才提醒
mv .gemini "$R/.gemini.bak"
doc
expect_fail "不用 Gemini CLI 时缺 .gemini/settings.json 不提醒" grep -q "缺少 .gemini" "$R/.doc"
GEMINI_CLI=1 HOME="$R/.home" sh swf/bin/doctor.sh > "$R/.doc" 2>&1
expect_ok "在 Gemini CLI 里运行且缺 .gemini/settings.json 时提醒" says "warn  缺少 .gemini/settings.json"
mv "$R/.gemini.bak" .gemini
mv .claude/CLAUDE.md "$R/.claude-md.bak"
doc
expect_fail "不用 Claude Code 时缺 .claude/CLAUDE.md 不提醒" grep -q "缺少 .claude/CLAUDE.md" "$R/.doc"
CLAUDECODE=1 HOME="$R/.home" sh swf/bin/doctor.sh > "$R/.doc" 2>&1
expect_ok "在 Claude Code 里运行且缺 .claude/CLAUDE.md 时提醒" says "warn  缺少 .claude/CLAUDE.md"
mv "$R/.claude-md.bak" .claude/CLAUDE.md

# project.md §4 引用的脚本必须存在（否则实际验证容易私自替换命令）
[ -f docs/project.md ] && cp docs/project.md "$R/.project.bak"
printf '# 技术方案\n\n状态：已确认\n\n## 3. 目录结构\n- `scripts/not-in-section4.sh`\n\n## 4. 启动与验证命令\n- 快速验证：`mvn -q test-compile`\n- 冒烟测试：`powershell -NoProfile -File scripts/smoke-test.ps1`\n- 启动：`sh ./scripts/start.sh; echo ok`\n\n## 5. 项目红线\n' > docs/project.md
doc
expect_ok "§4 引用的脚本不存在时提醒" says "warn  docs/project.md §4 引用的脚本不存在：scripts/smoke-test.ps1 scripts/start.sh"
expect_fail "不检查 §4 以外章节引用的脚本" grep -q "not-in-section4" "$R/.doc"
printf 'echo\n' > scripts/smoke-test.ps1; printf 'echo\n' > scripts/start.sh
doc
expect_ok "§4 引用的脚本都存在时通过" says "ok    docs/project.md §4 引用的脚本都存在"
expect_ok "§4 有启动一行时通过" says "ok    docs/project.md §4 写了启动方式"
s4() { printf '# 技术方案\n\n状态：已确认\n\n## 4. 启动与验证命令\n- 快速验证：`mvn -q test-compile`\n%s\n\n## 5. 项目红线\n' "$1" > docs/project.md; doc; }
s4 '- **前端开发服务**：启动 Vite `npm run dev`'
expect_ok "§4 没有“启动”一行时提醒" says "warn  docs/project.md §4 没有“启动”一行"
s4 '- 测试层级：单元测试（必选）；冒烟测试：不做
- 冒烟测试：不做'
expect_ok "§4 没选冒烟测试时不要求启动方式" says "ok    docs/project.md §4 没选冒烟测试，不要求启动方式"
expect_fail "§4 没选冒烟测试时不提醒缺启动" says "warn  docs/project.md §4 没有“启动”一行"
s4 '- **冒烟测试：** 不做'
expect_ok "冒号写在加粗里的“冒烟测试：不做”也认" says "ok    docs/project.md §4 没选冒烟测试"
s4 '* 冒烟测试：`不做`'
expect_ok "用 * 列表、反引号包住的“不做”也认" says "ok    docs/project.md §4 没选冒烟测试"
s4 '- 冒烟测试：`sh scripts/smoke.sh`（对测试环境跑）
- 启动：不要求'
expect_ok "选了冒烟测试、启动却写“不要求”时提醒" says "warn  docs/project.md §4 选了冒烟测试，“启动”却写“不要求”"
expect_fail "启动写“不要求”不当作有启动方式" says "ok    docs/project.md §4 写了启动方式"
s4 '- 冒烟测试：对测试环境跑
- **启动：** 测试环境 https://test.example.com，合并到 develop 后由 CI 部署'
expect_ok "对测试环境跑冒烟测试、启动写测试环境时通过" says "ok    docs/project.md §4 写了启动方式"
rm -f scripts/smoke-test.ps1 scripts/start.sh
if [ -f "$R/.project.bak" ]; then mv "$R/.project.bak" docs/project.md; else rm -f docs/project.md; fi

# guide 拆分：索引列出的文件都存在，仓库内不再有指向旧 guide.md 或已退休手册的引用
for f in hooks confirm routing; do
  expect_ok "guide/$f.md 存在且被索引引用" sh -c "test -f swf/guide/$f.md && grep -q 'guide/$f.md' swf/guide/README.md"
done
expect_fail "仓库内没有残留的 guide.md §x 引用" sh -c "grep -rnE 'guide\.md\`? ?§|[^/]guide §' '$ROOT/template' '$ROOT/skills' '$ROOT/README.md'"
# guide.sh 只输出一节：到下一个同级标题为止，代码块里的 # 行不算标题
sh swf/bin/guide.sh 9.4 > "$R/.g" 2>&1
expect_ok "guide.sh 输出指定的一节" sh -c "head -n 2 '$R/.g' | grep -q '^### 9.4 ' && ! grep -q '^### 9\\.5 ' '$R/.g'"
sh swf/bin/guide.sh §10 > "$R/.g" 2>&1
expect_ok "guide.sh 接受 § 前缀并输出整章" sh -c "grep -q '^## 10\\. ' '$R/.g' && grep -q '开发中细分路由' '$R/.g'"
expect_fail "guide.sh 找不到的章节返回失败" sh swf/bin/guide.sh 99
expect_fail "guide.sh 9.40 不会当成 9.4（章节号按文字比较）" sh swf/bin/guide.sh 9.40
expect_fail "guide.sh 参数不对时返回失败" sh swf/bin/guide.sh abc
mv swf/guide "$R/.guide.bak"
sh swf/bin/guide.sh 9.5 > "$R/.g" 2>&1; RC=$?
expect_ok "swf/guide/ 不存在时 guide.sh 说明原因、不泄漏 awk 报错" sh -c "test $RC -eq 1 && grep -q '找不到 swf/guide/' '$R/.g' && ! grep -qi 'awk' '$R/.g'"
mv "$R/.guide.bak" swf/guide
# 提示词拆分：P0–P17 各一个文件且都在索引里，仓库内不再有指向旧 prompts.md 某一节的引用
for n in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17; do
  expect_ok "prompts/P$n.md 存在且被索引引用" sh -c "test -f swf/prompts/P$n.md && grep -q 'swf/prompts/P$n.md' swf/prompts/README.md"
done
expect_fail "仓库内没有残留的 prompts.md 某一节的引用" sh -c "grep -rnE 'prompts\.md\`? ?(的 P|中对应|对应一节|P[0-9])' '$ROOT/template' '$ROOT/skills' '$ROOT/README.md'"
finish
