#!/bin/sh
# 开发者批准：四类关键确认（AGENTS.md §1）在这里生成附内容指纹的批准记录，写入 docs/approvals/，
# 并在同一次提交里完成批准带来的状态变更；提交钩子只认这些记录。
#   核心文档：状态行“草稿”改为“已确认”
#   功能文件：backlog 中“待确认”改为“开发中”，提交后从 main 拉出并切到 feat/Fxxx
#   --change：功能文件变更记录中的“（待确认）”改为“（已确认）”
#   --merge：批准记录提交在功能分支上，然后切回 main、merge --no-ff、backlog 改为“已完成”并提交、删除功能分支
#            （合并有冲突时撤销合并、留下批准记录，交给 AI 手动合并；main 有分支保护要提 PR 时加 --record-only，只记录批准）
#
# 两种批准方式（.swf.local.md 中的 approval 项，默认 chat）：
#   chat（对话确认）：
#     1. AI 运行 sh swf/bin/approve.sh <对象>：只做前置检查，输出“待确认内容”的摘要和版本码，不写记录；
#     2. AI 把摘要原样放进回复正文，请开发者确认；
#     3. 开发者在之后的回复里明确确认后，AI 运行 sh swf/bin/approve.sh <对象> --chat <版本码> "<开发者的原话>"：
#        版本码与当前内容一致才写入记录（预览之后内容改过，要重新预览给开发者看）。
#   window（窗口批准，更严格）：AI 运行后弹出独立的终端窗口，开发者在窗口里看同样的摘要、按 y 批准；
#     AI 的命令行连不到这个窗口，不能在窗口里代答。也可以加 --window 临时使用。
#     两种方式写出的记录格式相同，pre-commit 分不出来：都防不住绕开本脚本直接写记录（swf/guide/confirm.md §9.5）。
#
# 用法：
#   sh swf/bin/approve.sh Fxxx                确认功能文件（P6 之前，在 main 上）
#   sh swf/bin/approve.sh Fxxx --change       确认变更记录中“（待确认）”的项（功能分支上）
#   sh swf/bin/approve.sh Fxxx --merge        试用通过，批准合并（功能分支上，验收报告之后）；加 --record-only 只记录批准、不合并
#   sh swf/bin/approve.sh docs/project.md     确认核心文档（open-questions / project / backlog，在 main 上）
#   加 --chat <版本码> "<原话>"：对话确认时记录批准
#   加 --window：用窗口批准；加 --here：窗口批准但不弹窗口，在当前终端作答（开发者自己运行时）
# Windows PowerShell：powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/approve.sh F003
#
# 环境变量：SWF_APPROVAL_MODE=window 改用窗口批准（只能改严：.swf.local.md 设了 window 时，设成 chat 也无效）；SWF_APPROVE_WINDOW=off 窗口批准时不弹窗口（同 --here）；
#   SWF_APPROVE_TERMINAL 自定义打开窗口的命令前缀（脚本执行 “$SWF_APPROVE_TERMINAL sh <窗口脚本>”）；
#   SWF_APPROVE_WAIT 最长等待秒数（默认 590）。

set -eu
cd "$(dirname "$0")/../.." || exit 1
NL='
'

# 在批准窗口里运行时，把结论同时写给等待中的 AI 一侧
report() { [ -z "${SWF_APPROVE_RESULT:-}" ] || printf '%s\n' "$1" >> "$SWF_APPROVE_RESULT"; }
die() { printf 'approve: %s\n' "$1" >&2; report "$1"; exit "${2:-1}"; }

TARGET=${1:-}
MODE=""; HERE=0; FORCE_WIN=0; CHAT=0; CODE=""; QUOTE=""; RO=""
[ "$#" -gt 0 ] && shift
while [ "$#" -gt 0 ]; do
  case "$1" in
    --change|--merge) [ -z "$MODE" ] || die "--change 与 --merge 只能选一个" 2; MODE=$1 ;;
    --record-only) RO=--record-only ;;
    --here) HERE=1 ;;
    --window) FORCE_WIN=1 ;;
    --chat)
      [ "$#" -ge 3 ] || die "用法：… --chat <版本码> \"<开发者的原话>\"" 2
      CHAT=1; CODE=$2; QUOTE=$3; shift 2 ;;
    *) die "未知参数：$1（可用 --change、--merge、--record-only、--chat、--window、--here）" 2 ;;
  esac
  shift
done
[ -z "$RO" ] || [ "$MODE" = "--merge" ] || die "--record-only 只用于 --merge（main 有分支保护、要提 PR / MR 合并时）" 2
case "$TARGET" in
  docs/open-questions.md|docs/project.md|docs/backlog.md) [ -z "$MODE" ] || die "核心文档不需要 $MODE" 2 ;;
  F[0-9]*) case "$TARGET" in *[!A-Za-z0-9]*) die "功能编号不合法：$TARGET" 2 ;; esac ;;
  *) die "用法：sh swf/bin/approve.sh Fxxx [--change|--merge] | docs/open-questions.md | docs/project.md | docs/backlog.md（可加 --chat <版本码> \"<原话>\"、--window、--here）" 2 ;;
esac

# 批准方式：chat（默认）或 window。以 .swf.local.md 为准；环境变量 SWF_APPROVAL_MODE 只能改成更严的 window，
# 不能把开发者配置的 window 改回 chat（免得 AI 用一个环境变量绕过窗口批准）
APPROVAL=""
if [ -f .swf.local.md ]; then
  APPROVAL=$(LC_ALL=C tr -d '\r' < .swf.local.md | sed -n 's/^approval:[[:space:]]*\([a-z]*\).*/\1/p' | head -n 1)
fi
[ "${SWF_APPROVAL_MODE:-}" != "window" ] || APPROVAL=window
[ "$APPROVAL" = "window" ] || APPROVAL=chat
WIN=0
if [ "$APPROVAL" = "window" ] || [ "$FORCE_WIN" -eq 1 ] || [ "$HERE" -eq 1 ] || [ -n "${SWF_APPROVE_IN_WINDOW:-}" ]; then
  WIN=1
