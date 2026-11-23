#!/bin/sh
# 开发者批准：确认权落在这里，而不是对话里的“已确认”（AGENTS.md §1）。
# AI 直接运行本命令：脚本先做前置检查，再弹出一个独立的终端窗口，由开发者在窗口里逐条作答；
# AI 的命令行连不到这个窗口，无法代答。窗口关闭后，脚本把结果（批准了没有、下一步做什么）输出给 AI。
# 批准记录（附内容指纹）写入 docs/approvals/ 并单独提交；提交钩子只认这些记录。
#
# 用法：
#   sh swf/approve.sh Fxxx                确认功能文件：逐条批准 AC，再批准方案与任务（P6 之前，在 main 上）
#   sh swf/approve.sh Fxxx --change       确认变更记录中“（待人确认）”的项（功能分支上）
#   sh swf/approve.sh Fxxx --merge        试用通过，批准合并（功能分支上，验收报告之后）
#   sh swf/approve.sh docs/project.md     确认核心文档（open-questions / project / backlog，在 main 上）
#   加 --here：不弹窗口，直接在当前终端作答（开发者在自己的终端里运行时可用）
# Windows PowerShell：powershell -NoProfile -File swf/sh.ps1 swf/approve.sh F003
#
# 环境变量：SWF_APPROVE_WINDOW=off 不弹窗口（同 --here）；SWF_APPROVE_TERMINAL 自定义打开窗口的命令前缀
#   （脚本执行 “$SWF_APPROVE_TERMINAL sh <窗口脚本>”）；SWF_APPROVE_WAIT 最长等待秒数（默认 590）。

set -eu
cd "$(dirname "$0")/.." || exit 1

# 在批准窗口里运行时，把结论同时写给等待中的 AI 一侧
report() { [ -z "${SWF_APPROVE_RESULT:-}" ] || printf '%s\n' "$1" >> "$SWF_APPROVE_RESULT"; }
die() { printf 'approve: %s\n' "$1" >&2; report "$1"; exit "${2:-1}"; }

TARGET=${1:-}
MODE=""; HERE=0
[ "$#" -gt 0 ] && shift
for a in "$@"; do
  case "$a" in
    --change|--merge) [ -z "$MODE" ] || die "--change 与 --merge 只能选一个" 2; MODE=$a ;;
    --here) HERE=1 ;;
    *) die "未知参数：$a（可用 --change、--merge、--here）" 2 ;;
  esac
done
case "$TARGET" in
  docs/open-questions.md|docs/project.md|docs/backlog.md) [ -z "$MODE" ] || die "核心文档不需要 $MODE" 2 ;;
  F[0-9]*) case "$TARGET" in *[!A-Za-z0-9]*) die "功能编号不合法：$TARGET" 2 ;; esac ;;
  *) die "用法：sh swf/approve.sh Fxxx [--change|--merge] | docs/open-questions.md | docs/project.md | docs/backlog.md（可加 --here）" 2 ;;
esac

TTY=/dev/tty
has_tty() { (: < "$TTY") 2>/dev/null; }
# 不弹窗口、直接在当前终端作答的情形：--here、SWF_APPROVE_WINDOW=off，或已经在批准窗口里
INLINE=0
if [ "$HERE" -eq 1 ] || [ "${SWF_APPROVE_WINDOW:-}" = "off" ] || [ -n "${SWF_APPROVE_IN_WINDOW:-}" ]; then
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

