#!/bin/sh
# 自动判断当前项目所处的工作流阶段（判定规则见 swf/guide/routing.md §10，只读，不切换分支）
# 用法：sh swf/bin/status.sh
# 末尾的 next_skill / next_prompt / next_hint / next_prompt_file 为按 swf/guide/routing.md §10 路由算出的下一步（没有对应项时为 -）

set -eu
# 以项目根目录（swf/bin/ 的上两级）为准，在子目录中运行也不会误判
cd "$(dirname "$0")/../.." || exit 1

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  printf 'git_repo: no\nstage: A 准备材料\ndetail: 当前目录还不是 git 仓库\n'
  printf 'next_skill: swf-1-session\nnext_prompt: P0\nnext_hint: 初始化项目（运行 sh swf/bin/init.sh 并提交）\nnext_prompt_file: swf/prompts/P0.md\n'
  printf 'summary: 阶段 A 准备材料｜尚未初始化 Git 仓库｜下一步：初始化项目（运行 sh swf/bin/init.sh 并提交）\n'
  exit 0
fi

# Windows 上每起一个进程（含 $(...) 子 shell）都要几十毫秒，本脚本尽量合并命令、少起进程
BRANCH=$(git symbolic-ref --short HEAD 2>/dev/null || echo "DETACHED")
# 一次 git status 同时得到：未提交的文件数，以及已跟踪的核心文档有没有未提交的修改
# （如合并后改了 backlog 状态却没提交，下一步先提醒提交）
eval "$(git -c core.quotepath=false status --porcelain 2>/dev/null | awk '
  { n++ }
  $1 != "??" && ($NF == "docs/open-questions.md" || $NF == "docs/project.md" || $NF == "docs/backlog.md") { u = u (u == "" ? "" : " ") $NF }
  END { printf "DIRTY_COUNT=%d\nUNCOMMITTED_DOCS='\''%s'\''\n", n, u }')"
# SWF 接入文件（AGENTS.md、swf/VERSION、已存在的 .gitattributes）是否已提交进 HEAD：
# 同时拦住未跟踪（??）、已 git add 但提交失败停在暂存区（A ），以及 0 提交的新仓库
UNTRACKED_SWF=0
if ! git cat-file -e HEAD:AGENTS.md 2>/dev/null || ! git cat-file -e HEAD:swf/VERSION 2>/dev/null || { [ -f .gitattributes ] && ! git cat-file -e HEAD:.gitattributes 2>/dev/null; }; then
  UNTRACKED_SWF=1
fi
HOOKS_PATH=$(git config core.hooksPath 2>/dev/null || echo "")
if [ "$HOOKS_PATH" = "swf/hooks" ]; then
  HOOKS_STATE="enabled"
else
  HOOKS_STATE="disabled"
fi
HAS_MAIN=0
if git rev-parse --verify main >/dev/null 2>&1; then
  HAS_MAIN=1
fi

read_doc() {
  path="$1"
  if [ "$HAS_MAIN" -eq 1 ] && [ "$BRANCH" != "main" ]; then
    git show "main:$path" 2>/dev/null | LC_ALL=C tr -d '\r' || true
  elif [ -f "$path" ]; then
    LC_ALL=C tr -d '\r' < "$path"
  elif [ "$HAS_MAIN" -eq 1 ]; then
    git show "main:$path" 2>/dev/null | LC_ALL=C tr -d '\r' || true
  fi
}

doc_status() {
  content="$1"
  if [ -z "$content" ]; then
    echo "缺失"
    return
  fi
  st=$(printf '%s\n' "$content" | awk 'NR > 10 { exit } $0 == "状态：草稿" { print "草稿"; exit } $0 == "状态：已确认" { print "已确认"; exit }')
  if [ -n "$st" ]; then
    echo "$st"
  else
    echo "状态行缺失"
  fi
}

# 批准记录（swf/bin/approve.sh 在开发者确认后写入，AGENTS.md §1）：取最后一条匹配记录的第 4 列（指纹或提交）
# appr_from <内容> <类型正则> [对象]
appr_from() {
  printf '%s\n' "$1" | awk -F' [|] ' -v k="$2" -v t="${3:-}" '/^- / && $2 ~ ("^(" k ")$") && (t == "" || $3 == t) { h = $4 } END { print h }'
}
fp() { printf '%s\n' "$2" | sh swf/bin/approval-hash.sh "$1"; }
APPROVE_CMD="sh swf/bin/approve.sh"