fi
if [ "$CHAT" -eq 1 ] && [ "$WIN" -eq 1 ]; then
  die "现在用的是窗口批准（.swf.local.md 中 approval: window，或用了 --window / --here），不能用 --chat 记录对话确认" 2
fi

TTY=/dev/tty
has_tty() { (: < "$TTY") 2>/dev/null; }
# 窗口批准时，不弹窗口、直接在当前终端作答的情形：--here、SWF_APPROVE_WINDOW=off，或已经在批准窗口里
INLINE=0
if [ "$WIN" -eq 1 ] && { [ "$HERE" -eq 1 ] || [ "${SWF_APPROVE_WINDOW:-}" = "off" ] || [ -n "${SWF_APPROVE_IN_WINDOW:-}" ]; }; then
  INLINE=1
  if ! has_tty; then
    if [ -n "${SWF_APPROVE_IN_WINDOW:-}" ]; then
      die "批准窗口里检测不到交互式终端，无法作答" 3
    fi
    die "检测不到交互式终端：不弹窗口时，本命令必须由开发者在自己的终端里运行（去掉 --here / SWF_APPROVE_WINDOW=off 可改为弹出批准窗口）" 3
  fi
fi

ask() { printf '%s' "$1"; REPLY=""; IFS= read -r REPLY < "$TTY" || true; }
yes_no() {
  while :; do
    ask "$1 [y 批准 / n 不批准]："
    case "$REPLY" in
      y|Y) return 0 ;;
      n|N) return 1 ;;
    esac
  done
}

git rev-parse --verify -q HEAD >/dev/null || die "仓库还没有任何提交"
BRANCH=$(git symbolic-ref --short HEAD 2>/dev/null || echo "")
WHO=$(git config user.name 2>/dev/null || echo "未知")
NOW=$(date '+%Y-%m-%d %H:%M')
ARGS="$TARGET${MODE:+ $MODE}${RO:+ $RO}"
CMD_TEXT="sh swf/bin/approve.sh $ARGS"
SHORT=$(git rev-parse --short HEAD)

