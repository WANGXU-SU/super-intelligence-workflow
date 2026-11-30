#!/bin/sh
# 开发者批准：四类关键确认（AGENTS.md §1）在这里生成附内容指纹的批准记录，写入 docs/approvals/ 并单独提交；
# 提交钩子只认这些记录。
#
# 两种批准方式（.swf.local.md 中的 approval 项，默认 chat）：
#   chat（对话确认）：
#     1. AI 运行 sh swf/approve.sh <对象>：只做前置检查，输出“待确认内容”的摘要和版本码，不写记录；
#     2. AI 把摘要原样放进回复正文，请开发者确认；
#     3. 开发者在之后的回复里明确确认后，AI 运行 sh swf/approve.sh <对象> --chat <版本码> "<开发者的原话>"：
#        版本码与当前内容一致才写入记录（预览之后内容改过，要重新预览给开发者看）。
#   window（窗口批准，更严格）：AI 运行后弹出独立的终端窗口，开发者在窗口里看同样的摘要、按 y 批准；
#     AI 的命令行连不到这个窗口，无法代答。也可以加 --window 临时使用。
#
# 用法：
#   sh swf/approve.sh Fxxx                确认功能文件（P6 之前，在 main 上）
#   sh swf/approve.sh Fxxx --change       确认变更记录中“（待确认）”的项（功能分支上）
#   sh swf/approve.sh Fxxx --merge        试用通过，批准合并（功能分支上，验收报告之后）
#   sh swf/approve.sh docs/project.md     确认核心文档（open-questions / project / backlog，在 main 上）
#   加 --chat <版本码> "<原话>"：对话确认时记录批准
#   加 --window：用窗口批准；加 --here：窗口批准但不弹窗口，在当前终端作答（开发者自己运行时）
# Windows PowerShell：powershell -NoProfile -File swf/sh.ps1 swf/approve.sh F003
#
# 环境变量：SWF_APPROVAL_MODE=chat|window 覆盖 .swf.local.md；SWF_APPROVE_WINDOW=off 窗口批准时不弹窗口（同 --here）；
#   SWF_APPROVE_TERMINAL 自定义打开窗口的命令前缀（脚本执行 “$SWF_APPROVE_TERMINAL sh <窗口脚本>”）；
#   SWF_APPROVE_WAIT 最长等待秒数（默认 590）。

set -eu
cd "$(dirname "$0")/.." || exit 1

# 在批准窗口里运行时，把结论同时写给等待中的 AI 一侧
report() { [ -z "${SWF_APPROVE_RESULT:-}" ] || printf '%s\n' "$1" >> "$SWF_APPROVE_RESULT"; }
die() { printf 'approve: %s\n' "$1" >&2; report "$1"; exit "${2:-1}"; }

TARGET=${1:-}
MODE=""; HERE=0; FORCE_WIN=0; CHAT=0; CODE=""; QUOTE=""
[ "$#" -gt 0 ] && shift
while [ "$#" -gt 0 ]; do
  case "$1" in
    --change|--merge) [ -z "$MODE" ] || die "--change 与 --merge 只能选一个" 2; MODE=$1 ;;
    --here) HERE=1 ;;
    --window) FORCE_WIN=1 ;;
    --chat)
      [ "$#" -ge 3 ] || die "用法：… --chat <版本码> \"<开发者的原话>\"" 2
      CHAT=1; CODE=$2; QUOTE=$3; shift 2 ;;
    *) die "未知参数：$1（可用 --change、--merge、--chat、--window、--here）" 2 ;;
  esac
  shift
done
case "$TARGET" in
  docs/open-questions.md|docs/project.md|docs/backlog.md) [ -z "$MODE" ] || die "核心文档不需要 $MODE" 2 ;;
  F[0-9]*) case "$TARGET" in *[!A-Za-z0-9]*) die "功能编号不合法：$TARGET" 2 ;; esac ;;
  *) die "用法：sh swf/approve.sh Fxxx [--change|--merge] | docs/open-questions.md | docs/project.md | docs/backlog.md（可加 --chat <版本码> \"<原话>\"、--window、--here）" 2 ;;
esac

