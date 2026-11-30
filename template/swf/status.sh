#!/bin/sh
# 自动判断当前项目所处的工作流阶段（判定规则见 swf/guide/routing.md §10，只读，不切换分支）
# 用法：sh swf/status.sh
# 末尾的 next_skill / next_prompt / next_hint / next_prompt_file 为按 swf/guide/routing.md §10 路由算出的下一步（没有对应项时为 -）

set -eu
# 以项目根目录（swf/ 的上一级）为准，在子目录中运行也不会误判
cd "$(dirname "$0")/.." || exit 1

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  printf 'git_repo: no\nstage: A 准备材料\ndetail: 当前目录还不是 git 仓库\n'
  printf 'next_skill: swf-1-session\nnext_prompt: P0\nnext_hint: 初始化项目（运行 sh swf/init.sh 并提交）\nnext_prompt_file: swf/prompts/P0.md\n'
  printf 'summary: 阶段 A 准备材料｜尚未初始化 Git 仓库｜下一步：初始化项目（运行 sh swf/init.sh 并提交）\n'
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

# 批准记录（swf/approve.sh 在开发者确认后写入，AGENTS.md §1）：取最后一条匹配记录的第 4 列（指纹或提交）
# appr_from <内容> <类型正则> [对象]
appr_from() {
  printf '%s\n' "$1" | awk -F' [|] ' -v k="$2" -v t="${3:-}" '/^- / && $2 ~ ("^(" k ")$") && (t == "" || $3 == t) { h = $4 } END { print h }'
}
fp() { printf '%s\n' "$2" | sh swf/approval-hash.sh "$1"; }
APPROVE_CMD="sh swf/approve.sh"

# 输出下一步与一行给人看的进度（summary）；钩子未启用时优先提示初始化
SUMMARY=""
next_step() {
  if [ "$HOOKS_STATE" = "disabled" ] && [ -f swf/init.sh ]; then
    set -- swf-1-session P0 "先运行 sh swf/init.sh 启用钩子，再$3"
  elif [ "$HAS_MAIN" -eq 0 ] && [ "$BRANCH" != "main" ]; then
    set -- "$1" "$2" "仓库没有 main 分支（SWF 的核心文档、功能分支与合并都以 main 为准），先请开发者决定是否改名（如 git branch -m $BRANCH main），再$3"
  elif [ -n "$UNCOMMITTED_DOCS" ]; then
    set -- "$1" "$2" "先请开发者确认并提交核心文档的未提交修改（$UNCOMMITTED_DOCS），再$3"
  elif [ -n "$DROPPED_RECORDS" ]; then
    set -- "$1" "$2" "功能分支上有改过功能文件、又被 git reset / amend / rebase 撤回的提交（$DROPPED_RECORDS）：先如实告诉开发者，在功能文件“问题”中逐个登记提交号、撤回的内容与原因（被撤回的验证补记为“中断”），再$3"
  fi
  printf 'next_skill: %s\nnext_prompt: %s\nnext_hint: %s\n' "$1" "$2" "$3"
  # 下一步要读的提示词文件（swf/prompts/Px.md，只读这一份）
  case "$2" in P[0-9]*) printf 'next_prompt_file: swf/prompts/%s.md\n' "$2" ;; *) printf 'next_prompt_file: -\n' ;; esac
  printf 'summary: %s｜下一步：%s\n' "${SUMMARY:-进度未知}" "$3"
}