# 功能分支在 <起点>..<分支> 之间自己改动的 docs/ 以外的内容：own_changes commits|files <起点> <分支>
#   纯 SWF 升级提交（改动了 swf/VERSION 且本提交全部文件都在 SWF 升级白名单内）不算业务改动，不触发复审；
#   平时单改 swf/、.claude/settings.json 或升级夹带业务代码仍会触发复审。
#   只看第一父提交链（合并 main 带进来的提交，如 P16 小修复，不算）；合并提交本身有改动时也算：
#   git diff-tree --cc 只列出合并结果和每个父提交都不同的文件，即解决冲突时自己改的内容
own_changes() {
  git -c core.quotepath=false log --first-parent --no-merges --name-only --format='=== %h' "$2..$3" 2>/dev/null | awk -v mode="$1" '
    function flush(   i) {
      if (h == "" || !non_doc) return
      if (has_ver && !non_swf) return
      if (mode == "commits") print h
      else for (i = 1; i <= nf; i++) print files[i]
    }
    /^=== / { flush(); h = substr($0, 5); has_ver = 0; non_doc = 0; non_swf = 0; nf = 0; next }
    $0 == "" { next }
    {
      f = $0
      if (f == "swf/VERSION") has_ver = 1
      if (f !~ /^docs\//) { non_doc = 1; files[++nf] = f }
      if (f !~ /^(docs|swf)\// && f != "AGENTS.md" && f != ".claude/CLAUDE.md" && f != ".claude/settings.json" && f != ".gemini/settings.json" && f != ".gitattributes" && f != ".gitignore" && f != "CLAUDE.md" && f != "GEMINI.md") non_swf = 1
    }
    END { flush() }'
  for m in $(git rev-list --first-parent --merges "$2..$3" 2>/dev/null); do
    mf=$(git diff-tree --cc --no-commit-id --name-only -r "$m" -- . ':(exclude)docs' 2>/dev/null)
    [ -n "$mf" ] || continue
    if [ "$1" = commits ]; then git rev-parse --short "$m"; else printf '%s\n' "$mf"; fi
  done
}

# 输出下一步与一行给人看的进度（summary）；钩子未启用时优先提示初始化
SUMMARY=""
next_step() {
  if [ "$HOOKS_STATE" = "disabled" ] && [ -f swf/bin/init.sh ]; then
    set -- swf-1-session P0 "先运行 sh swf/bin/init.sh 启用钩子，再$3"
  elif [ "$UNTRACKED_SWF" -eq 1 ]; then
    set -- swf-1-session - "SWF 接入文件（AGENTS.md、swf/ 等）尚未提交：停下请开发者选择 1. 提交（推荐）/ 2. 我先看看，提交前不进入下一步"
  elif [ "$HAS_MAIN" -eq 0 ] && [ "$BRANCH" != "main" ]; then
    set -- "$1" "$2" "仓库没有 main 分支（SWF 的核心文档、功能分支与合并都以 main 为准），先请开发者决定是否改名（如 git branch -m $BRANCH main），再$3"
  elif [ -n "$UNCOMMITTED_DOCS" ]; then
    set -- "$1" "$2" "先请开发者确认并提交核心文档的未提交修改（$UNCOMMITTED_DOCS），再$3"
  elif [ -n "$DROPPED_RECORDS" ]; then
    set -- "$1" "$2" "功能分支上有改过功能文件、又被 git reset / amend / rebase 撤回的提交（$DROPPED_RECORDS）：先如实告诉开发者，在功能文件“问题”中逐个登记提交号、撤回的内容与原因（被撤回的验证补记为“中断”），再$3"
  fi
  printf 'next_skill: %s\nnext_prompt: %s\nnext_hint: %s\n' "$1" "$2" "$3"
  # 下一步要读的提示词文件（swf/prompts/Px.md，只读这一份）
  case "$2" in P[0-9]*) printf 'next_prompt_file: swf/prompts/%s.md\n' "$2" ;; *) printf 'next_prompt_file: -\n' ;; esac
  printf 'summary: %s｜下一步：%s\n' "${SUMMARY:-进度未知}" "$3"
}

# 阶段 B–D 的下一步：文档缺失则起草，草稿或缺状态行则审阅后确认 / 修改
doc_next() {
  case "$1" in
    缺失) next_step swf-2-plan "$3" "$4" ;;
    草稿)
      DOC_CONTENT=$(read_doc "$2")
      if [ -n "$(appr_from "$(read_doc docs/approvals/docs.md)" doc "$2")" ] && [ "$(appr_from "$(read_doc docs/approvals/docs.md)" doc "$2")" = "$(fp doc "$DOC_CONTENT")" ]; then
        printf 'approval: 已批准\n'
        next_step swf-2-plan P4 "开发者已批准 $2：把状态改为“已确认”并单独提交"
      elif [ "$2" = docs/project.md ]; then
        next_step swf-2-plan P4 "按 P4 整体审阅 docs/project.md（正文重列全部方案表、§4 测试层级与生产环境权限、本机环境核对表，禁弹窗）；最后先运行 $APPROVE_CMD $2 给开发者看摘要，确认后再用 --chat 记录批准"
      else
        next_step swf-2-plan P4 "按 P4 审阅 $2 草稿；最后先运行 $APPROVE_CMD $2 给开发者看摘要，确认后再用 --chat 记录批准"
      fi ;;
    *) next_step swf-2-plan P4 "$2 的前 10 行缺少状态行，补上后再确认或修改" ;;
  esac
}

DROPPED_RECORDS=""

printf 'branch: %s\n' "$BRANCH"
printf 'dirty_files: %s\n' "$DIRTY_COUNT"
printf 'uncommitted_core_docs: %s\n' "${UNCOMMITTED_DOCS:-无}"
printf 'hooks: %s\n' "$HOOKS_STATE"
# 工作流版本（与发布仓库 VERSION 对比，落后时由 AI 提醒升级）
SWF_VERSION=$(LC_ALL=C tr -d '\r' < swf/VERSION 2>/dev/null || echo "unknown")
printf 'swf_version: %s\n' "${SWF_VERSION:-unknown}"

