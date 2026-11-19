#!/bin/sh
# 自动判断当前项目所处的工作流阶段（对应 AGENTS.md §0，只读，不切换分支）
# 用法：sh swf/status.sh

set -eu

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  printf 'git_repo: no\nstage: A 准备材料\ndetail: 当前目录还不是 git 仓库\n'
  exit 0
fi

BRANCH=$(git symbolic-ref --short HEAD 2>/dev/null || echo "DETACHED")
DIRTY_COUNT=$(git status --porcelain | wc -l | tr -d ' ')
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
  st=$(printf '%s\n' "$content" | head -n 10 | awk '$0 == "状态：草稿" { print "草稿"; exit } $0 == "状态：已确认" { print "已确认"; exit }')
  if [ -n "$st" ]; then
    echo "$st"
  else
    echo "状态行缺失"
  fi
}

printf 'branch: %s\n' "$BRANCH"
printf 'dirty_files: %s\n' "$DIRTY_COUNT"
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
  exit 0
fi
if [ "$P_STATUS" != "已确认" ]; then
  printf 'stage: C 确定技术方案\ndetail: docs/project.md 为「%s」\n' "$P_STATUS"
  exit 0
fi
if [ "$B_STATUS" != "已确认" ]; then
  printf 'stage: D 拆功能清单\ndetail: docs/backlog.md 为「%s」\n' "$B_STATUS"
  exit 0
fi

# 阶段 E：解析 docs/backlog.md（仅解析同时含“编号”和“状态”列的首个表格）
printf 'stage: E 功能开发\n'

HAS_BACKLOG_TABLE=$(printf '%s\n' "$B_CONTENT" | awk -F'|' '
  function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
  /^\|/ {
    idcol = 0; scol = 0
    for (i = 2; i < NF; i++) {
      h = trim($i)
      if (h == "编号") idcol = i
      if (h == "状态") scol = i
    }
    if (idcol > 0 && scol > 0) { print "1"; exit }
  }
')
if [ "$HAS_BACKLOG_TABLE" != "1" ]; then
  printf 'active_feature: 无法解析 backlog 表格\n'
  exit 0
fi

pick_feature() {
  target="$1"
  printf '%s\n' "$B_CONTENT" | awk -F'|' -v t="$target" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    {
      if (in_table) {
        if ($0 !~ /^\|/) exit
        if ($0 ~ /^\|[ \t:-]+\|/) next
        if (trim($scol) == t) {
          id = trim($idcol)
          name = (namecol > 0 ? trim($namecol) : "")
          note = (notecol > 0 ? trim($notecol) : "")
          if (t == "阻塞") {
            if (!has_first) {
              first_line = id "\t" name "\t" note
              has_first = 1
            }
            if (index(note, "排队待恢复") > 0) {
              printf "%s\t%s\t%s\n", id, name, note
              printed = 1
              exit
            }
          } else {
            printf "%s\t%s\t%s\n", id, name, note
            printed = 1
            exit
          }
        }
        next
      }
      if ($0 ~ /^\|/) {
        idcol = 0; namecol = 0; scol = 0; notecol = 0
        for (i = 2; i < NF; i++) {
          h = trim($i)
          if (h == "编号") idcol = i
          if (h == "功能") namecol = i
          if (h == "状态") scol = i
          if (h == "备注") notecol = i
        }
        if (idcol > 0 && scol > 0) {
          in_table = 1
        }
      }
    }
    END {
      if (!printed && has_first) {
        printf "%s\n", first_line
      }
    }
  '
}

for st in "设计中" "待确认" "开发中" "阻塞" "未开始"; do
  HIT=$(pick_feature "$st")
  if [ -n "$HIT" ]; then
    FID=$(printf '%s' "$HIT" | cut -f1)
    FNAME=$(printf '%s' "$HIT" | cut -f2)
    FNOTE=$(printf '%s' "$HIT" | cut -f3)
    printf 'active_feature: %s %s (%s)\n' "$FID" "$FNAME" "$st"

    if [ "$st" = "阻塞" ]; then
      printf 'blocked_note: %s\n' "$FNOTE"
    fi

    if [ "$st" = "开发中" ]; then
      FBRANCH="feat/$FID"
      FFILE=$(git -c core.quotepath=false ls-tree -r --name-only "$FBRANCH" -- docs/features/ 2>/dev/null | grep -E "^docs/features/${FID}-.*\.md$" | head -n 1 || true)
      if [ -n "$FFILE" ]; then
        if [ "$BRANCH" = "$FBRANCH" ] && [ -f "$FFILE" ]; then
          FCONTENT=$(LC_ALL=C tr -d '\r' < "$FFILE")
        else
          FCONTENT=$(git show "$FBRANCH:$FFILE" 2>/dev/null | LC_ALL=C tr -d '\r' || true)
        fi
        PENDING_CHANGE=$(printf '%s\n' "$FCONTENT" | awk '/^## 变更记录/{f=1;next} /^## /{f=0} f && index($0, "（待人确认）") > 0 {c++} END{print c+0}')
        UNCHECKED=$(printf '%s\n' "$FCONTENT" | awk '/^## 任务/{f=1;next} /^## /{f=0} f && /^- \[ \]/{c++} END{print c+0}')
        LAST_PROG=$(printf '%s\n' "$FCONTENT" | awk '/^## 进度/{f=1;next} /^## /{f=0} f && /^- /{last=$0} END{print last}')
        HAS_REVIEW=$(printf '%s\n' "$FCONTENT" | awk '/^## 审查记录/{f=1;next} /^## /{f=0} f && /^### /{c++} END{print c+0}')
        printf 'feature_file: %s\n' "$FFILE"
        printf 'pending_change: %s\n' "$PENDING_CHANGE"
        printf 'unchecked_tasks: %s\n' "$UNCHECKED"
        printf 'last_progress: %s\n' "${LAST_PROG:-无}"
        printf 'review_count: %s\n' "$HAS_REVIEW"
      else
        printf 'feature_file: 未在分支 %s 找到 docs/features/%s-*.md\n' "$FBRANCH" "$FID"
      fi
    fi
    exit 0
  fi
done

printf 'active_feature: 全部已完成\n'