sec() { awk -v h="## $1" '$0 == h { f = 1; next } /^## / { f = 0 } f'; }
clean_or_die() {
  git diff --quiet HEAD -- "$1" 2>/dev/null || die "$1 有未提交的改动：批准的是已提交的版本，先让 AI 提交后再运行"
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

# 需要开发者作答时调用：在当前终端作答（INLINE），或弹出批准窗口、等它结束后把结果交给 AI 并退出
need_terminal() {
  [ "$INLINE" -eq 0 ] || return 0
  gd=$(git rev-parse --absolute-git-dir)
  res="$gd/swf-approve-$$.res"; ws="$gd/swf-approve-$$.sh"
  rm -f "$res"
  {
    printf '#!/bin/sh\n'
    printf 'printf "pid=%%s\\n" "$$" >> %s\n' "$(sq "$res")"
    printf 'cd %s || exit 1\n' "$(sq "$(pwd)")"
    printf 'printf "==== SWF 批准窗口：%%s ====\\n这是 AI 为你打开的批准窗口。请逐条阅读并作答，AI 无法在这里替你回答。\\n\\n" %s\n' "$(sq "$CMD_TEXT")"
    printf 'SWF_APPROVE_IN_WINDOW=1 SWF_APPROVE_RESULT=%s sh swf/approve.sh %s\n' "$(sq "$res")" "$TARGET${MODE:+ $MODE}"
    printf 'rc=$?\nprintf "rc=%%s\\n" "$rc" >> %s\n' "$(sq "$res")"
    printf 'if [ "$rc" -eq 0 ]; then printf "\\n窗口 3 秒后自动关闭。\\n"; sleep 3; else printf "\\n按回车关闭窗口。"; read _ < /dev/tty || true; fi\n'
    printf 'rm -f "$0"\n'
  } > "$ws"
  if launch_window "$ws" "SWF 批准 $TARGET"; then
    printf '已弹出批准窗口（%s），等待开发者在窗口中逐条作答……\n' "$CMD_TEXT"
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
  die "没能弹出批准窗口（例如在 SSH 或无图形界面的环境中）。请开发者在自己的终端运行：$CMD_TEXT --here（Windows PowerShell：powershell -NoProfile -File swf/sh.ps1 swf/approve.sh $TARGET${MODE:+ $MODE} --here）" 3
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
    printf '# 批准记录\n\n由 swf/approve.sh 根据开发者的作答生成，只追加，不手工修改（AGENTS.md §1）。\n格式：时间 | 类型 | 对象 | 内容指纹或提交 | 批准人 | 说明\n\n' > "$file"
  fi
  printf '%s\n' "$line" >> "$file"
  git add -- "$file"
  if git commit -q --only -m "$msg" -- "$file"; then
    printf '\n已批准并提交：%s\n' "$msg"
    report "已批准并提交：$msg"
    if [ -n "${SWF_APPROVE_IN_WINDOW:-}" ]; then
      printf 'AI 会接着做下一步。\n'
    else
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
confirm_id() {
  ask "最后输入 $1 确认批准（输入其他内容取消）："
  [ "$REPLY" = "$1" ] || die "已取消，没有写入批准记录"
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
    need_terminal
    printf '==== %s（提交 %s）====\n\n%s\n\n' "$TARGET" "$(git rev-parse --short HEAD)" "$CONTENT"
    printf '以上是 %s 的完整内容。批准后，AI 会把状态改为“已确认”并单独提交。\n' "$TARGET"
    yes_no "批准这一版" || die "未批准：把意见告诉 AI 修改，提交后重新运行本命令"
    NAME=$(basename "$TARGET" .md)
    confirm_id "$NAME"
    HASH=$(printf '%s\n' "$CONTENT" | sh swf/approval-hash.sh doc)
    record docs/approvals/docs.md "- $NOW | doc | $TARGET | $HASH | $WHO | 确认 $TARGET" "approve: 确认 $TARGET"
    ;;
  F*)
    FID=$TARGET
    F=$(git -c core.quotepath=false ls-files "docs/features/$FID-*.md" | head -n 1)
    [ -n "$F" ] || die "当前分支上没有已提交的 docs/features/$FID-*.md"
    clean_or_die "$F"
    CONTENT=$(git show "HEAD:$F" | LC_ALL=C tr -d '\r')
    AF="docs/approvals/$FID.md"
    case "$MODE" in
      "")
        # ---- 确认功能文件：逐条批准 AC ----
        ACS=$(printf '%s\n' "$CONTENT" | sec 验收标准 | grep -E '^- \[[ xX]\] AC[0-9]+' || true)
        [ -n "$ACS" ] || die "功能文件里没有 “- [ ] AC1 …” 格式的验收标准"
        N=$(printf '%s\n' "$ACS" | grep -c .)
        NEXT_AFTER="在 main 上把 docs/backlog.md 中 $FID 的状态改为“开发中”并提交，再拉出 feat/$FID（P6），先不写代码"
        need_terminal
        printf '==== %s 功能文件：%s（提交 %s）====\n\n' "$FID" "$F" "$(git rev-parse --short HEAD)"
        printf '【要做什么】\n%s\n\n' "$(printf '%s\n' "$CONTENT" | sec 要做什么)"
        printf '【验收标准】共 %s 条，逐条批准：\n' "$N"
        I=0; REJECT=""
        OLDIFS=$IFS; IFS='
'
        for ac in $ACS; do
          IFS=$OLDIFS
          I=$((I + 1))
          text=$(printf '%s' "$ac" | sed 's/^- \[[ xX]\] //')
          id=$(printf '%s' "$text" | sed 's/^\(AC[0-9]*\).*/\1/')
          printf '\n[%s/%s] %s\n' "$I" "$N" "$text"
          yes_no "批准 $id" || REJECT="$REJECT $id"
          IFS='
'
        done
        IFS=$OLDIFS
        printf '\n【方案】\n%s\n\n【任务】\n%s\n\n' "$(printf '%s\n' "$CONTENT" | sec 方案)" "$(printf '%s\n' "$CONTENT" | sec 任务)"
        yes_no "批准方案与任务（含其中的新增依赖与任务顺序）" || REJECT="$REJECT 方案与任务"
        if [ -n "$REJECT" ]; then
          die "未批准：$REJECT → 把意见告诉 AI 修改，提交后重新运行本命令"
        fi
        confirm_id "$FID"
        HASH=$(printf '%s\n' "$CONTENT" | sh swf/approval-hash.sh feature)
        record "$AF" "- $NOW | feature | $FID | $HASH | $WHO | 逐条批准 AC（共 $N 条）与方案、任务" "approve: $FID 批准功能文件（$N 条 AC）"
        ;;
      --change)
        # ---- 确认变更记录中待人确认的项 ----
        PEND=$(printf '%s\n' "$CONTENT" | sec 变更记录 | grep '（待人确认）' || true)
        [ -n "$PEND" ] || die "$F 的变更记录中没有“（待人确认）”的项"
        N=$(printf '%s\n' "$PEND" | grep -c .)
        NEXT_AFTER="把 $F 变更记录中这 $N 条的“（待人确认）”改为“（人确认）”并提交，再按 sh swf/status.sh 继续"
        need_terminal
        LAST_APPROVE=$(git log -1 --format=%H -- "$AF" 2>/dev/null || true)
        if [ -n "$LAST_APPROVE" ]; then
          printf '==== 上次批准（%s）以来，功能文件的改动 ====\n' "$(git rev-parse --short "$LAST_APPROVE")"
          git --no-pager diff --no-color "$LAST_APPROVE" HEAD -- "$F" | grep -E '^[+-]' | grep -vE '^(\+\+\+|---)' | head -n 120 || true
          printf '\n'
        fi
        printf '==== %s 待人确认的变更（共 %s 条）====\n' "$FID" "$N"
        REJECT=""; I=0
        OLDIFS=$IFS; IFS='