# 取某一节（## 标题）的内容：去掉行尾空白（标题行尾多个空格也能认出），代码块里的示例默认不输出；
# 第 2 个参数为 1 时连代码块一起原样输出（给开发者看的验收报告）
sec() { awk -v h="## $1" -v keep="${2:-0}" '
  { sub(/[ \t]+$/, "") }
  /^```/ { fc = !fc; if (f && keep) print; next }
  !fc && $0 == h { f = 1; next }
  !fc && /^## / { f = 0 }
  f && (!fc || keep)'; }
clean_or_die() {
  git diff --quiet HEAD -- "$1" 2>/dev/null || die "$1 有未提交的改动：批准的是已提交的版本，先让 AI 提交后再运行"
}
indent() { sed 's/^/  /'; }
# 功能分支在 <起点>..<终点> 之间自己改了 docs/ 以外内容的提交（与 status.sh 的 own_changes 相同）：
#   纯 SWF 升级提交（改了 swf/VERSION 且全部文件都在 SWF 升级白名单内）不算业务改动；
#   只看第一父提交链（合并 main 带进来的提交不算）；合并提交本身有改动（解决冲突时改的）也算
own_changes() {
  git -c core.quotepath=false log --first-parent --no-merges --name-only --format='=== %h' "$1..$2" 2>/dev/null | awk '
    function flush() {
      if (h == "" || !non_doc) return
      if (has_ver && !non_swf) return
      print h
    }
    /^=== / { flush(); h = substr($0, 5); has_ver = 0; non_doc = 0; non_swf = 0; next }
    $0 == "" { next }
    {
      f = $0
      if (f == "swf/VERSION") has_ver = 1
      if (f !~ /^docs\//) non_doc = 1
      if (f !~ /^(docs|swf)\// && f != "AGENTS.md" && f != ".claude/CLAUDE.md" && f != ".claude/settings.json" && f != ".gemini/settings.json" && f != ".gitattributes" && f != ".gitignore" && f != "CLAUDE.md" && f != "GEMINI.md") non_swf = 1
    }
    END { flush() }'
  for m in $(git rev-list --first-parent --merges "$1..$2" 2>/dev/null); do
    [ -z "$(git diff-tree --cc --no-commit-id --name-only -r "$m" -- . ':(exclude)docs' 2>/dev/null)" ] || git rev-parse --short "$m"
  done
}
# 已提交的 docs/backlog.md 中某个功能的状态（按表头找“编号”“状态”两列，与 status.sh 一致）
backlog_state() {
  git show HEAD:docs/backlog.md 2>/dev/null | LC_ALL=C tr -d '\r' | awk -F'|' -v t="$1" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    {
      if (in_table) {
        if ($0 !~ /^\|/) exit
        if ($0 ~ /^\|[ \t:-]+\|/) next
        if (trim($idcol) == t) { print trim($scol); exit }
        next
      }
      if ($0 ~ /^\|/) {
        idcol = 0; scol = 0
        for (i = 2; i < NF; i++) { h = trim($i); if (h == "编号") idcol = i; if (h == "状态") scol = i }
        if (idcol > 0 && scol > 0) in_table = 1
      }
    }'
}

# ---- 批准窗口 ----
sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

# 打开一个独立的终端窗口执行 “sh <窗口脚本>”；没有可用的图形终端时返回 1
launch_window() {
  ws=$1; title=$2
  if [ -n "${SWF_APPROVE_TERMINAL:-}" ]; then
    # shellcheck disable=SC2086
    ( $SWF_APPROVE_TERMINAL sh "$ws" ) </dev/null >/dev/null 2>&1 &
    return 0
  fi
  case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*)
      mt=$(command -v mintty 2>/dev/null || true)
      [ -n "$mt" ] || { [ -x /usr/bin/mintty ] && mt=/usr/bin/mintty; } || return 1
      ( "$mt" -t "$title" -s 110,40 -o Locale=C -o Charset=UTF-8 -e "$(command -v sh)" "$ws" ) </dev/null >/dev/null 2>&1 &
      ;;
    Darwin)
      command -v osascript >/dev/null 2>&1 || return 1
      as=$(printf 'sh %s; exit' "$(sq "$ws")" | sed 's/\\/\\\\/g; s/"/\\"/g')
      ( osascript -e "tell application \"Terminal\" to do script \"$as\"" -e 'tell application "Terminal" to activate' ) </dev/null >/dev/null 2>&1 &
      ;;
    *)
      [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || return 1
      for t in gnome-terminal konsole xfce4-terminal x-terminal-emulator xterm; do
        command -v "$t" >/dev/null 2>&1 || continue
        case "$t" in
          gnome-terminal) ( gnome-terminal --title="$title" -- sh "$ws" ) </dev/null >/dev/null 2>&1 & ;;
          xfce4-terminal) ( xfce4-terminal -T "$title" -x sh "$ws" ) </dev/null >/dev/null 2>&1 & ;;
          *) ( "$t" -e sh "$ws" ) </dev/null >/dev/null 2>&1 & ;;
        esac
        return 0
      done
      return 1
      ;;
  esac
  return 0
}

# 窗口批准时调用：在当前终端作答（INLINE），或弹出批准窗口、等它结束后把结果交给 AI 并退出
need_terminal() {
  [ "$INLINE" -eq 0 ] || return 0
  gd=$(git rev-parse --absolute-git-dir)
  res="$gd/swf-approve-$$.res"; ws="$gd/swf-approve-$$.sh"
  rm -f "$res"
  {
    printf '#!/bin/sh\n'
    printf 'printf "pid=%%s\\n" "$$" >> %s\n' "$(sq "$res")"
    printf 'cd %s || exit 1\n' "$(sq "$(pwd)")"
    printf 'printf "==== SWF 批准窗口：%%s ====\\n这是 AI 为你打开的批准窗口。请阅读后作答，AI 无法在这里替你回答。\\n\\n" %s\n' "$(sq "$CMD_TEXT")"
    printf 'SWF_APPROVE_IN_WINDOW=1 SWF_APPROVE_RESULT=%s sh swf/bin/approve.sh %s\n' "$(sq "$res")" "$ARGS"
    printf 'rc=$?\nprintf "rc=%%s\\n" "$rc" >> %s\n' "$(sq "$res")"
    printf 'if [ "$rc" -eq 0 ]; then printf "\\n窗口 3 秒后自动关闭。\\n"; sleep 3; else printf "\\n按回车关闭窗口。"; read _ < /dev/tty || true; fi\n'
    printf 'rm -f "$0"\n'
  } > "$ws"
  if launch_window "$ws" "SWF 批准 $TARGET"; then
    printf '已弹出批准窗口（%s），等待开发者在窗口中作答……\n' "$CMD_TEXT"
    wait_window "$res" && st=0 || st=$?
    case "$st" in
      0)
        rc=$(sed -n 's/^rc=//p' "$res" | tail -n 1)
        msg=$(grep -vE '^(pid|rc)=' "$res" | sed 's/^已批准并提交：//' || true)
        rm -f "$res"
        if [ "$rc" = "0" ]; then
          printf '\n开发者已在窗口中批准：%s\n' "$msg"
          # 窗口里的那次运行已经做完状态变更，并把实际的下一步（如合并有冲突）写在结论里
          case "$msg" in *下一步：*) ;; *) printf '下一步：%s\n' "$NEXT_AFTER" ;; esac
          exit 0
        fi
        printf '\n开发者没有批准（窗口中的结果）：\n%s\n' "${msg:-（没有说明）}" >&2
        exit 1
        ;;
      11) rm -f "$res" "$ws"; die "批准窗口被关闭了，没有完成批准。请问开发者要修改什么；需要时重新运行 $CMD_TEXT" ;;
      12) die "已等待 $((WAIT / 60)) 分钟，开发者还没在窗口中完成批准；窗口仍然有效。开发者完成后说一声，再用 sh swf/bin/status.sh 核对 approval" 4 ;;
    esac
    rm -f "$res"   # 10：窗口没有打开（例如图形终端启动失败），按下面的方式处理
  fi
  rm -f "$ws"
  if has_tty; then
    printf '没能弹出批准窗口，改在当前终端作答。\n'
    INLINE=1
    return 0
  fi
  die "没能弹出批准窗口（例如在 SSH、无图形界面或 AI 工具的后台终端中）。可以改用对话确认（.swf.local.md 中 approval: chat），或请开发者在自己的终端运行：$CMD_TEXT --here（Windows PowerShell：powershell -NoProfile -File swf/bin/sh.ps1 swf/bin/approve.sh $ARGS --here）" 3
}

WAIT=${SWF_APPROVE_WAIT:-590}
OPEN_WAIT=${SWF_APPROVE_OPEN_WAIT:-30}
# 等窗口结束：0 已有结论；10 窗口没打开；11 窗口被关闭但没有结论；12 超时
wait_window() {
  t=0; pid=""
  while :; do
    if [ -f "$1" ]; then
      [ -n "$pid" ] || pid=$(sed -n 's/^pid=//p' "$1" | head -n 1)
      grep -q '^rc=' "$1" && return 0
    fi
    if [ -z "$pid" ]; then
      [ "$t" -lt "$OPEN_WAIT" ] || return 10
    elif ! kill -0 "$pid" 2>/dev/null; then
      sleep 1
      grep -q '^rc=' "$1" 2>/dev/null && return 0
      return 11
    fi
    [ "$t" -lt "$WAIT" ] || return 12
    sleep 1; t=$((t + 1))
  done
}

# ---- 批准带来的状态变更（在工作区里改，和批准记录一起提交；改之前这些文件都已确认与 HEAD 一致）----
# 用临时文件改写，逐行保留原有的换行符（CRLF 的行只改 \r 之前的内容）
rewrite() { f=$1; shift; awk "$@" "$f" > "$f.swf-tmp" && mv "$f.swf-tmp" "$f"; }
# 核心文档：前 10 行里的“状态：草稿”改为“状态：已确认”
set_doc_confirmed() {
  rewrite "$1" 'NR <= 10 && !d { l = $0; sub(/\r$/, "", l); if (l == "状态：草稿") { sub(/状态：草稿/, "状态：已确认"); d = 1 } } { print }'
}
# backlog：某个功能的状态从 from 改为 to（按表头找“编号”“状态”两列，只改首个含这两列的表格；用 | 重新拼行，其余字符不动）
set_backlog_state() {
  rewrite docs/backlog.md -F'|' -v OFS='|' -v t="$1" -v from="$2" -v to="$3" '
    function trim(s) { gsub(/^[ \t\r]+|[ \t\r]+$/, "", s); return s }
    {
      if (in_table) {
        if ($0 !~ /^\|/) in_table = 0
        else if (!done && $0 !~ /^\|[ \t:-]+\|/ && trim($idcol) == t && trim($scol) == from) { sub(from, to, $scol); done = 1 }
      } else if (!found && $0 ~ /^\|/) {
        idcol = 0; scol = 0
        for (i = 2; i < NF; i++) { h = trim($i); if (h == "编号") idcol = i; if (h == "状态") scol = i }
        if (idcol > 0 && scol > 0) { in_table = 1; found = 1 }
      }
      print
    }'
}
# 功能文件：“## 变更记录”一节中的“（待确认）”全部改为“（已确认）”
mark_changes_confirmed() {
  rewrite "$1" '{ l = $0; sub(/[ \t\r]+$/, "", l) } l ~ /^```/ { fc = !fc } !fc && l ~ /^## / { f = (l == "## 变更记录") } f { gsub(/（待确认）/, "（已确认）") } { print }'
}