# 批准方式：chat（默认）或 window
APPROVAL=${SWF_APPROVAL_MODE:-}
if [ -z "$APPROVAL" ] && [ -f .swf.local.md ]; then
  APPROVAL=$(LC_ALL=C tr -d '\r' < .swf.local.md | sed -n 's/^approval:[[:space:]]*\([a-z]*\).*/\1/p' | head -n 1)
fi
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
CMD_TEXT="sh swf/approve.sh $TARGET${MODE:+ $MODE}"
SHORT=$(git rev-parse --short HEAD)

sec() { awk -v h="## $1" '$0 == h { f = 1; next } /^## / { f = 0 } f'; }
clean_or_die() {
  git diff --quiet HEAD -- "$1" 2>/dev/null || die "$1 有未提交的改动：批准的是已提交的版本，先让 AI 提交后再运行"
}
# 摘要用：只保留每行开头到第一个“：（；。”之前的部分（按完整字符切，不会切坏中文）
head_cut() {
  awk '{ p = length($0) + 1; n = split("：|（|；|。", s, "|")
         for (i = 1; i <= n; i++) { j = index($0, s[i]); if (j > 1 && j < p) p = j }
         print substr($0, 1, p - 1) }'
}
indent() { sed 's/^/  /'; }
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
    printf 'SWF_APPROVE_IN_WINDOW=1 SWF_APPROVE_RESULT=%s sh swf/approve.sh %s\n' "$(sq "$res")" "$TARGET${MODE:+ $MODE}"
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
          printf '\n开发者已在窗口中批准：%s\n下一步：%s\n' "$msg" "$NEXT_AFTER"
          exit 0
        fi
        printf '\n开发者没有批准（窗口中的结果）：\n%s\n' "${msg:-（没有说明）}" >&2
        exit 1
        ;;
      11) rm -f "$res" "$ws"; die "批准窗口被关闭了，没有完成批准。请问开发者要修改什么；需要时重新运行 $CMD_TEXT" ;;
      12) die "已等待 $((WAIT / 60)) 分钟，开发者还没在窗口中完成批准；窗口仍然有效。开发者完成后说一声，再用 sh swf/status.sh 核对 approval" 4 ;;
    esac
    rm -f "$res"   # 10：窗口没有打开（例如图形终端启动失败），按下面的方式处理
  fi
  rm -f "$ws"
  if has_tty; then
    printf '没能弹出批准窗口，改在当前终端作答。\n'
    INLINE=1
    return 0
  fi
  die "没能弹出批准窗口（例如在 SSH、无图形界面或 AI 工具的后台终端中）。可以改用对话确认（.swf.local.md 中 approval: chat），或请开发者在自己的终端运行：$CMD_TEXT --here（Windows PowerShell：powershell -NoProfile -File swf/sh.ps1 swf/approve.sh $TARGET${MODE:+ $MODE} --here）" 3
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

# 追加一行批准记录并只提交这个文件（不带上暂存区里的其他改动）；提交失败时撤回这次写入
record() {
  file=$1; line=$2; msg=$3
  mkdir -p docs/approvals
  existed=0
  if git cat-file -e "HEAD:$file" 2>/dev/null; then existed=1; clean_or_die "$file"; fi
  if [ ! -f "$file" ]; then
    printf '# 批准记录\n\n由 swf/approve.sh 根据开发者的确认生成，只追加，不手工修改（AGENTS.md §1）。\n格式：时间 | 类型 | 对象 | 内容指纹或提交 | 批准人 | 说明\n\n' > "$file"
  fi
  printf '%s\n' "$line" >> "$file"
  git add -- "$file"
  if git commit -q --only -m "$msg" -- "$file"; then
    printf '\n已批准并提交：%s\n' "$msg"
    report "已批准并提交：$msg"
    if [ -n "${SWF_APPROVE_IN_WINDOW:-}" ]; then
      printf 'AI 会接着做下一步。\n'
    elif [ "$CHAT" -eq 0 ]; then
      printf '回到 AI 会话说“继续”，由它接着做下一步。\n'
    fi
  else
    if [ "$existed" -eq 1 ]; then
      git checkout -q HEAD -- "$file"
    else
      git rm -q --cached -f -- "$file" >/dev/null 2>&1 || true
      rm -f "$file"
    fi
    die "批准记录提交失败（见上方钩子输出），已撤回这次写入，没有留下批准记录。请把情况告诉 AI 处理后重新运行"
  fi
}