# 阶段 B–D 的下一步：文档缺失则起草，草稿或缺状态行则审阅后确认 / 修改
doc_next() {
  case "$1" in
    缺失) next_step swf-2-plan "$3" "$4" ;;
    草稿)
      DOC_CONTENT=$(read_doc "$2")
      if [ -n "$(appr_from "$(read_doc docs/approvals/docs.md)" doc "$2")" ] && [ "$(appr_from "$(read_doc docs/approvals/docs.md)" doc "$2")" = "$(fp doc "$DOC_CONTENT")" ]; then
        printf 'approval: 已批准\n'
        next_step swf-2-plan P4 "开发者已批准 $2：把状态改为“已确认”并单独提交"
      elif [ "$2" = docs/project.md ]; then
        next_step swf-2-plan P4 "在回复正文中完整列出 docs/project.md 的全部方案表（含编码规范）与本机环境核对表，末尾用编号文字选项（不弹框）请开发者整体采用或指出要调整的项；最后运行 $APPROVE_CMD $2 把待确认内容的摘要给开发者看，开发者确认后记录批准（swf/guide/confirm.md §9.5）"
      else
        next_step swf-2-plan P4 "带开发者审阅 $2 草稿，或直接确认 / 提出修改意见；最后运行 $APPROVE_CMD $2 把待确认内容的摘要给开发者看，开发者确认后记录批准（swf/guide/confirm.md §9.5）"
      fi ;;
    *) next_step swf-2-plan P4 "$2 的前 10 行缺少状态行，补上后再确认或修改" ;;
  esac
}

# 已跟踪的核心文档有未提交的修改（如合并后改了 backlog 状态却没提交）时，下一步先提醒提交
DROPPED_RECORDS=""
UNCOMMITTED_DOCS=$(git -c core.quotepath=false status --porcelain -- docs/open-questions.md docs/project.md docs/backlog.md 2>/dev/null | awk '$1 != "??" {print $NF}' | tr '\n' ' ' | sed 's/ *$//')

printf 'branch: %s\n' "$BRANCH"
printf 'dirty_files: %s\n' "$DIRTY_COUNT"
printf 'uncommitted_core_docs: %s\n' "${UNCOMMITTED_DOCS:-无}"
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
  SUMMARY="阶段 A 准备材料｜尚无需求材料"
  next_step swf-2-plan P1 "把需求材料放进 docs/inputs/ 后梳理需求；没有现成材料时可以直接开始访谈"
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
  SUMMARY="阶段 B 梳理需求｜open-questions：$Q_STATUS"
  doc_next "$Q_STATUS" docs/open-questions.md P1 "梳理需求并起草 docs/open-questions.md"
  exit 0
fi
if [ "$P_STATUS" != "已确认" ]; then
  printf 'stage: C 确定技术方案\ndetail: docs/project.md 为「%s」\n' "$P_STATUS"
  SUMMARY="阶段 C 技术方案｜project：$P_STATUS"
  doc_next "$P_STATUS" docs/project.md P2 "确定技术方案并起草 docs/project.md"
  exit 0
fi
if [ "$B_STATUS" != "已确认" ]; then
  printf 'stage: D 拆功能清单\ndetail: docs/backlog.md 为「%s」\n' "$B_STATUS"
  SUMMARY="阶段 D 功能清单｜backlog：$B_STATUS"
  doc_next "$B_STATUS" docs/backlog.md P3 "拆分功能清单并起草 docs/backlog.md"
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
  SUMMARY="阶段 E 功能开发｜backlog 表格无法解析"
  printf 'active_feature: 无法解析 backlog 表格\n'
  next_step - - "docs/backlog.md 中没有同时含“编号”和“状态”列的表格，请先修正"
  exit 0
fi

