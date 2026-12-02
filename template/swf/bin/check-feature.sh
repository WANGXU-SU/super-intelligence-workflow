#!/bin/sh
# 开发前文档检查（只读，swf/prompts/P5.md）：功能文件起草完成后、开发者确认（P6）前运行。
# 用法：sh swf/bin/check-feature.sh Fxxx
# 输出每行以 "check: " 开头：error（必须先修）/ warn（建议修）/ ok；存在 error 时退出码为 1。
# 只做能机械判断的部分；验收标准是否可验证、范围是否与需求一致等语义检查由 AI 按 swf/prompts/P5.md 完成。

set -eu
# 以项目根目录（swf/bin/ 的上两级）为准，在子目录中运行也能找到功能文件
cd "$(dirname "$0")/../.." || exit 1

FID=${1:-}
case "$FID" in
  F[0-9]*) ;;
  *) printf 'check: error 用法：sh swf/bin/check-feature.sh Fxxx\n'; exit 2 ;;
esac

ERR=0
err() { printf 'check: error %s\n' "$1"; ERR=1; }
warn() { printf 'check: warn %s\n' "$1"; }

FILES=$(ls docs/features/"$FID"-*.md 2>/dev/null || true)
COUNT=$(printf '%s' "$FILES" | grep -c . || true)
if [ "$COUNT" -eq 0 ]; then
  err "未找到 docs/features/$FID-*.md"
  exit 1
fi
if [ "$COUNT" -gt 1 ]; then
  err "存在多个 $FID 功能文件：$(printf '%s' "$FILES" | tr '\n' ' ')"
  exit 1
fi
F=$FILES
CONTENT=$(LC_ALL=C tr -d '\r' < "$F")

# 1–5 项在一个 awk 里读一遍功能文件完成（原来每一节、每条 AC 都要起几个进程）。输出“E<Tab>说明”“W<Tab>说明”，
# 最后一行“N<Tab>AC 条数”。按“## 标题”分节，代码块（```）里的 ## 不算标题
CHECKS=$(printf '%s\n' "$CONTENT" | LC_ALL=C awk '
  function ids(arr, n,   i, o) { o = ""; for (i = 1; i <= n; i++) o = o arr[i] " "; return o }
  { sub(/[ \t]+$/, "") }
  /^```/ { fc = !fc }
  # 1. 必备章节（整行等于“## 标题”即可；代码块里的不算）
  !fc && /^## / { have[$0] = 1; sec = $0; next }
  # 代码块里的内容是示例，不当作 AC、任务或占位
  fc { next }
  sec == "## 验收标准" && match($0, /^- \[[ xX]\] AC[0-9]+/) {
    id = substr($0, 7, RLENGTH - 6); acs[++na] = id; cnt[id]++
    if ($0 ~ /[0-9]+\.[0-9]+\.[0-9]+/) ver[++nv] = id
    if ($0 ~ /[A-Za-z0-9_-]+\.(java|kt|ts|tsx|js|vue|py|go|cs|xml|ya?ml|properties|sql)([^A-Za-z0-9]|$)/) pth[++np] = id
    if ($0 ~ /编写.*测试|测试(用例)?全部通过/) slf[++ns] = id
  }
  sec == "## 任务" {
    task_text = task_text $0 "\n"
    if (match($0, /^- \[[ xX]\] T[0-9]+/)) { nt++; if (index($0, "验证") == 0) nov[++nn] = substr($0, 7, RLENGTH - 6) }
  }
  # 5. 模板占位符
  /^- \[ \] (AC|T)[0-9]+ *(…|$)|^# Fxxx/ { placeholder = 1 }
  END {
    split("要做什么 验收标准 方案 任务 进度 变更记录", need, " ")
    for (i = 1; i <= 6; i++) if (!(("## " need[i]) in have)) print "E\t缺少章节「## " need[i] "」"
    if (!na) print "E\t「验收标准」中没有 “- [ ] AC1 …” 格式的条目"
    else {
      # 重复的编号按文字排序输出（与原来的 sort | uniq -d 一致）
      nd = 0
      for (id in cnt) if (cnt[id] > 1) dup[++nd] = id
      for (i = 2; i <= nd; i++) { t = dup[i]; for (j = i - 1; j >= 1 && dup[j] > t; j--) dup[j + 1] = dup[j]; dup[j + 1] = t }
      if (nd) print "E\t验收标准编号重复：" ids(dup, nd)
      if (nv) print "W\t以下验收标准写了版本号（版本写在“方案”里，AC 写可观察的行为）：" ids(ver, nv)
      if (np) print "W\t以下验收标准写了源码或配置文件名（实现细节写在“方案”里）：" ids(pth, np)
      if (ns) print "W\t以下验收标准以“编写测试 / 测试通过”为内容（测试是验证方式，不单独算一条 AC）：" ids(slf, ns)
    }
    if (!nt) print "E\t「任务」中没有 “- [ ] T1 …” 格式的条目"
    else if (nn) print "E\t以下任务没有写明验证方式：" ids(nov, nn)
    # 4. 每条 AC 至少被一个任务覆盖（任务一节里出现 ACx，前后不能紧跟字母或数字）
    for (i = 1; i <= na; i++)
      if (task_text !~ ("(^|[^A-Za-z0-9])" acs[i] "([^A-Za-z0-9]|$)"))
        print "E\t" acs[i] " 没有对应的任务（在任务中写明“覆盖 " acs[i] "”）"
    if (placeholder) print "W\t仍有模板占位内容（只写了编号或以 … 占位的条目）"
    print "N\t" na + 0
  }')
NAC=0
TAB=$(printf '\t')
while IFS=$TAB read -r kind msg; do
  case "$kind" in
    E) err "$msg" ;;
    W) warn "$msg" ;;
    N) NAC=$msg ;;
  esac
done <<EOF
$CHECKS
EOF

# 6. backlog 中的状态应为“设计中”或“待确认”
if [ -f docs/backlog.md ]; then
  # 按表头找到“编号”“状态”两列（与 status.sh 一致），只看状态列，不被备注里的字样误导
  ST=$(LC_ALL=C tr -d '\r' < docs/backlog.md | awk -F'|' -v t="$FID" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    {
      if (in_table) {
        if ($0 !~ /^\|/) exit
        if ($0 ~ /^\|[ \t:-]+\|/) next
        if (trim($idcol) == t) { v = trim($scol); print (v == "" ? "（空）" : v); exit }
        next
      }
      if ($0 ~ /^\|/) {
        idcol = 0; scol = 0
        for (i = 2; i < NF; i++) { h = trim($i); if (h == "编号") idcol = i; if (h == "状态") scol = i }
        if (idcol > 0 && scol > 0) in_table = 1
      }
    }')
  if [ -z "$ST" ]; then
    err "docs/backlog.md 中没有 $FID"
  else
    case "$ST" in
      设计中|待确认) ;;
      *) warn "docs/backlog.md 中 $FID 的状态不是“设计中”或“待确认”：$ST" ;;
    esac
  fi
fi

[ "$ERR" -eq 1 ] || printf 'check: ok %s 通过机械检查（共 %s 条验收标准）\n' "$FID" "$NAC"
exit "$ERR"
