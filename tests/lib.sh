#!/bin/sh
# 测试公共函数：每个用例在独立临时仓库中运行（swf/guide/hooks.md §8）
# 安全约束：临时仓库建立失败时立即中止，绝不在发布仓库或当前目录执行用例。
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PASS=0
FAIL=0
R=""
# 测试里不弹批准窗口（approve.sh 的窗口用例会单独打开这个开关）
SWF_APPROVE_WINDOW=off; export SWF_APPROVE_WINDOW

abort() { printf '  中止：%s\n' "$1" >&2; exit 1; }

# 新建临时仓库、安装 SWF 并进入该目录（结果写入全局变量 R）
enter_new_repo() {
  R=$(mktemp -d) || abort "无法创建临时目录"
  case "$R" in
    ""|"$ROOT"|"$ROOT"/*) abort "临时目录位置异常：$R" ;;
  esac
  cd "$R" || abort "无法进入临时目录：$R"
  git init -q -b main || abort "git init 失败"
  git config user.name swf-test
  git config user.email swf-test@example.invalid
  sh "$ROOT/install/install.sh" "$R" >/dev/null 2>&1 || abort "安装脚本执行失败"
  [ -f swf/bin/status.sh ] && [ "$(git config core.hooksPath)" = "swf/hooks" ] || abort "安装结果不完整"
  git add -A && git commit -q -m "chore: init" >/dev/null 2>&1 || abort "初始提交失败"
}

ok() { PASS=$((PASS + 1)); printf '  通过：%s\n' "$1"; }
ng() { FAIL=$((FAIL + 1)); printf '  失败：%s\n' "$1"; }

# expect_ok <描述> <命令...> / expect_fail <描述> <命令...>
expect_ok() { desc=$1; shift; if "$@" >/dev/null 2>&1; then ok "$desc"; else ng "$desc"; fi; }
expect_fail() { desc=$1; shift; if "$@" >/dev/null 2>&1; then ng "$desc"; else ok "$desc"; fi; }

finish() {
  cd "$ROOT" || exit 1
  case "$R" in
    ""|"$ROOT"|"$ROOT"/*) ;;
    *) rm -rf "$R" ;;
  esac
  printf '  小计：通过 %s，失败 %s\n' "$PASS" "$FAIL"
  [ "$FAIL" -eq 0 ]
}