# 检查阶段 A：docs/inputs/ 下除 README.md 与 .gitkeep 外是否有材料（支持任意子目录深度）
INPUT_COUNT=0
if [ -d docs/inputs ]; then
  INPUT_COUNT=$(find docs/inputs -type f ! -name 'README.md' ! -name '.gitkeep' | wc -l | tr -d ' ')
fi
if [ "$INPUT_COUNT" -eq 0 ]; then
  printf 'stage: A 准备材料\ndetail: docs/inputs/ 下暂无需求材料（除 README.md 外）\n'
  # 已有项目：仓库里除 SWF 接入文件（含 install.sh --tools 装的项目级 Skill）和说明类文件外还有其他文件，说明接入前已有业务代码。
  # 这时开发者往往直接说“要改什么”，要提醒先按 P1 登记这件事，而不是直接改代码（swf/prompts/P1.md 第 0 条）
  EXISTING_CODE=$(git -c core.quotepath=false ls-files 2>/dev/null \
    | grep -vE '^(AGENTS\.md|CLAUDE\.md|GEMINI\.md|swf/|docs/|scripts/project-checks\.sh|\.claude/|\.gemini/|\.agents/skills/|\.cursor/skills/|\.github/skills/|\.gitignore$|\.gitattributes$|\.editorconfig$|README|LICENSE)' \
    | head -n 1 || true)
  if [ -n "$EXISTING_CODE" ]; then
    printf 'existing_project: 是（接入前已有业务代码）\n'
    SUMMARY="阶段 A 准备材料｜已有项目，尚未登记要做的事"
    next_step swf-2-plan P1 "已有项目：请开发者说接下来要做什么（一次改动、剩下的功能或优化老代码），按 P1 第 0 条只梳理这部分并写进 docs/inputs/requirements.md；开发者直接要求改代码时也先这样登记，不直接改代码"
  else
    SUMMARY="阶段 A 准备材料｜尚无需求材料"
    next_step swf-2-plan P1 "把需求材料放进 docs/inputs/ 后梳理需求；没有现成材料时可以直接开始访谈"
  fi
  exit 0
fi

# 检查阶段 B–D
Q_STATUS=$(doc_status "$(read_doc docs/open-questions.md)")
P_STATUS=$(doc_status "$(read_doc docs/project.md)")
B_CONTENT=$(read_doc docs/backlog.md)
B_STATUS=$(doc_status "$B_CONTENT")

printf 'docs/open-questions.md: %s\n' "$Q_STATUS"
printf 'docs/project.md: %s\n' "$P_STATUS"
printf 'docs/backlog.md: %s\n' "$B_STATUS"

if [ "$Q_STATUS" != "已确认" ]; then
  printf 'stage: B 梳理需求\ndetail: docs/open-questions.md 为「%s」\n' "$Q_STATUS"
  SUMMARY="阶段 B 梳理需求｜open-questions：$Q_STATUS"
  doc_next "$Q_STATUS" docs/open-questions.md P1 "梳理需求并起草 docs/open-questions.md"
  exit 0
fi
if [ "$P_STATUS" != "已确认" ]; then
  printf 'stage: C 确定技术方案\ndetail: docs/project.md 为「%s」\n' "$P_STATUS"
  SUMMARY="阶段 C 技术方案｜project：$P_STATUS"
  doc_next "$P_STATUS" docs/project.md P2 "确定技术方案并起草 docs/project.md"
  exit 0
fi
if [ "$B_STATUS" != "已确认" ]; then
  printf 'stage: D 拆功能清单\ndetail: docs/backlog.md 为「%s」\n' "$B_STATUS"
  SUMMARY="阶段 D 功能清单｜backlog：$B_STATUS"
  doc_next "$B_STATUS" docs/backlog.md P3 "拆分功能清单并起草 docs/backlog.md"
  exit 0
fi

# 阶段 E：解析 docs/backlog.md（仅解析同时含“编号”和“状态”列的首个表格）
printf 'stage: E 功能开发\n'

