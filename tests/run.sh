#!/bin/sh
# 运行全部测试：sh tests/run.sh
# 只跑名字含某个关键字的测试文件：sh tests/run.sh approval status
# 只跑和改动有关的测试：sh tests/run.sh --changed（和 HEAD 比，含未提交、未跟踪的文件）
#   也可以指定比较的起点，如 sh tests/run.sh --changed main（功能分支上的全部改动）
#   哪类文件对应哪些测试见下面的 pick_tests；认不出的脚本一律跑全部，发版前仍要跑一次全部测试
# 各测试文件都在自己的临时仓库里运行、互不影响，所以并行执行，结束后按顺序输出各自的结果。
# 想逐个串行运行（排查问题时）：SWF_TEST_SERIAL=1 sh tests/run.sh
# 只列出会跑哪些测试、不运行：SWF_TEST_LIST_ONLY=1 sh tests/run.sh --changed
set -u
DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$DIR/.." && pwd)
RC=0
sh "$DIR/check-version.sh" || RC=1

ALL_TESTS="$DIR/hooks/*.test.sh $DIR/status/*.test.sh $DIR/onboard/*.test.sh $DIR/install/*.test.sh $DIR/feature/*.test.sh $DIR/doctor/*.test.sh"

# 改动的文件 → 要跑的测试文件名关键字；输出 ALL 表示跑全部
pick_tests() {
  while IFS= read -r f; do
    case "$f" in
      "") ;;
      # 每个测试都会用到：建临时仓库要运行安装脚本和 init.sh
      tests/lib.sh|tests/run.sh|install/*|template/swf/bin/init.sh) echo ALL ;;
      tests/check-version.sh) ;;
      tests/*.test.sh) basename "$f" .test.sh ;;
      # 提交钩子：凡是在临时仓库里提交的测试都会经过它
      template/swf/hooks/*) echo approval; echo pre-commit; echo commit-msg; echo status ;;
      template/swf/bin/approve.sh|template/swf/bin/approval-hash.sh) echo approval ;;
      template/swf/bin/status.sh) echo status; echo approval ;;
      template/swf/bin/sh.ps1) echo status ;;
      template/swf/bin/doctor.sh|template/swf/bin/version.sh|template/swf/bin/guide.sh) echo doctor ;;
      template/swf/bin/check-feature.sh|template/swf/bin/export-questions.sh) echo check-feature ;;
      skills/swf-1-session/scripts/session-start.sh) echo check-feature ;;
      skills/swf-1-session/scripts/*) echo onboard; echo install ;;
      # 各工具的入口文件：接入、安装与体检都会检查
      template/.claude/CLAUDE.md|template/.gemini/settings.json|template/AGENTS.md) echo onboard; echo install; echo doctor ;;
      # 测试里直接读取的文档
      template/swf/guide/feature.md) echo pre-commit; echo install; echo doctor ;;
      template/swf/prompts/P12.md) echo status; echo install; echo doctor ;;
      # 规则、提示词、Skill 说明：install 与 doctor 检查文件齐全和互相引用
      template/*.md|template/swf/*.md|template/swf/guide/*|template/swf/prompts/*|skills/*/SKILL.md|README.md|CHANGELOG.md) echo install; echo doctor ;;
      # 只给人看的页面、草稿、示例、版本号与插件清单（版本号已由 check-version.sh 检查）
      template/swf/flow.html|drafts/*|examples/*|VERSION|template/swf/VERSION|LICENSE|.gitignore|.gitattributes) ;;
      .*-plugin/*|.agents/*|gemini-extension.json|hooks/hooks.json|scripts/bump-version.sh) ;;
      # 认不出的文件：保险起见跑全部
      *) printf '认不出的改动，跑全部测试：%s\n' "$f" >&2; echo ALL ;;
    esac
  done
}

KEYS=""
if [ "${1:-}" = "--changed" ]; then
  BASE=${2:-HEAD}
  git -C "$ROOT" rev-parse --verify -q "$BASE" >/dev/null || { printf '找不到比较起点：%s\n' "$BASE" >&2; exit 1; }
  CHANGED=$( { git -C "$ROOT" diff --name-only "$BASE" 2>/dev/null; git -C "$ROOT" ls-files --others --exclude-standard; } | sort -u)
  if [ -z "$CHANGED" ]; then
    printf '和 %s 相比没有改动，只做了版本检查\n' "$BASE"
    exit "$RC"
  fi
  KEYS=$(printf '%s\n' "$CHANGED" | pick_tests | sort -u)
  if printf '%s\n' "$KEYS" | grep -qx ALL; then
    KEYS=""
    printf '按改动选择：跑全部测试\n'
  elif [ -z "$KEYS" ]; then
    printf '改动的 %s 个文件都不涉及脚本和测试读取的文档，只做了版本检查\n' "$(printf '%s\n' "$CHANGED" | wc -l | tr -d ' ')"
    exit "$RC"
  else
    printf '按改动选择：%s\n' "$(printf '%s\n' "$KEYS" | tr '\n' ' ')"
  fi
  set -- $KEYS
fi

LIST=""
for t in $ALL_TESTS; do
  if [ "$#" -gt 0 ]; then
    hit=0
    for k in "$@"; do case "$(basename "$t")" in *"$k"*) hit=1 ;; esac; done
    [ "$hit" -eq 1 ] || continue
  fi
  LIST="$LIST $t"
done
[ -n "$LIST" ] || { printf '没有匹配的测试文件：%s\n' "$*" >&2; exit 1; }
# 只列出会跑哪些测试、不运行：SWF_TEST_LIST_ONLY=1 sh tests/run.sh --changed
if [ "${SWF_TEST_LIST_ONLY:-}" = 1 ]; then
  for t in $LIST; do basename "$t"; done
  exit "$RC"
fi

OUT=$(mktemp -d) || { printf '无法创建临时目录\n' >&2; exit 1; }
# 运行一个测试文件，记下退出码和用时（秒）
run_one() {
  s0=$(date +%s)
  sh "$1" > "$OUT/$2.log" 2>&1
  echo $? > "$OUT/$2.rc"
  echo $(( $(date +%s) - s0 )) > "$OUT/$2.sec"
}
# 打印一个已跑完的测试文件的结果：文件名、用时、它的全部输出
show_one() {
  printf '%s（%s 秒）\n' "$(basename "$1")" "$(cat "$OUT/$2.sec" 2>/dev/null)"
  cat "$OUT/$2.log"
  [ "$(cat "$OUT/$2.rc" 2>/dev/null)" = 0 ] || RC=1
}
T0=$(date +%s)
N=0
for t in $LIST; do N=$((N + 1)); done
printf '开始运行 %s 个测试文件：%s\n' "$N" "$(for t in $LIST; do basename "$t" .test.sh; done | tr '\n' ' ')"

if [ "${SWF_TEST_SERIAL:-}" = 1 ]; then
  i=0
  for t in $LIST; do
    i=$((i + 1))
    run_one "$t" "$i"
    show_one "$t" "$i"
  done
else
  i=0
  for t in $LIST; do
    i=$((i + 1))
    run_one "$t" "$i" &
  done
  # 哪个文件先跑完就先打印哪个；还在跑的，每 20 秒报一次已通过的项数（.sec 文件最后写，出现了就说明跑完了）
  PRINTED=" "
  LAST=$T0
  while :; do
    left=0; busy=""
    i=0
    for t in $LIST; do
      i=$((i + 1))
      case "$PRINTED" in *" $i "*) continue ;; esac
      if [ -f "$OUT/$i.sec" ]; then
        show_one "$t" "$i"
        PRINTED="$PRINTED$i "
      else
        left=$((left + 1))
        busy="$busy${busy:+、}$(basename "$t" .test.sh) $(grep -c '通过：' "$OUT/$i.log" 2>/dev/null || true) 项"
      fi
    done
    [ "$left" -gt 0 ] || break
    NOW=$(date +%s)
    if [ $((NOW - LAST)) -ge 20 ]; then
      printf '……已运行 %s 秒，还有 %s 个在跑（已通过：%s）\n' $((NOW - T0)) "$left" "$busy"
      LAST=$NOW
    fi
    sleep 1
  done
  wait
fi
rm -rf "$OUT"

printf '共用时 %s 秒\n' $(( $(date +%s) - T0 ))
[ "$RC" -eq 0 ] && printf '全部通过\n' || printf '存在失败\n'
exit "$RC"