# 追加一行批准记录，连同 APPLY 改好的状态文件（STATE_FILE）一起提交，不带上暂存区里的其他改动；
# 提交失败时撤回这次写入和状态改动
record() {
  file=$1; line=$2; msg=$3
  mkdir -p docs/approvals
  existed=0
  if git cat-file -e "HEAD:$file" 2>/dev/null; then existed=1; clean_or_die "$file"; fi
  if [ -n "$STATE_FILE" ]; then
    $APPLY
    if git diff --quiet HEAD -- "$STATE_FILE"; then
      die "没能在 $STATE_FILE 中完成状态变更（内容和预期的不一样），没有写批准记录；请把情况告诉 AI"
    fi
  fi
  if [ ! -f "$file" ]; then
    printf '# 批准记录\n\n由 swf/bin/approve.sh 根据开发者的确认生成，只追加，不手工修改（AGENTS.md §1）。\n格式：时间 | 类型 | 对象 | 内容指纹或提交 | 批准人 | 说明\n\n' > "$file"
  fi
  printf '%s\n' "$line" >> "$file"
  # shellcheck disable=SC2086
  git add -- "$file" $STATE_FILE
  # shellcheck disable=SC2086
  if git commit -q --only -m "$msg" -- "$file" $STATE_FILE; then
    printf '\n已批准并提交：%s\n' "$msg"
    report "已批准并提交：$msg"
  else
    if [ "$existed" -eq 1 ]; then
      git checkout -q HEAD -- "$file"
    else
      git rm -q --cached -f -- "$file" >/dev/null 2>&1 || true
      rm -f "$file"
    fi
    [ -z "$STATE_FILE" ] || git checkout -q HEAD -- "$STATE_FILE"
    die "批准记录提交失败（见上方钩子输出），已撤回这次写入和状态改动，没有留下批准记录。请把情况告诉 AI 处理后重新运行"
  fi
}

# 批准提交之后的动作：功能文件批准后拉出功能分支
after_feature() {
  if git checkout -q -b "feat/$FID"; then
    printf '已拉出并切换到 feat/%s\n' "$FID"
  else
    NEXT_AFTER="批准与 backlog 已提交，但没能拉出 feat/$FID：检查原因后在 main 上执行 git checkout -b feat/$FID，再按 P7 连续执行任务"
  fi
}
# 合并批准后：切回 main、merge --no-ff、backlog 改为“已完成”并提交、删除功能分支；哪一步失败就停下，交给 AI 手动完成
after_merge() {
  [ -z "$RO" ] || return 0
  manual="在 main 上执行 git merge --no-ff feat/$FID（有冲突就解决并提交），把 docs/backlog.md 中 $FID 改为“已完成”并提交，再删除 feat/$FID"
  if ! git checkout -q main; then
    NEXT_AFTER="批准已记录在 feat/$FID 上，但没能切到 main：$manual"; return 0
  fi
  if ! git merge -q --no-ff -m "merge: $FID 合并到 main" "feat/$FID"; then
    git merge --abort >/dev/null 2>&1 || true
    NEXT_AFTER="批准已记录在 feat/$FID 上；合并有冲突，已撤销这次合并：$manual"; return 0
  fi
  set_backlog_state "$FID" 开发中 已完成
  if git diff --quiet -- docs/backlog.md; then
    NEXT_AFTER="已合并到 main，但 docs/backlog.md 中 $FID 不是“开发中”，没有自动改状态：核对后改为“已完成”并提交，再删除 feat/$FID"; return 0
  fi
  if ! git commit -q --only -m "docs: $FID 已完成" -- docs/backlog.md; then
    git checkout -q HEAD -- docs/backlog.md
    NEXT_AFTER="已合并到 main，但把 $FID 标为“已完成”的提交失败（见上方钩子输出）：处理后改为“已完成”并提交，再删除 feat/$FID"; return 0
  fi
  git branch -q -d "feat/$FID" || NEXT_AFTER="已合并并标为“已完成”，但没能删除 feat/$FID：确认它已合并后执行 git branch -d feat/$FID"
}

# 记录之后：做批准带来的后续动作（AFTER），再告诉 AI 下一步（窗口里运行时同时写给等待中的 AI 一侧）
done_next() {
  [ -z "$AFTER" ] || $AFTER
  printf '下一步：%s\n' "$NEXT_AFTER"
  report "下一步：$NEXT_AFTER"
  exit 0
}