# 前置检查都通过、摘要（SUMMARY）准备好之后调用：
#   finish <记录文件> <类型> <对象> <指纹或提交> <窗口里的提问> <窗口批准时的说明> <提交说明>
finish() {
  code_now=$(printf '%.8s' "$4")
  if [ "$WIN" -eq 0 ]; then
    if [ "$CHAT" -eq 0 ]; then
      printf '%s\n\n版本码：%s\n\n' "$SUMMARY" "$code_now"
      printf '（给 AI）把上面“待确认”的内容原样放进回复正文，请开发者确认。开发者在之后的回复中明确表示确认（如“确认”“批准”）后，运行：\n'
      printf '  %s --chat %s "<开发者的原话>"\n' "$CMD_TEXT" "$code_now"
      printf '开发者没有明确确认（包括只回复“继续”“好”）时不要运行；内容改过就重新运行本命令，给开发者看新的版本。\n'
      exit 0
    fi
    [ "$CODE" = "$code_now" ] || die "版本码不符（当前内容是 $code_now，传入的是 ${CODE:-空}）：内容在给开发者看过之后改过，重新运行 $CMD_TEXT 给开发者看最新的内容"
    q=$(printf '%s' "$QUOTE" | tr '\r\n' '  ' | sed 's/|/｜/g; s/^[[:space:]]*//; s/[[:space:]]*$//')
    [ -n "$q" ] || die "缺少开发者的原话：--chat 后面要带上开发者确认时说的话" 2
    record "$1" "- $NOW | $2 | $3 | $4 | $WHO | 对话确认：$q" "$7"
    printf '下一步：%s\n' "$NEXT_AFTER"
    exit 0
  fi
  need_terminal
  printf '%s\n\n' "$SUMMARY"
  yes_no "$5" || die "未批准：把意见告诉 AI，修改并提交后重新运行本命令"
  record "$1" "- $NOW | $2 | $3 | $4 | $WHO | $6" "$7"
}