'
        for line in $PEND; do
          IFS=$OLDIFS
          I=$((I + 1))
          printf '\n[%s/%s] %s\n' "$I" "$N" "$line"
          yes_no "批准这一条变更" || REJECT="$REJECT 第$I条"
          IFS='
'
        done
        IFS=$OLDIFS
        [ -z "$REJECT" ] || die "未批准：$REJECT → 把意见告诉 AI，调整后重新运行本命令"
        confirm_id "$FID"
        HASH=$(printf '%s\n' "$CONTENT" | sh swf/approval-hash.sh feature)
        record "$AF" "- $NOW | change | $FID | $HASH | $WHO | 批准 $N 条待人确认的变更" "approve: $FID 批准 $N 条变更"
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
        need_terminal
        printf '==== %s 验收报告 ====\n%s\n\n' "$FID" "$(printf '%s\n' "$CONTENT" | sec 验收报告 | tail -n 40)"
        printf '将批准合并：%s 的 %s（%s）\n' "feat/$FID" "$(git rev-parse --short HEAD)" "$(git log -1 --format=%s)"
        yes_no "已试用通过，批准合并" || die "未批准：试用发现问题时，把问题告诉 AI 登记试用反馈"
        confirm_id "$FID"
        record "$AF" "- $NOW | merge | $FID | $C | $WHO | 试用通过，批准合并" "approve: $FID 试用通过，批准合并"
        ;;
    esac
    ;;
esac