# 功能完成数（用于 summary）
FEAT_COUNTS=$(printf '%s\n' "$B_CONTENT" | awk -F'|' '
  function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
  {
    if (in_table) {
      if ($0 !~ /^\|/) exit
      if ($0 ~ /^\|[ \t:-]+\|/) next
      total++
      if (trim($scol) == "已完成") done++
      next
    }
    if ($0 ~ /^\|/) {
      idcol = 0; scol = 0
      for (i = 2; i < NF; i++) { h = trim($i); if (h == "编号") idcol = i; if (h == "状态") scol = i }
      if (idcol > 0 && scol > 0) in_table = 1
    }
  }
  END { printf "%d/%d", done, total }
')
SUMMARY="阶段 E 功能开发｜功能 $FEAT_COUNTS 已完成"

# docs/project.md §4 引用的脚本是否都存在（与 doctor.sh 4.1 相同的规则；看当前工作区）
S4_MISSING=""
if [ -f docs/project.md ]; then
  for s in $(LC_ALL=C tr -d '\r' < docs/project.md \
    | awk '/^## 4[.、． ]/ { f = 1; next } /^## / { f = 0 } f' \
    | grep -o '`[^`]*`' | tr -d '`' | tr ' \t;|&' '\n\n\n\n\n' \
    | grep -E '^(\./)?[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)*\.(sh|ps1|cmd|bat|py)$' | sed 's#^\./##' | sort -u || true); do
    [ -f "$s" ] || S4_MISSING="$S4_MISSING $s"
  done
  S4_MISSING=${S4_MISSING# }
fi
printf 's4_missing_scripts: %s\n' "${S4_MISSING:-无}"
S4_P12_NOTE=""
[ -z "$S4_MISSING" ] || S4_P12_NOTE="；docs/project.md §4 引用的脚本不存在（$S4_MISSING），先停下请开发者选择：新增任务补齐（推荐；只新增脚本的免复审，同时改了业务代码或配置的走复审，再验证）/ 经同意后用替代方式验证 / 修改 §4"

# 测试与验证脚本的路径（fix_scope 用）：测试目录、*.test.* / *.spec.*、*Test.java 之类，以及 scripts/ 下名字含 test、smoke、check、verify 的脚本
TEST_PATH_RE='(^|/)(test|tests|__tests__|spec|specs|e2e)/|\.(test|spec)\.[A-Za-z0-9]+$|(Test|Tests|IT|Spec)\.(java|kt|groovy|scala|cs)$|_test\.(go|py|rb)$|(^|/)test_[^/]*\.py$|^scripts/[^/]*(test|smoke|check|verify)[^/]*$'

# 重新验证的范围（P12 第 2 步）：已有过实际验证时，手工验证只重做未勾选的 AC 与上次验证之后新增任务覆盖的 AC
reverify_ac() {
  REVERIFY_NOTE=""
  [ -n "${FCONTENT:-}" ] || return 0
  LASTV=$(git log -1 --format=%H -G'^- 实际验证：' "$FBRANCH" -- "$FFILE" 2>/dev/null || true)
  if [ -z "$LASTV" ]; then
    printf 'reverify_ac: 全部（第 1 次验证）\n'
    return 0
  fi
  UNCHK=$(printf '%s\n' "$FCONTENT" | awk '/^## 验收标准/{f=1;next} /^## /{f=0} f && /^- \[ \] AC[0-9]+/' | grep -oE '^- \[ \] AC[0-9]+' | grep -oE 'AC[0-9]+' || true)
  NEWT=$(git diff -U100000 "$LASTV" "$FBRANCH" -- "$FFILE" 2>/dev/null | LC_ALL=C tr -d '\r' | awk '/^[+ ]## /{t=(index($0, "## 任务") == 2)} t && /^\+- \[[ xX]\] T[0-9]+/' | grep -oE 'AC[0-9]+' || true)
  RV=$(printf '%s\n%s\n' "$UNCHK" "$NEWT" | grep -v '^$' | sed 's/^AC//' | sort -n -u | sed 's/^/AC/' | tr '\n' ' ' | sed 's/ *$//')
  printf 'reverify_ac: %s\n' "${RV:-无（自动化验证整套重跑即可）}"
  REVERIFY_NOTE="（重新验证：自动化验证整套重跑，手工验证只重做 ${RV:-（无）}，其余沿用上次证据）"
}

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
    SUMMARY="$SUMMARY｜$FID $FNAME（$st）"

    case "$st" in
      设计中) next_step swf-3-feature P5 "续写 $FID 功能文件" ;;
      待确认)
        PF=$(git -c core.quotepath=false ls-tree -r --name-only "$( [ "$HAS_MAIN" -eq 1 ] && echo main || echo HEAD )" -- docs/features/ 2>/dev/null | grep -E "^docs/features/${FID}-.*\.md$" | head -n 1 || true)
        PA=$(appr_from "$(read_doc "docs/approvals/$FID.md")" feature)
        if [ -n "$PF" ] && [ -n "$PA" ] && [ "$PA" = "$(fp feature "$(read_doc "$PF")")" ]; then
          printf 'approval: 已批准\n'
          next_step swf-3-feature P6 "开发者已批准 $FID 的功能文件：把 backlog 改为“开发中”并提交，拉出 feat/$FID，然后连续执行任务"
        else
          if [ -n "$PA" ]; then printf 'approval: 批准后又有改动\n'; else printf 'approval: 未批准\n'; fi
          next_step swf-3-feature P6 "完成开发前文档检查后，带开发者审阅 $FID 功能文件；最后运行 $APPROVE_CMD $FID 把待确认内容的摘要给开发者看，开发者确认后记录批准，再改为开发中、建分支并连续执行任务"
        fi
        ;;
      未开始)
        if [ -n "$S4_MISSING" ]; then
          next_step swf-3-feature P5 "起草 $FID 功能文件（先核对前置依赖已完成）；注意 docs/project.md §4 引用的脚本不存在（$S4_MISSING）：下一个起草的应是补齐它们的功能（swf/guide/stages.md §3.4），$FID 不是这一项时先请开发者决定调整 backlog 顺序或修改 §4"
        else
          next_step swf-3-feature P5 "起草 $FID 功能文件（先核对前置依赖已完成）"
        fi
        ;;
      阻塞)
        printf 'blocked_note: %s\n' "$FNOTE"
        case "$FNOTE" in
          *排队待恢复*) next_step swf-6-change P9 "恢复 $FID 的开发" ;;
          *)
            NEXT_NEW=$(pick_feature "未开始" | cut -f1)
            if [ -n "$NEXT_NEW" ]; then
              next_step swf-3-feature P5 "$FID 阻塞中，可先起草 $NEXT_NEW 功能文件（先核对前置依赖已完成）"
            else
              next_step swf-6-change P15 "等待 $FID 的答复；收到后先登记答复，再解除阻塞（P15、P9）"
            fi
            ;;
        esac
        ;;
    esac

    if [ "$st" = "开发中" ]; then
      FBRANCH="feat/$FID"
      # 返工（swf/guide/feature.md §4.7）：backlog 备注中“返工第 N 次”的最大 N
      REWORK_N=$(printf '%s\n' "$FNOTE" | LC_ALL=C awk '{
        s = $0
        while (match(s, /返工第[ \t]*[0-9]+/)) {
          t = substr(s, RSTART, RLENGTH); gsub(/[^0-9]/, "", t)
          if (t + 0 > m) m = t + 0
          s = substr(s, RSTART + RLENGTH)
        }
      } END { print m + 0 }')
      FFILE=$(git -c core.quotepath=false ls-tree -r --name-only "$FBRANCH" -- docs/features/ 2>/dev/null | grep -E "^docs/features/${FID}-.*\.md$" | head -n 1 || true)
      if [ -n "$FFILE" ]; then
        if [ "$BRANCH" = "$FBRANCH" ] && [ -f "$FFILE" ]; then
          FCONTENT=$(LC_ALL=C tr -d '\r' < "$FFILE")
        else
          FCONTENT=$(git show "$FBRANCH:$FFILE" 2>/dev/null | LC_ALL=C tr -d '\r' || true)
        fi
        if [ "$BRANCH" = "$FBRANCH" ] && [ -f "docs/approvals/$FID.md" ]; then
          AFC=$(LC_ALL=C tr -d '\r' < "docs/approvals/$FID.md")
        else
          AFC=$(git show "$FBRANCH:docs/approvals/$FID.md" 2>/dev/null | LC_ALL=C tr -d '\r' || true)
        fi
        PENDING_CHANGE=$(printf '%s\n' "$FCONTENT" | awk '/^## 变更记录/{f=1;next} /^## /{f=0} f && index($0, "（待确认）") > 0 {c++} END{print c+0}')
        UNCHECKED=$(printf '%s\n' "$FCONTENT" | awk '/^## 任务/{f=1;next} /^## /{f=0} f && /^- \[ \]/{c++} END{print c+0}')
        LAST_PROG=$(printf '%s\n' "$FCONTENT" | awk '/^## 进度/{f=1;next} /^## /{f=0} f && /^- /{last=$0} END{print last}')
        CHECKED=$(printf '%s\n' "$FCONTENT" | awk '/^## 任务/{f=1;next} /^## /{f=0} f && /^- \[x\]/{c++} END{print c+0}')
        SUMMARY="$SUMMARY，任务 $CHECKED/$((CHECKED + UNCHECKED))"
        HAS_REVIEW=$(printf '%s\n' "$FCONTENT" | awk '/^## 审查记录/{f=1;next} /^## /{f=0} f && /^### /{c++} END{print c+0}')
        REWORK_DONE=$(printf '%s\n' "$FCONTENT" | awk '/^## 进度/{f=1;next} /^## /{f=0} f && /^- 返工：/{c++} END{print c+0}')
        printf 'feature_file: %s\n' "$FFILE"
        printf 'pending_change: %s\n' "$PENDING_CHANGE"
        printf 'unchecked_tasks: %s\n' "$UNCHECKED"
        printf 'last_progress: %s\n' "${LAST_PROG:-无}"
        printf 'review_count: %s\n' "$HAS_REVIEW"
        # 最后一次代码审查（或登记免复审）之后，功能分支自己在 docs/ 以外的提交：有就说明审查没覆盖到最新代码
        CODE_AFTER_REVIEW=""
        if [ "$HAS_REVIEW" -gt 0 ]; then
          REV_A=$(git log -1 --format=%H -G'^- 代码审查：' "$FBRANCH" -- "$FFILE" 2>/dev/null || true)
          REV_B=$(git log -1 --format=%H -G'^- 已处理审查：.*免复审' "$FBRANCH" -- "$FFILE" 2>/dev/null || true)
          REV=$REV_A
          if [ -n "$REV_B" ] && { [ -z "$REV" ] || git merge-base --is-ancestor "$REV" "$REV_B" 2>/dev/null; }; then
            REV=$REV_B
          fi
          if [ -n "$REV" ]; then
            # --first-parent：只看功能分支自己的提交，合并 main 带进来的提交（如 P16 小修复）不算
            CODE_AFTER_REVIEW=$(git log --first-parent --no-merges --format=%h "$REV..$FBRANCH" -- . ':(exclude)docs' 2>/dev/null | tr '\n' ' ' | sed 's/ *$//')
          fi
        fi
        printf 'code_after_review: %s\n' "${CODE_AFTER_REVIEW:-无}"
        # 已提交又被撤回的记录（AGENTS.md §1）：功能分支 reflog 中已不可达、改过功能文件、且功能文件里没写明提交号的提交。
        # 内容原样保留在分支上的不算（rebase 到新的 main、只改提交说明的 amend）：按 git patch-id 比对，分支上有同样改动的跳过
        REACH_LIST=$(git rev-list "$FBRANCH" 2>/dev/null || true)
        KEPT_IDS=""
        for c in $(git reflog show --format=%H "refs/heads/$FBRANCH" 2>/dev/null | awk '!s[$0]++' || true); do
          case "$REACH_LIST" in *"$c"*) continue ;; esac
          if [ -n "$(git diff-tree --root --no-commit-id --name-only -r "$c" -- "$FFILE" 2>/dev/null)" ]; then
            if [ -z "$KEPT_IDS" ]; then
              # 只算一次：功能分支自己的提交（main 存在时为 main..分支，否则最近 200 个）的补丁指纹
              if [ "$HAS_MAIN" -eq 1 ]; then KEPT_RANGE="main..$FBRANCH"; else KEPT_RANGE="-n 200 $FBRANCH"; fi
              # shellcheck disable=SC2086
              KEPT_IDS=" $(git log --no-merges -p $KEPT_RANGE 2>/dev/null | git patch-id --stable 2>/dev/null | cut -d' ' -f1 | tr '\n' ' ')"
            fi
            pid=$(git show "$c" 2>/dev/null | git patch-id --stable 2>/dev/null | cut -d' ' -f1)
            if [ -n "$pid" ]; then
              case "$KEPT_IDS" in *" $pid "*) continue ;; esac
            fi
            short=$(printf '%.7s' "$c")
            printf '%s\n' "$FCONTENT" | grep -qF "$short" || DROPPED_RECORDS="$DROPPED_RECORDS $short"
          fi
        done
        DROPPED_RECORDS=${DROPPED_RECORDS# }
        printf 'dropped_records: %s\n' "${DROPPED_RECORDS:-无}"
        # “开发中”细分路由（swf/guide/routing.md §10，顺序命中）
        if [ "$REWORK_N" -gt "$REWORK_DONE" ]; then
          # backlog 已重开返工，功能文件还停在上一轮（最后一行可能是“验收报告”），不能按旧进度提示合并
          next_step swf-6-change P17 "$FID 已在 backlog 重开返工第 $REWORK_N 次，功能文件还没登记：在 $FBRANCH 上登记返工（swf/guide/feature.md §4.7 第 4 步）"
        elif [ "$PENDING_CHANGE" -gt 0 ]; then
          CA=$(appr_from "$AFC" 'feature|change')
          # 批准要在功能文件最后一次提交之后（按提交的先后判断，不比提交时间）
          CA_C=$(git log -1 --format=%H "$FBRANCH" -- "docs/approvals/$FID.md" 2>/dev/null || true)
          CF_C=$(git log -1 --format=%H "$FBRANCH" -- "$FFILE" 2>/dev/null || true)
          if [ -n "$CA" ] && [ "$CA" = "$(fp feature "$FCONTENT")" ] && [ -n "$CA_C" ] && { [ -z "$CF_C" ] || git merge-base --is-ancestor "$CF_C" "$CA_C" 2>/dev/null; }; then
            printf 'approval: 已批准\n'
            next_step swf-3-feature - "开发者已批准 $FID 的变更：把变更记录中的“（待确认）”改为“（已确认）”并提交，再继续开发"
          else
            next_step swf-3-feature - "请开发者确认 $FID 变更记录中“待确认”的项：逐条讨论、运行 $APPROVE_CMD $FID --change 把待确认的变更给开发者看，开发者确认后记录批准，批准前不继续开发"
          fi
        elif [ "$UNCHECKED" -gt 0 ]; then
          next_step swf-3-feature P7 "连续执行 $FID 未完成的任务（新会话先核对接续）"
        elif [ -n "$CODE_AFTER_REVIEW" ] && case "$LAST_PROG" in "- 代码审查："*没有问题*|"- 已处理审查："*|"- 实际验证："*|"- 验收报告："*) true ;; *) false ;; esac; then
          next_step swf-4-review P10 "最后一次审查之后 $FID 又改了代码（$CODE_AFTER_REVIEW），先补登记任务并复审，再继续验证或验收"
        else
          case "$LAST_PROG" in
            "- 任务："*)
              if [ "$HAS_REVIEW" -eq 0 ]; then
                next_step swf-4-review P10 "对 $FID 做初审（能派子代理就交给只读子代理，否则在当前会话按只读视角审查）"
              else
                # 审查之后改了哪些文件：全部是测试与验证脚本时提示可登记免复审（AGENTS.md §4，AI 仍要看一眼 diff 确认）
                FIX_FILES=""
                [ -z "${REV:-}" ] || FIX_FILES=$(git log --first-parent --no-merges --name-only --format= "$REV..$FBRANCH" -- . ':(exclude)docs' 2>/dev/null | grep -v '^$' | sort -u || true)
                NON_TEST=$(printf '%s\n' "$FIX_FILES" | grep -v '^$' | grep -Ev "$TEST_PATH_RE" || true)
                if [ -n "$FIX_FILES" ] && [ -z "$NON_TEST" ]; then
                  printf 'fix_scope: 只改测试与验证脚本（%s）\n' "$(printf '%s\n' "$FIX_FILES" | tr '\n' ' ' | sed 's/ *$//')"
                  next_step swf-4-review P11 "$FID 审查之后只改了测试与验证脚本：看一眼 diff 确认没有业务代码和配置后，登记免复审（AGENTS.md §4），再做实际验证；有疑问就复审"
                else
                  [ -z "$FIX_FILES" ] || printf 'fix_scope: 含业务代码或配置（%s）\n' "$(printf '%s\n' "$NON_TEST" | head -n 5 | tr '\n' ' ' | sed 's/ *$//')"
                  next_step swf-4-review P10 "对 $FID 做复审（只审新改动；只改一处逻辑且补了复现测试、已自查的，可按 AGENTS.md §4 登记免复审）"
                fi
              fi
              ;;
            "- 代码审查："*没有问题*|"- 已处理审查："*) reverify_ac; next_step swf-5-deliver P12 "对 $FID 做实际验证$REVERIFY_NOTE$S4_P12_NOTE" ;;
            "- 实际验证："*，中断*)
              # 进度末尾连续几行“实际验证：…中断”
              INTR=$(printf '%s\n' "$FCONTENT" | awk '/^## 进度/{f=1;next} /^## /{f=0} f && /^- /{ if ($0 ~ /^- 实际验证：/ && index($0, "，中断") > 0) c++; else c = 0 } END{print c+0}')
              if [ "$INTR" -ge 2 ]; then
                next_step swf-5-deliver P12 "$FID 的实际验证已连续中断 $INTR 次：停下把中断原因汇报给开发者，由他决定怎么处理，不要再自己重试"
              else
                reverify_ac
                next_step swf-5-deliver P12 "$FID 上次实际验证中断：排除原因后重新验证，作为下一次（第 N+1 次）记录$REVERIFY_NOTE$S4_P12_NOTE"
              fi
              ;;
            "- 代码审查："*) next_step swf-4-review P11 "逐条核实并处理 $FID 的审查结论" ;;
            "- 实际验证："*"，全部通过"|"- 实际验证："*"，全部通过（"*) next_step swf-5-deliver P13 "$FID 实际验证全部通过：出验收报告" ;;
            "- 实际验证："*) reverify_ac; next_step swf-5-deliver P12 "$FID 的实际验证还有未决项：无法验证或只在替代环境验证的项，先请开发者决定补齐条件还是接受为遗留；不通过的项先新增修复任务；都处理完之前不出验收报告" ;;
            "- 验收报告："*)
              MC=$(appr_from "$AFC" merge)
              TIP=$(git rev-parse -q --verify "$FBRANCH" 2>/dev/null || true)
              if [ -n "$MC" ] && [ -n "$TIP" ] && git merge-base --is-ancestor "$MC" "$TIP" 2>/dev/null && [ -z "$(git diff --name-only "$MC" "$TIP" | grep -v '^docs/approvals/' || true)" ]; then
                printf 'approval: 已批准合并\n'
                next_step swf-5-deliver P13 "开发者已批准合并 $FID：用 merge --no-ff 合回 main，标为“已完成”，删除功能分支"
              else
                next_step swf-5-deliver P13 "等开发者试用 $FID：开发者说试用通过后，在 $FBRANCH 上运行 $APPROVE_CMD $FID --merge 把待确认内容给开发者看，开发者确认后记录批准，再合并；试用发现问题时登记试用反馈（swf/guide/feature.md §4.8）"
              fi
              ;;
            "- 试用反馈："*) next_step swf-5-deliver P13 "为 $FID 的试用反馈逐条核实并拟定修复任务，请开发者确认（swf/guide/feature.md §4.8）" ;;
            "- 返工："*) next_step swf-6-change P17 "为 $FID 登记返工任务并请开发者确认（swf/guide/feature.md §4.7）" ;;
            *) next_step swf-1-session P8 "从 $FID 的进度判断不出下一步，先核对接续" ;;
          esac
        fi
      else
        printf 'feature_file: 未在分支 %s 找到 docs/features/%s-*.md\n' "$FBRANCH" "$FID"
        if [ "$REWORK_N" -gt 0 ] && ! git rev-parse --verify -q "refs/heads/$FBRANCH" >/dev/null; then
          next_step swf-6-change P17 "$FID 已在 backlog 重开返工第 $REWORK_N 次：从 main 拉出 $FBRANCH 并登记返工（swf/guide/feature.md §4.7 第 3–4 步）"
        else
          next_step swf-1-session P8 "核对 $FID：功能分支上找不到功能文件"
        fi
      fi
    fi
    exit 0
  fi
done

printf 'active_feature: 全部已完成\n'
next_step - - "全部功能已完成，汇报可交付的状态和遗留项"