case "$TARGET" in
  docs/*)
    # ---- 核心文档 ----
    [ "$BRANCH" = "main" ] || die "核心文档在 main 上确认，当前分支：${BRANCH:-分离的 HEAD}"
    git cat-file -e "HEAD:$TARGET" 2>/dev/null || die "$TARGET 还没有提交"
    clean_or_die "$TARGET"
    CONTENT=$(git show "HEAD:$TARGET" | LC_ALL=C tr -d '\r')
    printf '%s\n' "$CONTENT" | head -n 10 | grep -qx '状态：草稿' || die "$TARGET 不是草稿状态，不需要确认"
    NEXT_AFTER="把 $TARGET 的状态改为“已确认”并单独提交，然后按 sh swf/status.sh 继续"
    HASH=$(printf '%s\n' "$CONTENT" | sh swf/approval-hash.sh doc)
    OUTLINE=$(printf '%s\n' "$CONTENT" | grep -E '^##+ ' | head -n 20 | indent)
    SUMMARY=$(printf '==== 待确认：%s（提交 %s，共 %s 行）====\n批准后状态改为“已确认”。各节：\n%s' \
      "$TARGET" "$SHORT" "$(printf '%s\n' "$CONTENT" | grep -c .)" "${OUTLINE:-  （没有分节）}")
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
        ACS=$(printf '%s\n' "$CONTENT" | sec 验收标准 | grep -E '^- \[[ xX]\] AC[0-9]+' || true)
        [ -n "$ACS" ] || die "功能文件里没有 “- [ ] AC1 …” 格式的验收标准"
        N=$(printf '%s\n' "$ACS" | grep -c .)
        TASKS=$(printf '%s\n' "$CONTENT" | sec 任务 | grep -E '^- \[[ xX]\] T[0-9]+' || true)
        NT=$(printf '%s\n' "$TASKS" | grep -c . || true)
        PLAN=$(printf '%s\n' "$CONTENT" | sec 方案)
        PLAN_TOP=$(printf '%s\n' "$PLAN" | grep -E '^(- |[0-9]+\. |### )' | head -n 12 | head_cut | indent)
        WHAT=$(printf '%s\n' "$CONTENT" | sec 要做什么 | grep -v '^[[:space:]]*$' | head -n 3 | indent)
        NEXT_AFTER="在 main 上把 docs/backlog.md 中 $FID 的状态改为“开发中”并提交，拉出 feat/$FID（P6），然后按 P7 连续执行任务"
        HASH=$(printf '%s\n' "$CONTENT" | sh swf/approval-hash.sh feature)
        SUMMARY=$(printf '==== 待确认：%s（%s，提交 %s）====\n【要做什么】\n%s\n【验收标准】共 %s 条\n%s\n【方案要点】（共 %s 行，完整内容见 %s）\n%s\n【任务】共 %s 个\n%s' \
          "${TITLE:-$FID}" "$F" "$SHORT" "${WHAT:-  （空）}" "$N" "$(printf '%s\n' "$ACS" | sed 's/^- \[[ xX]\] //' | indent)" \
          "$(printf '%s\n' "$PLAN" | grep -c .)" "$F" "${PLAN_TOP:-  （方案没有分条，见文件）}" \
          "$NT" "$(printf '%s\n' "$TASKS" | sed 's/^- \[[ xX]\] //' | head_cut | indent)")
        finish "$AF" feature "$FID" "$HASH" "批准 $N 条 AC 与方案、任务" "批准 AC（共 $N 条）与方案、任务" "approve: $FID 批准功能文件（$N 条 AC）"
        ;;
      --change)
        # ---- 确认变更记录中待确认的项 ----
        [ "$BRANCH" = "feat/$FID" ] || die "变更在功能分支 feat/$FID 上确认，当前分支：${BRANCH:-分离的 HEAD}"
        PEND=$(printf '%s\n' "$CONTENT" | sec 变更记录 | grep '（待确认）' || true)
        [ -n "$PEND" ] || die "$F 的变更记录中没有“（待确认）”的项"
        N=$(printf '%s\n' "$PEND" | grep -c .)
        NEXT_AFTER="把 $F 变更记录中这 $N 条的“（待确认）”改为“（已确认）”并提交，再按 sh swf/status.sh 继续"
        HASH=$(printf '%s\n' "$CONTENT" | sh swf/approval-hash.sh feature)
        DIFF=""
        LAST_APPROVE=$(git log -1 --format=%H -- "$AF" 2>/dev/null || true)
        if [ -n "$LAST_APPROVE" ]; then
          DL=$(git --no-pager diff --no-color "$LAST_APPROVE" HEAD -- "$F" | grep -E '^[+-]' | grep -vE '^(\+\+\+|---)' || true)
          DN=$(printf '%s\n' "$DL" | grep -c . || true)
          DIFF=$(printf '\n上次批准（%s）以来功能文件的改动（共 %s 行，最多显示 20 行）：\n%s' \
            "$(git rev-parse --short "$LAST_APPROVE")" "$DN" "$(printf '%s\n' "$DL" | head -n 20 | indent)")
        fi
        SUMMARY=$(printf '==== 待确认：%s 的 %s 条变更（提交 %s）====\n%s%s' "${TITLE:-$FID}" "$N" "$SHORT" "$(printf '%s\n' "$PEND" | indent)" "$DIFF")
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
        C=$(git rev-parse HEAD)
        NEXT_AFTER="切回 main，git merge --no-ff feat/$FID，把 docs/backlog.md 中 $FID 改为“已完成”并提交，删除 feat/$FID（P13）"
        REPORT=$(printf '%s\n' "$CONTENT" | sec 验收报告 | awk '/^### /{ buf = "" } { buf = buf $0 "\n" } END { printf "%s", buf }' | grep -v '^[[:space:]]*$' | head -n 15 | indent)
        SUMMARY=$(printf '==== 待确认：试用通过，合并 %s 到 main（%s，提交 %s）====\n最近一次验收报告（最多显示 15 行）：\n%s' \
          "${TITLE:-$FID}" "feat/$FID" "$SHORT" "${REPORT:-  （没有验收报告）}")
        finish "$AF" merge "$FID" "$C" "已试用通过，批准合并" "试用通过，批准合并" "approve: $FID 试用通过，批准合并"
        ;;
    esac
    ;;
esac