# 前置检查都通过、摘要（SUMMARY）准备好之后调用（APPLY / STATE_FILE / AFTER / NEXT_AFTER 由各对象事先设好）：
#   finish <记录文件> <类型> <对象> <指纹或提交> <窗口里的提问> <窗口批准时的说明> <提交说明>
finish() {
  code_now=$(printf '%.8s' "$4")
  if [ "$WIN" -eq 0 ]; then
    if [ "$CHAT" -eq 0 ]; then
      printf '%s\n\n版本码：%s\n\n' "$SUMMARY" "$code_now"
      printf '（给 AI）把上面“待确认”的内容原样放进回复正文，再用编号选项（第 1 项以“1. 确认…”开头）请开发者确认。开发者在之后的回复中明确回复“确认”“同意”或选定确认编号（如“1”）后，运行：\n'
      printf '  %s --chat %s "<开发者的原话>"\n' "$CMD_TEXT" "$code_now"
      printf '脚本会在记录批准的同时完成上面“批准后”列出的状态变更，不要再手工修改。开发者没有明确确认（包括只回复“继续”“好”）时不要运行；内容改过就重新运行本命令，给开发者看新的版本。\n'
      exit 0
    fi
    [ "$CODE" = "$code_now" ] || die "版本码不符（当前内容是 $code_now，传入的是 ${CODE:-空}）：内容在给开发者看过之后改过，重新运行 $CMD_TEXT 给开发者看最新的内容"
    q=$(printf '%s' "$QUOTE" | tr '\r\n' '  ' | sed 's/|/｜/g; s/^[[:space:]]*//; s/[[:space:]]*$//')
    [ -n "$q" ] || die "缺少开发者的原话：--chat 后面要带上开发者确认时说的话" 2
    record "$1" "- $NOW | $2 | $3 | $4 | $WHO | 对话确认：$q" "$7"
    done_next
  fi
  need_terminal
  printf '%s\n\n' "$SUMMARY"
  yes_no "$5" || die "未批准：把意见告诉 AI，修改并提交后重新运行本命令"
  record "$1" "- $NOW | $2 | $3 | $4 | $WHO | $6" "$7"
  if [ -z "${SWF_APPROVE_IN_WINDOW:-}" ]; then
    printf '回到 AI 会话说“继续”，由它接着做下一步。\n'
  fi
  done_next
}