# 只解析一次 backlog：首个同时含“编号”和“状态”列的表格。第一行输出 #table 表示找到了表格，
# 之后每个功能一行：编号、功能、状态、备注、依赖的功能，用 \037 分隔（备注里可能有 Tab）
SEP=$(printf '\037')
BROWS=$(printf '%s\n' "$B_CONTENT" | awk -F'|' -v sep="$SEP" '
  function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
  {
    if (in_table) {
      if ($0 !~ /^\|/) exit
      if ($0 ~ /^\|[ \t:-]+\|/) next
      print trim($idcol) sep (namecol > 0 ? trim($namecol) : "") sep trim($scol) sep (notecol > 0 ? trim($notecol) : "") sep (depcol > 0 ? trim($depcol) : "")
      next
    }
    if ($0 ~ /^\|/) {
      idcol = 0; namecol = 0; scol = 0; notecol = 0; depcol = 0
      for (i = 2; i < NF; i++) {
        h = trim($i)
        if (h == "编号") idcol = i
        if (h == "功能") namecol = i
        if (h == "状态") scol = i
        if (h == "备注") notecol = i
        if (h == "依赖的功能") depcol = i
      }
      if (idcol > 0 && scol > 0) { in_table = 1; print "#table" }
    }
  }
')
if [ "$(printf '%s\n' "$BROWS" | head -n 1)" != "#table" ]; then
  SUMMARY="阶段 E 功能开发｜backlog 表格无法解析"
  printf 'active_feature: 无法解析 backlog 表格\n'
  next_step - - "docs/backlog.md 中没有同时含“编号”和“状态”列的表格，请先修正"
  exit 0
fi

# 功能完成数（用于 summary）
FEAT_COUNTS=$(printf '%s\n' "$BROWS" | awk -F"$SEP" 'NR > 1 { total++; if ($3 == "已完成") done++ } END { printf "%d/%d", done, total }')
SUMMARY="阶段 E 功能开发｜功能 $FEAT_COUNTS 已完成"

# docs/project.md §4 引用的脚本是否都存在（与 doctor.sh 4.1 相同的规则；看当前工作区）
S4_MISSING=""
if [ -f docs/project.md ]; then
  # §4 里反引号中的每个词，是 .sh / .ps1 / .cmd / .bat / .py 路径的就检查（一个 awk 完成，少起进程）
  for s in $(awk '
    { sub(/\r$/, "") }
    /^```/ { fc = !fc }
    !fc && /^## 4(\.|、|．| )/ { f = 1; next }
    !fc && /^## / { f = 0 }
    f {
      line = $0
      while (match(line, /`[^`]*`/)) {
        code = substr(line, RSTART + 1, RLENGTH - 2); line = substr(line, RSTART + RLENGTH)
        n = split(code, w, /[ \t;|&]+/)
        for (i = 1; i <= n; i++) {
          x = w[i]; sub(/^\.\//, "", x)
          if (x ~ /^[A-Za-z0-9_.-]+(\/[A-Za-z0-9_.-]+)*\.(sh|ps1|cmd|bat|py)$/ && !(x in seen)) { seen[x] = 1; print x }
        }
      }
    }' docs/project.md | sort || true); do
    [ -f "$s" ] || S4_MISSING="$S4_MISSING $s"
  done
  S4_MISSING=${S4_MISSING# }
fi
printf 's4_missing_scripts: %s\n' "${S4_MISSING:-无}"
S4_P12_NOTE=""
[ -z "$S4_MISSING" ] || S4_P12_NOTE="；docs/project.md §4 引用的脚本不存在（$S4_MISSING），先停下请开发者选择：1. 新增任务补齐（推荐；只新增脚本的免复审，同时改了业务代码或配置的走复审，再验证）/ 2. 经同意后用替代方式验证 / 3. 修改 §4"

# 测试与验证脚本的路径（fix_scope 用）：测试目录、*.test.* / *.spec.*、*Test.java 之类，以及 scripts/ 下名字含 test、smoke、check、verify 的脚本
TEST_PATH_RE='(^|/)(test|tests|__tests__|spec|specs|e2e)/|\.(test|spec)\.[A-Za-z0-9]+$|(Test|Tests|IT|Spec)\.(java|kt|groovy|scala|cs)$|_test\.(go|py|rb)$|(^|/)test_[^/]*\.py$|^scripts/[^/]*(test|smoke|check|verify)[^/]*$'

# 重新验证的范围（P12 第 2 步）：已有过实际验证时，手工验证只重做未勾选的 AC 与上次验证之后新增任务覆盖的 AC
reverify_ac() {
  REVERIFY_NOTE=""
  [ -n "${FCONTENT:-}" ] || return 0
  LASTV=$(git log -1 --format=%H -G'^- 实际验证：' "$FBRANCH" -- "$FFILE" 2>/dev/null || true)
  if [ -z "$LASTV" ]; then
    printf 'reverify_ac: 全部（第 1 次验证）\n'
    return 0
  fi
  UNCHK=$(printf '%s\n' "$FCONTENT" | awk '/^```/{fc=!fc} !fc && /^## 验收标准/{f=1;next} !fc && /^## /{f=0} f && /^- \[ \] AC[0-9]+/' | grep -oE '^- \[ \] AC[0-9]+' | grep -oE 'AC[0-9]+' || true)
  NEWT=$(git diff --no-color --no-ext-diff -U100000 "$LASTV" "$FBRANCH" -- "$FFILE" 2>/dev/null | LC_ALL=C tr -d '\r' | awk '/^[+ ]## /{t=(index($0, "## 任务") == 2)} t && /^\+- \[[ xX]\] T[0-9]+/' | grep -oE 'AC[0-9]+' || true)
  RV=$(printf '%s\n%s\n' "$UNCHK" "$NEWT" | grep -v '^$' | sed 's/^AC//' | sort -n -u | sed 's/^/AC/' | tr '\n' ' ' | sed 's/ *$//')
  printf 'reverify_ac: %s\n' "${RV:-无（自动化验证整套重跑即可）}"
  REVERIFY_NOTE="（重新验证：自动化验证整套重跑，手工验证只重做 ${RV:-（无）}，其余沿用上次证据）"
}

# 按“设计中 → 待确认 → 开发中 → 阻塞 → 未开始”的顺序取第一个功能，只扫一遍表格；“阻塞”优先选备注里写了“排队待恢复”的。
# “未开始”只选“依赖的功能”都已完成的（依赖列里的 Fxxx 逐个核对）。输出三行：
#   第 1 行：选中的功能（编号 \037 功能 \037 状态 \037 备注 \037 依赖），没有则为空
#   第 2 行：第一个依赖都已完成的“未开始”功能编号（阻塞时提示可以先做哪个），没有则为空
#   第 3 行：第一个还在等前置功能的“未开始”功能：编号 \037 没完成的依赖，没有则为空
PICK=$(printf '%s\n' "$BROWS" | awk -F"$SEP" -v sep="$SEP" '
  # 依赖列里的功能编号：前后不能紧挨字母或数字（UTF8、PDF1、F001a 都不算）；
  # 先用 in 判断有没有这个功能，再取状态（awk 里直接读 st_of[t] 会顺手建出一个空的键）
  function waiting(d,   s, t, w, pre, post, pre_next) {
    s = d; w = ""; pre = ""
    while (match(s, /F[0-9]+/)) {
      t = substr(s, RSTART, RLENGTH)
      if (RSTART > 1) pre = substr(s, RSTART - 1, 1)
      post = substr(s, RSTART + RLENGTH, 1)
      s = substr(s, RSTART + RLENGTH); pre_next = substr(t, length(t), 1)
      if (pre ~ /[A-Za-z0-9]/ || post ~ /[A-Za-z0-9]/) { pre = pre_next; continue }
      pre = pre_next
      if (!(t in st_of)) w = w (w == "" ? "" : " ") t "（backlog 里没有）"
      else if (st_of[t] != "已完成") w = w (w == "" ? "" : " ") t "（" st_of[t] "）"
    }
    return w
  }
  NR > 1 { m++; row[m] = $0; st[m] = $3; note[m] = $4; dep[m] = $5; st_of[$1] = $3; id[m] = $1 }
  END {
    n = split("设计中 待确认 开发中 阻塞 未开始", o, " ")
    for (r = 1; r <= m; r++) if (st[r] == "未开始") {
      w = waiting(dep[r])
      if (w == "") { if (ready == "") ready = id[r] } else if (wait == "") wait = id[r] sep w
    }
    for (k = 1; k <= n && hit == ""; k++) {
      first = ""
      for (r = 1; r <= m; r++) if (st[r] == o[k]) {
        if (o[k] == "未开始") { if (id[r] == ready) { hit = row[r]; break } continue }
        if (o[k] != "阻塞" || index(note[r], "排队待恢复") > 0) { hit = row[r]; break }
        if (first == "") first = row[r]
      }
      if (hit == "" && first != "") hit = first
    }
    print hit; print ready; print wait
  }')
HIT=$(printf '%s\n' "$PICK" | sed -n 1p)
READY_NEW=$(printf '%s\n' "$PICK" | sed -n 2p)
WAIT_NEW=$(printf '%s\n' "$PICK" | sed -n 3p)
for _ in once; do
  if [ -n "$HIT" ]; then
    IFS=$SEP read -r FID FNAME st FNOTE FDEPS <<EOF
$HIT
EOF
    printf 'active_feature: %s %s (%s)\n' "$FID" "$FNAME" "$st"
    SUMMARY="$SUMMARY｜$FID $FNAME（$st）"

    case "$st" in
      设计中) next_step swf-3-feature P5 "续写 $FID 功能文件" ;;
      待确认)
        PF=$(git -c core.quotepath=false ls-tree -r --name-only "$( [ "$HAS_MAIN" -eq 1 ] && echo main || echo HEAD )" -- docs/features/ 2>/dev/null | grep -E "^docs/features/${FID}-.*\.md$" | head -n 1 || true)
        PA=$(appr_from "$(read_doc "docs/approvals/$FID.md")" feature)
        if [ -n "$PF" ] && [ -n "$PA" ] && [ "$PA" = "$(fp feature "$(read_doc "$PF")")" ]; then
          printf 'approval: 已批准\n'
          next_step swf-3-feature P6 "开发者已批准 $FID 的功能文件：把 backlog 改为“开发中”并提交，拉出 feat/$FID，然后连续执行任务"
        else
          if [ -n "$PA" ]; then printf 'approval: 批准后又有改动\n'; else printf 'approval: 未批准\n'; fi
          next_step swf-3-feature P5 "完成检查后按 P5 一次审阅 $FID：先运行 $APPROVE_CMD $FID 给开发者看摘要，确认后再用 --chat 记录批准建分支并连续执行 P7"
        fi
        ;;
      未开始)
        if [ -n "$S4_MISSING" ]; then
          next_step swf-3-feature P5 "起草 $FID 功能文件（先核对前置依赖已完成）；注意 docs/project.md §4 引用的脚本不存在（$S4_MISSING）：下一个起草的应是补齐它们的功能（swf/prompts/P3.md），$FID 不是这一项时先请开发者决定调整 backlog 顺序或修改 §4"
        else
          next_step swf-3-feature P5 "起草 $FID 功能文件（它依赖的功能都已完成）"
        fi
        ;;
      阻塞)
        printf 'blocked_note: %s\n' "$FNOTE"
        case "$FNOTE" in
          *排队待恢复*) next_step swf-6-change P9 "恢复 $FID 的开发" ;;
          *)
            if [ -n "$READY_NEW" ]; then
              next_step swf-3-feature P5 "$FID 阻塞中，可先起草 $READY_NEW 功能文件（它依赖的功能都已完成）"
            else
              WAIT_NOTE=""
              [ -z "$WAIT_NEW" ] || WAIT_NOTE="；剩下未开始的功能都在等前置功能（如 ${WAIT_NEW%%"$SEP"*} 等 ${WAIT_NEW#*"$SEP"}），现在不能先做"
              next_step swf-6-change P15 "等待 $FID 的答复；收到后先登记答复，再解除阻塞（P15、P9）$WAIT_NOTE"
            fi
            ;;
        esac
        ;;
    esac

    if [ "$st" = "开发中" ]; then
      FBRANCH="feat/$FID"
      # 返工（swf/prompts/P17.md）：backlog 备注中“返工第 N 次”的最大 N
      REWORK_N=$(printf '%s\n' "$FNOTE" | LC_ALL=C awk '{
        s = $0
        while (match(s, /返工第[ \t]*[0-9]+/)) {
          t = substr(s, RSTART, RLENGTH); gsub(/[^0-9]/, "", t)
          if (t + 0 > m) m = t + 0
          s = substr(s, RSTART + RLENGTH)
        }
      } END { print m + 0 }')
      FFILE=$(git -c core.quotepath=false ls-tree -r --name-only "$FBRANCH" -- docs/features/ 2>/dev/null | grep -E "^docs/features/${FID}-.*\.md$" | head -n 1 || true)
      if [ -n "$FFILE" ]; then
        if [ "$BRANCH" = "$FBRANCH" ] && [ -f "$FFILE" ]; then
          FCONTENT=$(LC_ALL=C tr -d '\r' < "$FFILE")
        else
          FCONTENT=$(git show "$FBRANCH:$FFILE" 2>/dev/null | LC_ALL=C tr -d '\r' || true)
        fi
        if [ "$BRANCH" = "$FBRANCH" ] && [ -f "docs/approvals/$FID.md" ]; then
          AFC=$(LC_ALL=C tr -d '\r' < "docs/approvals/$FID.md")
        else
          AFC=$(git show "$FBRANCH:docs/approvals/$FID.md" 2>/dev/null | LC_ALL=C tr -d '\r' || true)
        fi
        # 一次读完功能文件要用的各项：变更记录里的待确认数、任务勾选情况、进度最后一行、审查次数、
        # 已登记的返工次数、进度末尾连续几行“实际验证：…中断”
        eval "$(printf '%s\n' "$FCONTENT" | awk '
          /^```/ { fc = !fc }
          !fc && /^## / { sec = $0; next }
          fc { next }
          index(sec, "## 变更记录") == 1 && index($0, "（待确认）") > 0 { pc++ }
          index(sec, "## 任务") == 1 && /^- \[ \]/ { un++ }
          index(sec, "## 任务") == 1 && /^- \[[xX]\]/ { ck++ }
          index(sec, "## 审查记录") == 1 && /^### / { rv++ }
          index(sec, "## 进度") == 1 && /^- / {
            last = $0
            if (/^- 返工：/) { rw++; rwat = NR }
            if (/^- 代码审查：/) { rvp++; rvat = NR }
            if (/^- 实际验证：/ && index($0, "，中断") > 0) intr++; else intr = 0
          }
          END {
            if (rvp > rv) rv = rvp
            gsub(/'\''/, "'\''\\'\'''\''", last)
            printf "PENDING_CHANGE=%d\nUNCHECKED=%d\nCHECKED=%d\nHAS_REVIEW=%d\nREWORK_DONE=%d\nINTR=%d\nLAST_PROG='\''%s'\''\n", pc, un, ck, rv, rw, intr, last
            # 最近一次返工登记之后还没有过代码审查：返工要整份复审，不能登记免复审（swf/prompts/P17.md）
            printf "REWORK_UNREVIEWED=%d\n", (rw > 0 && rvat < rwat)
          }')"
        SUMMARY="$SUMMARY，任务 $CHECKED/$((CHECKED + UNCHECKED))"
        printf 'feature_file: %s\n' "$FFILE"
        printf 'pending_change: %s\n' "$PENDING_CHANGE"
        printf 'unchecked_tasks: %s\n' "$UNCHECKED"
        printf 'last_progress: %s\n' "${LAST_PROG:-无}"
        printf 'review_count: %s\n' "$HAS_REVIEW"
        # 最后一次代码审查（或登记免复审）之后，功能分支自己在 docs/ 以外的提交：有就说明审查没覆盖到最新代码
        CODE_AFTER_REVIEW=""
        if [ "$HAS_REVIEW" -gt 0 ]; then
          REV_A=$(git log -1 --format=%H -G'^- 代码审查：' "$FBRANCH" -- "$FFILE" 2>/dev/null || true)
          REV_B=$(git log -1 --format=%H -G'^- 已处理审查：.*免复审' "$FBRANCH" -- "$FFILE" 2>/dev/null || true)
          REV=$REV_A
          if [ -n "$REV_A" ] && [ -n "$REV_B" ] && git merge-base --is-ancestor "$REV" "$REV_B" 2>/dev/null; then
            REV=$REV_B
          fi
          if [ -n "$REV" ]; then
            CODE_AFTER_REVIEW=$(own_changes commits "$REV" "$FBRANCH" | tr '\n' ' ' | sed 's/ *$//')
          fi
        fi
        printf 'code_after_review: %s\n' "${CODE_AFTER_REVIEW:-无}"
        # 已提交又被撤回的记录（AGENTS.md §1）：功能分支 reflog 中已不可达、改过功能文件、且功能文件里没写明提交号的提交。
        # 内容原样保留在分支上的不算（rebase 到新的 main、只改提交说明的 amend）：按 git patch-id 比对，分支上有同样改动的跳过
        # 一次 rev-list 算出 reflog 里哪些提交已经不在分支上（原来要列出分支的全部历史再逐个比对，提交一多就慢）
        REFLOG_LIST=$(git reflog show --format=%H "refs/heads/$FBRANCH" 2>/dev/null | awk '!s[$0]++' || true)
        UNREACH_LIST=""
        # shellcheck disable=SC2086
        # 从标准输入传入并加 --ignore-missing：reflog 里有已被回收的对象时不会整条命令失败（那样会把撤回记录静默报成“无”），
        # reflog 很长时也不会超出 Windows 的命令行长度上限
        [ -z "$REFLOG_LIST" ] || UNREACH_LIST=$(printf '%s\n' "$REFLOG_LIST" | git rev-list --ignore-missing --stdin --not "$FBRANCH" 2>/dev/null || true)
        KEPT_IDS=""
        for c in $REFLOG_LIST; do
          case "$UNREACH_LIST" in *"$c"*) ;; *) continue ;; esac
          if [ -n "$(git diff-tree --root --no-commit-id --name-only -r "$c" -- "$FFILE" 2>/dev/null)" ]; then
            if [ -z "$KEPT_IDS" ]; then
              # 只算一次：功能分支自己的提交（main 存在时为 main..分支，否则最近 200 个）的补丁指纹
              if [ "$HAS_MAIN" -eq 1 ]; then KEPT_RANGE="main..$FBRANCH"; else KEPT_RANGE="-n 200 $FBRANCH"; fi
              # shellcheck disable=SC2086
              KEPT_IDS=" $(git log --no-color --no-ext-diff --no-merges -p $KEPT_RANGE 2>/dev/null | git patch-id --stable 2>/dev/null | cut -d' ' -f1 | tr '\n' ' ')"
            fi
            pid=$(git show --no-color --no-ext-diff "$c" 2>/dev/null | git patch-id --stable 2>/dev/null | cut -d' ' -f1)
            if [ -n "$pid" ]; then
              case "$KEPT_IDS" in *" $pid "*) continue ;; esac
            fi
            short=$(printf '%.7s' "$c")
            printf '%s\n' "$FCONTENT" | grep -qF "$short" || DROPPED_RECORDS="$DROPPED_RECORDS $short"
          fi
        done
        DROPPED_RECORDS=${DROPPED_RECORDS# }
        printf 'dropped_records: %s\n' "${DROPPED_RECORDS:-无}"
        # “开发中”细分路由（swf/guide/routing.md §10，顺序命中）
        if [ "$REWORK_N" -gt "$REWORK_DONE" ]; then
          # backlog 已重开返工，功能文件还停在上一轮（最后一行可能是“验收报告”），不能按旧进度提示合并
          next_step swf-6-change P17 "$FID 已在 backlog 重开返工第 $REWORK_N 次，功能文件还没登记：在 $FBRANCH 上登记返工（swf/prompts/P17.md 返工第 3 步）"
        elif [ "$PENDING_CHANGE" -gt 0 ]; then
          # approve.sh --change 在记录批准的同一次提交里改标记，所以还有“（待确认）”就是还没批准
          next_step swf-3-feature - "先逐条确认 $FID 变更记录中“待确认”项：先运行 $APPROVE_CMD $FID --change 给开发者看摘要，确认后再用 --chat 记录批准（批准前不继续开发）"
        elif [ "$UNCHECKED" -gt 0 ]; then
          next_step swf-3-feature P7 "连续执行 $FID 未完成的任务（新会话先核对接续）"
        elif [ -n "$CODE_AFTER_REVIEW" ] && case "$LAST_PROG" in "- 代码审查："*没有问题*|"- 已处理审查："*|"- 实际验证："*|"- 验收报告："*) true ;; *) false ;; esac; then
          next_step swf-4-review P10 "最后一次审查之后 $FID 又改了代码（$CODE_AFTER_REVIEW），先补登记任务并复审，再继续验证或验收"
        else
          case "$LAST_PROG" in
            "- 任务："*)
              if [ "$HAS_REVIEW" -eq 0 ]; then
                next_step swf-4-review P10 "对 $FID 做 P10 初审（按 AGENTS.md §3 选审查方式）"
              elif [ "$REWORK_UNREVIEWED" -eq 1 ]; then
                next_step swf-4-review P10 "对 $FID 做返工后的复审：范围从登记返工的提交算起，并重新核对整份方案；返工不能登记免复审（swf/prompts/P17.md）"
              else
                # 审查之后改了哪些文件：全部是测试与验证脚本时提示可登记免复审（AGENTS.md §4，AI 仍要看一眼 diff 确认）
                FIX_FILES=""
                [ -z "${REV:-}" ] || FIX_FILES=$(own_changes files "$REV" "$FBRANCH" | grep -v '^$' | sort -u || true)
                NON_TEST=$(printf '%s\n' "$FIX_FILES" | grep -v '^$' | grep -Ev "$TEST_PATH_RE" || true)
                if [ -n "$FIX_FILES" ] && [ -z "$NON_TEST" ]; then
                  printf 'fix_scope: 只改测试与验证脚本（%s）\n' "$(printf '%s\n' "$FIX_FILES" | tr '\n' ' ' | sed 's/ *$//')"
                  next_step swf-4-review P11 "核对 diff 确认 $FID 仅改测试/验证脚本后，按 P11 登记免复审再做 P12（有疑问则复审）"
                else
                  [ -z "$FIX_FILES" ] || printf 'fix_scope: 含业务代码或配置（%s）\n' "$(printf '%s\n' "$NON_TEST" | head -n 5 | tr '\n' ' ' | sed 's/ *$//')"
                  next_step swf-4-review P10 "对 $FID 做 P10 复审（符合 AGENTS.md §4 免复审条件可走 P11）"
                fi
              fi
              ;;
            "- 代码审查："*没有问题*) reverify_ac; next_step swf-5-deliver P12 "对 $FID 做实际验证$REVERIFY_NOTE$S4_P12_NOTE" ;;
            "- 已处理审查："*)
              if [ "$HAS_REVIEW" -eq 0 ]; then
                next_step swf-4-review P10 "$FID 还没有代码审查记录（初审不能免复审）：先做 P10 初审"
              else
                reverify_ac; next_step swf-5-deliver P12 "对 $FID 做实际验证$REVERIFY_NOTE$S4_P12_NOTE"
              fi ;;
            "- 实际验证："*，中断*)
              # INTR：进度末尾连续几行“实际验证：…中断”（上面读功能文件时已算出）
              if [ "$INTR" -ge 2 ]; then
                next_step swf-5-deliver P12 "$FID 的实际验证已连续中断 $INTR 次：停下把中断原因汇报给开发者，由他决定怎么处理，不要再自己重试"
              else
                reverify_ac
                next_step swf-5-deliver P12 "$FID 上次实际验证中断：排除原因后重新验证，作为下一次（第 N+1 次）记录$REVERIFY_NOTE$S4_P12_NOTE"
              fi
              ;;
            "- 代码审查："*) next_step swf-4-review P11 "逐条核实并处理 $FID 的审查结论" ;;
            "- 实际验证："*"，全部通过"|"- 实际验证："*"，全部通过（"*) next_step swf-5-deliver P13 "$FID 实际验证全部通过：出验收报告" ;;
            "- 实际验证："*) reverify_ac; next_step swf-5-deliver P12 "$FID 实际验证还有未决项：缺条件/替代环境请开发者决定，不通过加任务，处理完前不出报告" ;;
            "- 验收报告："*)
              MC=$(appr_from "$AFC" merge)
              TIP=$(git rev-parse -q --verify "$FBRANCH" 2>/dev/null || true)
              if [ -n "$MC" ] && [ -n "$TIP" ] && git merge-base --is-ancestor "$MC" "$TIP" 2>/dev/null && [ -z "$(git diff --name-only "$MC" "$TIP" | grep -v '^docs/approvals/' || true)" ]; then
                printf 'approval: 已批准合并\n'
                next_step swf-5-deliver P13 "开发者已批准合并 $FID：用 merge --no-ff 合回 main，标为“已完成”，删除功能分支"
              else
                next_step swf-5-deliver P13 "等开发者试用 $FID：验收报告提交的同一条回复里运行 $APPROVE_CMD $FID --merge 原样贴摘要与版本码，给出 1. 确认合并 / 2. 试用发现问题；开发者确认后用 --chat 记录批准并合并（分支保护加 --record-only）；发现问题走 P13 试用反馈"
              fi
              ;;
            "- 试用反馈："*) next_step swf-5-deliver P13 "为 $FID 的试用反馈逐条核实并拟定修复任务，请开发者确认（swf/prompts/P13.md）" ;;
            "- 返工："*) next_step swf-6-change P17 "$FID 已登记返工：拟定修复任务和要取消勾选的 AC，先在回复正文中请开发者确认，确认后再写进功能文件并提交（swf/prompts/P17.md 返工第 4–5 步）" ;;
            *) next_step swf-1-session P8 "从 $FID 的进度判断不出下一步，先核对接续" ;;
          esac
        fi
      else
        printf 'feature_file: 未在分支 %s 找到 docs/features/%s-*.md\n' "$FBRANCH" "$FID"
        if [ "$REWORK_N" -gt 0 ] && ! git rev-parse --verify -q "refs/heads/$FBRANCH" >/dev/null; then
          next_step swf-6-change P17 "$FID 已在 backlog 重开返工第 $REWORK_N 次：从 main 拉出 $FBRANCH 并登记返工（swf/prompts/P17.md 返工第 3 步）"
        else
          next_step swf-1-session P8 "核对 $FID：功能分支上找不到功能文件"
        fi
      fi
    fi
    exit 0
  fi
done

if [ -n "$WAIT_NEW" ]; then
  printf 'active_feature: 无（剩下的功能都在等前置功能）\n'
  next_step - - "剩下未开始的功能都在等前置功能（如 ${WAIT_NEW%%"$SEP"*} 等 ${WAIT_NEW#*"$SEP"}），没有能开始的：先核对 docs/backlog.md 的“依赖的功能”与状态是否写对，有误时请开发者确认后修改"
  exit 0
fi
printf 'active_feature: 全部已完成\n'
next_step - - "全部功能已完成，汇报可交付的状态和遗留项；开发者要做新的改动、修接入前已有代码的问题或优化老代码时，走 swf-6-change（P15）在 backlog 新增一项"
