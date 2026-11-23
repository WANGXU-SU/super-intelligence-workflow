#!/bin/sh
# 开发者批准：只能由开发者在自己的终端里运行，AI 不得代为运行（AGENTS.md §1）。
# 确认权落在这里，而不是对话里的“已确认”：本脚本逐条读取开发者在终端里的回答，
# 写入 docs/approvals/ 下的批准记录（附内容指纹）并单独提交；提交钩子只认这些记录。
#
# 用法：
#   sh swf/approve.sh Fxxx                确认功能文件：逐条批准 AC，再批准方案与任务（P6 之前，在 main 上）
#   sh swf/approve.sh Fxxx --change       确认变更记录中“（待人确认）”的项（功能分支上）
#   sh swf/approve.sh Fxxx --merge        试用通过，批准合并（功能分支上，验收报告之后）
#   sh swf/approve.sh docs/project.md     确认核心文档（open-questions / project / backlog，在 main 上）
# Windows PowerShell：powershell -NoProfile -File swf/sh.ps1 swf/approve.sh F003

set -eu
cd "$(dirname "$0")/.." || exit 1

die() { printf 'approve: %s\n' "$1" >&2; exit "${2:-1}"; }

# 1. 必须是交互式终端：AI 执行命令的环境通常没有终端，这一步拦住代为运行（不是绝对保证，见 AGENTS.md §1）
TTY=/dev/tty
if ! (: < "$TTY") 2>/dev/null; then
  die "检测不到交互式终端。本命令必须由开发者在自己的终端里运行，AI 不得代为运行——请把命令交给开发者。" 3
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
TARGET=${1:-}
MODE=${2:-}

sec() { awk -v h="## $1" '$0 == h { f = 1; next } /^## / { f = 0 } f'; }
clean_or_die() {
  git diff --quiet HEAD -- "$1" 2>/dev/null || die "$1 有未提交的改动：批准的是已提交的版本，先让 AI 提交后再运行"
}
# 追加一行批准记录并只提交这个文件（不带上暂存区里的其他改动）
record() {
  file=$1; line=$2; msg=$3
  mkdir -p docs/approvals
  if [ ! -f "$file" ]; then
    printf '# 批准记录\n\n由开发者在终端运行 swf/approve.sh 生成，只追加，不手工修改（AGENTS.md §1）。\n格式：时间 | 类型 | 对象 | 内容指纹或提交 | 批准人 | 说明\n\n' > "$file"
  fi
  printf '%s\n' "$line" >> "$file"
  git add -- "$file"
  if git commit -q --only -m "$msg" -- "$file"; then
    printf '\n已批准并提交：%s\n' "$msg"
    printf '回到 AI 会话告诉它“已批准”，由它继续下一步。\n'
  else
    printf '\n批准记录已写入 %s，但提交失败（见上方钩子输出）。请把情况告诉 AI 处理。\n' "$file"
    exit 1
  fi
}
confirm_id() {
  ask "最后输入 $1 确认批准（输入其他内容取消）："
  [ "$REPLY" = "$1" ] || die "已取消，没有写入批准记录"
}

case "$TARGET" in
  docs/open-questions.md|docs/project.md|docs/backlog.md)
    # ---- 核心文档 ----
    [ "$BRANCH" = "main" ] || die "核心文档在 main 上确认，当前分支：${BRANCH:-分离的 HEAD}"
    git cat-file -e "HEAD:$TARGET" 2>/dev/null || die "$TARGET 还没有提交"
    clean_or_die "$TARGET"
    CONTENT=$(git show "HEAD:$TARGET" | LC_ALL=C tr -d '\r')
    printf '%s\n' "$CONTENT" | head -n 10 | grep -qx '状态：草稿' || die "$TARGET 不是草稿状态，不需要确认"
    printf '==== %s（提交 %s）====\n\n%s\n\n' "$TARGET" "$(git rev-parse --short HEAD)" "$CONTENT"
    printf '以上是 %s 的完整内容。批准后，AI 会把状态改为“已确认”并单独提交。\n' "$TARGET"
    yes_no "批准这一版" || die "未批准：把意见告诉 AI 修改，提交后重新运行本命令"
    NAME=$(basename "$TARGET" .md)
    confirm_id "$NAME"
    HASH=$(printf '%s\n' "$CONTENT" | sh swf/approval-hash.sh doc)
    record docs/approvals/docs.md "- $NOW | doc | $TARGET | $HASH | $WHO | 确认 $TARGET" "approve: 确认 $TARGET"
    ;;
  F[0-9]*)
    FID=$TARGET
    case "$FID" in *[!A-Za-z0-9]*) die "功能编号不合法：$FID" ;; esac
    F=$(git -c core.quotepath=false ls-files "docs/features/$FID-*.md" | head -n 1)
    [ -n "$F" ] || die "当前分支上没有已提交的 docs/features/$FID-*.md"
    clean_or_die "$F"
    CONTENT=$(git show "HEAD:$F" | LC_ALL=C tr -d '\r')
    AF="docs/approvals/$FID.md"
    case "$MODE" in
      "")
        # ---- 确认功能文件：逐条批准 AC ----
        printf '==== %s 功能文件：%s（提交 %s）====\n\n' "$FID" "$F" "$(git rev-parse --short HEAD)"
        printf '【要做什么】\n%s\n\n' "$(printf '%s\n' "$CONTENT" | sec 要做什么)"
        ACS=$(printf '%s\n' "$CONTENT" | sec 验收标准 | grep -E '^- \[[ xX]\] AC[0-9]+' || true)
        [ -n "$ACS" ] || die "功能文件里没有 “- [ ] AC1 …” 格式的验收标准"
        N=$(printf '%s\n' "$ACS" | grep -c .)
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
        LAST_APPROVE=$(git log -1 --format=%H -- "$AF" 2>/dev/null || true)
        if [ -n "$LAST_APPROVE" ]; then
          printf '==== 上次批准（%s）以来，功能文件的改动 ====\n' "$(git rev-parse --short "$LAST_APPROVE")"
          git --no-pager diff --no-color "$LAST_APPROVE" HEAD -- "$F" | grep -E '^[+-]' | grep -vE '^(\+\+\+|---)' | head -n 120 || true
          printf '\n'
        fi
        N=$(printf '%s\n' "$PEND" | grep -c .)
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
        printf '==== %s 验收报告 ====\n%s\n\n' "$FID" "$(printf '%s\n' "$CONTENT" | sec 验收报告 | tail -n 40)"
        printf '将批准合并：%s 的 %s（%s）\n' "feat/$FID" "$(git rev-parse --short HEAD)" "$(git log -1 --format=%s)"
        yes_no "已试用通过，批准合并" || die "未批准：试用发现问题时，把问题告诉 AI 登记试用反馈"
        confirm_id "$FID"
        record "$AF" "- $NOW | merge | $FID | $C | $WHO | 试用通过，批准合并" "approve: $FID 试用通过，批准合并"
        ;;
      *) die "未知参数：$MODE（可用 --change、--merge）" 2 ;;
    esac
    ;;
  *)
    die "用法：sh swf/approve.sh Fxxx [--change|--merge] | docs/open-questions.md | docs/project.md | docs/backlog.md" 2 ;;
esac