APPLY=""; STATE_FILE=""; AFTER=""
case "$TARGET" in
  docs/*)
    # ---- 核心文档 ----
    [ "$BRANCH" = "main" ] || die "核心文档在 main 上确认，当前分支：${BRANCH:-分离的 HEAD}"
    git cat-file -e "HEAD:$TARGET" 2>/dev/null || die "$TARGET 还没有提交"
    clean_or_die "$TARGET"
    CONTENT=$(git show "HEAD:$TARGET" | LC_ALL=C tr -d '\r')
    printf '%s\n' "$CONTENT" | head -n 10 | grep -qx '状态：草稿' || die "$TARGET 不是草稿状态，不需要确认"
    STATE_FILE=$TARGET; APPLY="set_doc_confirmed $TARGET"
    NEXT_AFTER="$TARGET 已改为“已确认”（与批准记录同一次提交），按 sh swf/bin/status.sh 继续"
    HASH=$(printf '%s\n' "$CONTENT" | sh swf/bin/approval-hash.sh doc)
    BODY=$(printf '%s\n' "$CONTENT" | awk -v target="$TARGET" '
      function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
      /^```/ { fc = !fc; next }
      !fc && /^##+ / {
        if (nh < 15) { heads = heads "\n  " $0; nh++ }
        sec = $0; next
      }
      !fc && NR > 1 && $0 !~ /^# / && $0 != "状态：草稿" && $0 != "状态：已确认" && $0 !~ /^[[:space:]]*$/ {
        if (nraw < 12) { raw = raw "\n  " $0; nraw++ }
      }
      !fc && target == "docs/open-questions.md" && !oq_done {
        if ($0 !~ /^\|/) { if (oq_tbl) oq_done = 1; next }
        n = split($0, a, "|")
        if (!oq_tbl) {
          c_id = c_item = c_tmp = c_st = c_res = 0
          for (i = 2; i < n; i++) {
            h = trim(a[i])
            if (h == "编号") c_id = i
            else if (h == "事项") c_item = i
            else if (h ~ /临时方案/) c_tmp = i
            else if (h == "答复状态" || h == "状态") c_st = i
            else if (h == "结论") c_res = i
          }
          if (c_id && c_item) oq_tbl = 1
          next
        }
        if ($0 ~ /^\|[ \t:-]+\|/) next
        id = trim(a[c_id]); item = trim(a[c_item])
        if (id == "" && item == "") next
        st = (c_st ? trim(a[c_st]) : "")
        res = (c_res ? trim(a[c_res]) : "")
        tmp = (c_tmp ? trim(a[c_tmp]) : "")
        oq_n++
        if (st == "已答复") oq_ans++; else oq_pend++
        if (oq_shown < 20) {
          note = (res != "" ? "结论：" res : (tmp != "" ? "临时方案：" tmp : "无"))
          oq_lines = oq_lines "\n  " id ". " item "｜" (st != "" ? st : "未标") "｜" note
          oq_shown++
        }
        next
      }
      !fc && target == "docs/backlog.md" && !bl_done {
        if ($0 !~ /^\|/) { if (bl_tbl) bl_done = 1; next }
        n = split($0, a, "|")
        if (!bl_tbl) {
          c_id = c_fn = c_dep = c_st = 0
          for (i = 2; i < n; i++) {
            h = trim(a[i])
            if (h == "编号") c_id = i
            else if (h == "功能") c_fn = i
            else if (h == "依赖的功能") c_dep = i
            else if (h == "状态") c_st = i
          }
          if (c_id && c_fn) bl_tbl = 1
          next
        }
        if ($0 ~ /^\|[ \t:-]+\|/) next
        id = trim(a[c_id]); fn = trim(a[c_fn])
        if (id == "" && fn == "") next
        st = (c_st ? trim(a[c_st]) : "")
        dep = (c_dep ? trim(a[c_dep]) : "")
        bl_n++
        if (bl_shown < 20) {
          bl_lines = bl_lines "\n  " id " " fn "｜状态：" (st != "" ? st : "—") (dep != "" && dep != "—" ? "｜依赖：" dep : "")
          bl_shown++
        }
        next
      }
      !fc && target == "docs/project.md" {
        if ($0 ~ /^\|/) {
          n = split($0, a, "|")
          if (!pr_tbl && !cs_tbl) {
            c_cap = c_pick = c_ver = 0
            c_lang = c_std = c_tool = 0
            for (i = 2; i < n; i++) {
              h = trim(a[i])
              if (h == "能力") c_cap = i
              else if (h == "选型") c_pick = i
              else if (h == "版本") c_ver = i
              else if (h ~ /^语言/) c_lang = i
              else if (h ~ /规范/) c_std = i
              else if (h ~ /检查工具/) c_tool = i
            }
            if (c_cap && c_pick) pr_tbl = 1
            else if (c_lang && c_std) cs_tbl = 1
            next
          }
          if ($0 ~ /^\|[ \t:-]+\|/) next
          if (pr_tbl) {
            cap = trim(a[c_cap]); pick = trim(a[c_pick]); ver = (c_ver ? trim(a[c_ver]) : "")
            if (cap != "" && pick != "" && pr_shown < 25) {
              pr_lines = pr_lines "\n  " cap "：" pick (ver != "" && ver != "—" ? " " ver : "")
              pr_shown++
            }
          } else if (cs_tbl) {
            lang = trim(a[c_lang]); std = trim(a[c_std]); tool = (c_tool ? trim(a[c_tool]) : "")
            if (lang != "" && std != "" && cs_shown < 10) {
              cs_lines = cs_lines "\n  " lang "：" std (tool != "" && tool != "—" ? "（工具：" tool "）" : "")
              cs_shown++
            }
          }
          next
        } else {
          pr_tbl = 0; cs_tbl = 0
        }
        # §4 最多列 8 行；测试层级、冒烟测试、生产环境要开发者确认，排在后面也照列（排除清单等写长了不会把它们挤掉）
        if (sec ~ /^## 4(\.|、|．| )/ && $0 ~ /^- / && (ns4 < 8 || $0 ~ /^- (\*\*)?(测试层级|冒烟测试|生产环境)/)) {
          s4_lines = s4_lines "\n  " $0; ns4++
        }
        if (sec ~ /^## 5(\.|、|．| )/ && $0 !~ /^[[:space:]]*$/ && ns5 < 10) {
          s5_lines = s5_lines "\n  " $0; ns5++
        }
      }
      END {
        if (target == "docs/open-questions.md") {
          if (oq_n > 0) {
            printf "【待确认事项】共 %d 项（已答复 %d / 待答复 %d%s）%s", oq_n, oq_ans, oq_pend, (oq_n > 20 ? "，仅列前 20 项" : ""), oq_lines
          } else {
            printf "【内容摘要】%s", (raw != "" ? raw : "\n  （空）")
          }
        } else if (target == "docs/backlog.md") {
          if (bl_n > 0) {
            printf "【功能清单】共 %d 个%s%s", bl_n, (bl_n > 20 ? "（仅列前 20 个）" : ""), bl_lines
          } else {
            printf "【内容摘要】%s", (raw != "" ? raw : "\n  （空）")
          }
        } else {
          out = ""
          if (pr_shown > 0) out = out "【技术选型要点】" pr_lines "\n"
          if (cs_shown > 0) out = out "【编码规范】" cs_lines "\n"
          if (ns4 > 0) out = out "【启动与验证】" s4_lines "\n"
          if (ns5 > 0) out = out "【项目红线】" s5_lines "\n"
          if (heads != "") out = out "【各节】" heads
          else if (out == "") out = "【内容摘要】" (raw != "" ? raw : "\n  （空）")
          sub(/\n$/, "", out)
          printf "%s", out
        }
      }')
    SUMMARY=$(printf '==== 待确认：%s（提交 %s，共 %s 行）====\n%s\n批准后：脚本在同一次提交里把状态改为“已确认”。' \
      "$TARGET" "$SHORT" "$(printf '%s\n' "$CONTENT" | grep -c .)" "$BODY")
    finish docs/approvals/docs.md doc "$TARGET" "$HASH" "批准 $TARGET 这一版" "确认 $TARGET" "approve: 确认 $TARGET"
    ;;
  F*)
    FID=$TARGET
    F=$(git -c core.quotepath=false ls-files "docs/features/$FID-*.md" | head -n 1)
    [ -n "$F" ] || die "当前分支上没有已提交的 docs/features/$FID-*.md"
    clean_or_die "$F"
    CONTENT=$(git show "HEAD:$F" | LC_ALL=C tr -d '\r')
    TITLE=$(printf '%s\n' "$CONTENT" | sed -n 's/^# //p' | head -n 1)
    AF="docs/approvals/$FID.md"
    case "$MODE" in
      "")
        # ---- 确认功能文件：AC 全文，方案与任务只列要点（完整内容在功能文件里，需要开发者判断的点由 AI 在同一条回复中单独列出）----
        [ "$BRANCH" = "main" ] || die "功能文件在 main 上确认（P6 之前），当前分支：${BRANCH:-分离的 HEAD}；功能分支上确认变更用 $CMD_TEXT --change"
        BST=$(backlog_state "$FID")
        [ "$BST" = "待确认" ] || die "docs/backlog.md 中 $FID 的状态是“${BST:-（没有这个功能）}”，不是“待确认”：先按 P5 写完功能文件、把 backlog 改为“待确认”并提交，再请开发者确认"
        clean_or_die docs/backlog.md
        ! git rev-parse -q --verify "refs/heads/feat/$FID" >/dev/null || die "分支 feat/$FID 已经存在：批准后要从 main 拉出新的功能分支，先请开发者确认这个旧分支怎么处理（删除或改名）"
        STATE_FILE=docs/backlog.md; APPLY="set_backlog_state $FID 待确认 开发中"; AFTER=after_feature
        NEXT_AFTER="backlog 中 $FID 已改为“开发中”（与批准记录同一次提交），已在 feat/$FID 上：按 P7 连续执行任务"
        HASH=$(printf '%s\n' "$CONTENT" | sh swf/bin/approval-hash.sh feature)
        # 摘要用一个 awk 读一遍功能文件生成（少起进程）：第一行是 AC 条数，其余是摘要；没有 AC 时只输出 0。
        #   要做什么：非空行的前 3 行；验收标准：全部 AC 原文；方案要点：以“- ”“1. ”“### ”开头的前 12 行（截到第一个“：（；。”之前）；
        #   任务：全部任务标题（同样截断）
        FSUM=$(printf '%s\n' "$CONTENT" | awk -v fid="$FID" -v f="$F" -v short="$SHORT" '
          function cut(s,   p, i, j, n, d) {
            p = length(s) + 1; n = split("：|（|；|。", d, "|")
            for (i = 1; i <= n; i++) { j = index(s, d[i]); if (j > 1 && j < p) p = j }
            return substr(s, 1, p - 1)
          }
          { sub(/[ \t]+$/, "") }
          !fc && !title && /^# / { title = substr($0, 3) }
          /^```/ { fc = !fc }
          !fc && /^## / { sec = $0; next }
          sec == "## 要做什么" && $0 !~ /^[[:space:]]*$/ && nw < 3 { what = what "\n  " $0; nw++ }
          !fc && sec == "## 验收标准" && /^- \[[ xX]\] AC[0-9]+/ { l = $0; sub(/^- \[[ xX]\] /, "", l); acs = acs "\n  " l; na++ }
          sec == "## 方案" {
            if ($0 != "") npl++
            if (!fc && /^(- |[0-9]+\. |### )/ && np < 12) { plan = plan "\n  " cut($0); np++ }
          }
          !fc && sec == "## 任务" && /^- \[[ xX]\] T[0-9]+/ {
            l = $0; sub(/^- \[[ xX]\] /, "", l)
            # 编号后带冒号（如 T1：搭建骨架）时保留前缀，只截断后面的说明，避免整行被截成孤零零的 “T1”
            if (match(l, /^T[0-9]+(：|:)[ \t]*/)) l = substr(l, 1, RLENGTH) cut(substr(l, RLENGTH + 1))
            else l = cut(l)
            tasks = tasks "\n  " l; nt++
          }
          END {
            print na + 0
            if (!na) exit
            printf "==== 待确认：%s（%s，提交 %s）====\n【要做什么】%s\n【验收标准】共 %d 条%s\n【方案要点】（共 %d 行，完整内容见 %s）%s\n【任务】共 %d 个%s\n批准后：脚本在同一次提交里把 backlog 中 %s 改为“开发中”，再从 main 拉出 feat/%s",
              (title != "" ? title : fid), f, short, (what != "" ? what : "\n  （空）"), na, acs,
              npl, f, (plan != "" ? plan : "\n  （方案没有分条，见文件）"), nt, (tasks != "" ? tasks : "\n  "), fid, fid
          }')
        N=${FSUM%%"$NL"*}
        [ "$N" -gt 0 ] || die "功能文件里没有 “- [ ] AC1 …” 格式的验收标准"
        SUMMARY=${FSUM#*"$NL"}
        finish "$AF" feature "$FID" "$HASH" "批准 $N 条 AC 与方案、任务" "批准 AC（共 $N 条）与方案、任务" "approve: $FID 批准功能文件（$N 条 AC）"
        ;;
      --change)
        # ---- 确认变更记录中待确认的项 ----
        [ "$BRANCH" = "feat/$FID" ] || die "变更在功能分支 feat/$FID 上确认，当前分支：${BRANCH:-分离的 HEAD}"
        PEND=$(printf '%s\n' "$CONTENT" | sec 变更记录 | grep '（待确认）' || true)
        [ -n "$PEND" ] || die "$F 的变更记录中没有“（待确认）”的项"
        N=$(printf '%s\n' "$PEND" | grep -c .)
        STATE_FILE=$F; APPLY="mark_changes_confirmed $F"
        NEXT_AFTER="$F 变更记录中这 $N 条已改为“（已确认）”（与批准记录同一次提交），按 sh swf/bin/status.sh 继续开发"
        HASH=$(printf '%s\n' "$CONTENT" | sh swf/bin/approval-hash.sh feature)
        DIFF=""
        LAST_APPROVE=$(git log -1 --format=%H -- "$AF" 2>/dev/null || true)
        if [ -n "$LAST_APPROVE" ]; then
          DL=$(git --no-pager diff --no-color --no-ext-diff "$LAST_APPROVE" HEAD -- "$F" | grep -E '^[+-]' | grep -vE '^(\+\+\+|---)' || true)
          DN=$(printf '%s\n' "$DL" | grep -c . || true)
          DIFF=$(printf '\n上次批准（%s）以来功能文件的改动（共 %s 行，最多显示 20 行）：\n%s' \
            "$(git rev-parse --short "$LAST_APPROVE")" "$DN" "$(printf '%s\n' "$DL" | head -n 20 | indent)")
        fi
        SUMMARY=$(printf '==== 待确认：%s 的 %s 条变更（提交 %s）====\n%s%s\n批准后：脚本在同一次提交里把这 %s 条的“（待确认）”改为“（已确认）”' "${TITLE:-$FID}" "$N" "$SHORT" "$(printf '%s\n' "$PEND" | indent)" "$DIFF" "$N")
        finish "$AF" change "$FID" "$HASH" "批准以上 $N 条变更" "批准 $N 条待确认的变更" "approve: $FID 批准 $N 条变更"
        ;;
      --merge)
        # ---- 试用通过，批准合并 ----
        [ "$BRANCH" = "feat/$FID" ] || die "请在功能分支 feat/$FID 上运行（当前：${BRANCH:-分离的 HEAD}）"
        LAST=$(printf '%s\n' "$CONTENT" | sec 进度 | grep '^- ' | tail -n 1)
        case "$LAST" in
          "- 验收报告："*) ;;
          *) die "进度的最后一行不是“验收报告：”（现在是：${LAST:-无}），还不能批准合并" ;;
        esac
        [ -z "$(git status --porcelain)" ] || die "工作区有未提交的改动，先让 AI 提交后再批准合并"
        # 批准合并前核对：开发者看到的验收报告确实对应现在要合并的代码
        UNDONE=$(printf '%s\n' "$CONTENT" | sec 任务 | grep -oE '^- \[ \] T[0-9]+' | sed 's/^- \[ \] //' | tr '\n' ' ' || true)
        [ -z "$UNDONE" ] || die "还有未勾选的任务：${UNDONE% }，不能批准合并（先按 P7 完成，再审查、验证）"
        ! printf '%s\n' "$CONTENT" | sec 变更记录 | grep -q '（待确认）' || die "变更记录里还有“（待确认）”的项，先运行 sh swf/bin/approve.sh $FID --change 请开发者确认"
        APPR_F=$(git show "HEAD:$AF" 2>/dev/null | LC_ALL=C tr -d '\r' | awk -F' [|] ' '/^- / && $2 ~ /^(feature|change)$/ { h = $4 } END { print h }')
        [ -z "$APPR_F" ] || [ "$(printf '%s\n' "$CONTENT" | sh swf/bin/approval-hash.sh feature)" = "$APPR_F" ] \
          || die "$F 的“要做什么 / 验收标准 / 方案”和开发者最后批准的版本不一致，不能批准合并：先在变更记录中登记并标“（待确认）”，经 $FID --change 批准后重新审查、验证"
        # 最后一次代码审查（或登记免复审）之后，功能分支自己又改了 docs/ 以外的内容：这些改动没审查过，验收报告也不覆盖它们
        REV_A=$(git log -1 --format=%H -G'^- 代码审查：' HEAD -- "$F" 2>/dev/null || true)
        [ -n "$REV_A" ] || die "$F 里没有代码审查的记录，不能批准合并（初审不能免复审，先按 P10 做初审）"
        REV_B=$(git log -1 --format=%H -G'^- 已处理审查：.*免复审' HEAD -- "$F" 2>/dev/null || true)
        REV=$REV_A
        if [ -n "$REV_B" ] && git merge-base --is-ancestor "$REV" "$REV_B" 2>/dev/null; then REV=$REV_B; fi
        # 返工要整份复审、不能登记免复审（swf/prompts/P17.md，与 status.sh 的路由一致）：最近一次“返工：”之后必须有“代码审查：”
        REWORK_UNREVIEWED=$(printf '%s\n' "$CONTENT" | sec 进度 | awk '/^- 返工：/ { rw = NR } /^- 代码审查：/ { rv = NR } END { print (rw > 0 && rv < rw) ? 1 : 0 }')
        [ "$REWORK_UNREVIEWED" = 0 ] || die "最近一次登记返工之后还没有做过代码审查（返工不能登记免复审），不能批准合并 → 按 P10 复审，重新核对整份方案，再验证、出验收报告"
        AFTER_REV=$(own_changes "$REV" HEAD | tr '\n' ' ')
        [ -z "$AFTER_REV" ] || die "最后一次代码审查之后，功能分支又改了 docs/ 与纯 SWF 升级以外的内容（提交 ${AFTER_REV% }），这些改动没有审查过、也不在验收报告里，不能批准合并 → 把它们补登记为任务，按 P10 复审、P12 重新验证后再出验收报告"
        C=$(git rev-parse HEAD)
        if [ -n "$RO" ]; then
          AFTER_TEXT="只记录批准（--record-only），不合并"
          NEXT_AFTER="批准已记录在 feat/$FID 上：按分支保护的要求提 PR / MR 合并 feat/$FID（合并方式选普通的合并提交，不要压缩合并或变基合并），合并进 main 后再把 docs/backlog.md 中 $FID 改为“已完成”并提交"
        else
          AFTER_TEXT="切回 main，git merge --no-ff feat/$FID，把 backlog 中 $FID 改为“已完成”并提交，删除 feat/$FID"
          AFTER=after_merge
          NEXT_AFTER="已合并到 main（merge --no-ff），$FID 已标为“已完成”，feat/$FID 已删除：按 sh swf/bin/status.sh 继续"
        fi
        REPORT_VALID=$(printf '%s\n' "$CONTENT" | sec 验收报告 1 | awk '
          { l = $0; sub(/^[ \t]+/, "", l); sub(/[ \t]+$/, "", l) }
          l == "" || l ~ /^（P13 时/ || l ~ /^（暂无）$/ { next }
          { print }')
        [ -n "$REPORT_VALID" ] || die "$F 的“## 验收报告”一节为空（或只有占位文字），不能批准合并 → 请把验收报告写进“## 验收报告”节下再运行 --merge"
        REPORT=$(printf '%s\n' "$CONTENT" | sec 验收报告 1 | awk '/^### /{ buf = "" } { buf = buf $0 "\n" } END { printf "%s", buf }' | grep -v '^[[:space:]]*$' | head -n 15 | indent)
        SUMMARY=$(printf '==== 待确认：试用通过，合并 %s 到 main（%s，提交 %s）====\n最近一次验收报告（最多显示 15 行）：\n%s\n批准后：脚本把批准记录提交在 feat/%s 上，然后%s' \
          "${TITLE:-$FID}" "feat/$FID" "$SHORT" "$REPORT" "$FID" "$AFTER_TEXT")
        finish "$AF" merge "$FID" "$C" "已试用通过，批准合并" "试用通过，批准合并" "approve: $FID 试用通过，批准合并"
        ;;
    esac
    ;;
esac
