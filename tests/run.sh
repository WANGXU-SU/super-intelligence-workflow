#!/bin/sh
# 运行全部测试：sh tests/run.sh
set -u
DIR=$(cd "$(dirname "$0")" && pwd)
RC=0
sh "$DIR/check-version.sh" || RC=1
for t in "$DIR"/hooks/*.test.sh "$DIR"/status/*.test.sh "$DIR"/bootstrap/*.test.sh "$DIR"/install/*.test.sh "$DIR"/feature/*.test.sh "$DIR"/doctor/*.test.sh; do
  printf '%s\n' "$(basename "$t")"
  sh "$t" || RC=1
done
[ "$RC" -eq 0 ] && printf '全部通过\n' || printf '存在失败\n'
exit "$RC"
