#!/bin/sh
# 运行全部测试：sh tests/run.sh
# 只跑名字含某个关键字的测试文件：sh tests/run.sh approval status
# 各测试文件都在自己的临时仓库里运行、互不影响，所以并行执行，结束后按顺序输出各自的结果。
# 想逐个串行运行（排查问题时）：SWF_TEST_SERIAL=1 sh tests/run.sh
set -u
DIR=$(cd "$(dirname "$0")" && pwd)
RC=0
sh "$DIR/check-version.sh" || RC=1

LIST=""
for t in "$DIR"/hooks/*.test.sh "$DIR"/status/*.test.sh "$DIR"/onboard/*.test.sh "$DIR"/install/*.test.sh "$DIR"/feature/*.test.sh "$DIR"/doctor/*.test.sh; do
  if [ "$#" -gt 0 ]; then
    hit=0
    for k in "$@"; do case "$(basename "$t")" in *"$k"*) hit=1 ;; esac; done
    [ "$hit" -eq 1 ] || continue
  fi
  LIST="$LIST $t"
done
[ -n "$LIST" ] || { printf '没有匹配的测试文件：%s\n' "$*" >&2; exit 1; }

OUT=$(mktemp -d) || { printf '无法创建临时目录\n' >&2; exit 1; }
i=0
for t in $LIST; do
  i=$((i + 1))
  if [ "${SWF_TEST_SERIAL:-}" = 1 ]; then
    { sh "$t" > "$OUT/$i.log" 2>&1; echo $? > "$OUT/$i.rc"; }
  else
    { sh "$t" > "$OUT/$i.log" 2>&1; echo $? > "$OUT/$i.rc"; } &
  fi
done
wait

i=0
for t in $LIST; do
  i=$((i + 1))
  printf '%s\n' "$(basename "$t")"
  cat "$OUT/$i.log"
  [ "$(cat "$OUT/$i.rc" 2>/dev/null)" = 0 ] || RC=1
done
rm -rf "$OUT"

[ "$RC" -eq 0 ] && printf '全部通过\n' || printf '存在失败\n'
exit "$RC"
