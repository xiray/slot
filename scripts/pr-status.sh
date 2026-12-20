#!/usr/bin/env bash
# 查看 Slot 提交到各 awesome 列表的 PR 状态
#
# 用法：
#   scripts/pr-status.sh                 # 查看默认的 8 个 PR
#   scripts/pr-status.sh owner/repo#123  # 查看指定 PR

set -uo pipefail

DEFAULT_PRS=(
  "jyguyomarch/awesome-productivity#477"
  "SKaplanOfficial/Mac-Menubar-Megalist#155"
  "gendotnew/macos-apps#372"
  "Axorax/awesome-free-apps#729"
  "open-saas-directory/awesome-native-macosx-apps#387"
  "jaywcjlove/awesome-swift-macos-apps#378"
  "serhii-londar/open-source-mac-os-apps#3050"
  "jaywcjlove/awesome-mac#6078"
)

if ! command -v gh >/dev/null 2>&1; then
  echo "需要 GitHub CLI (gh)：brew install gh" >&2
  exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "需要 jq：brew install jq" >&2
  exit 1
fi
if ! gh auth status >/dev/null 2>&1; then
  echo "请先运行 gh auth login 登录 GitHub" >&2
  exit 1
fi

if [[ $# -gt 0 ]]; then
  prs=("$@")
else
  prs=("${DEFAULT_PRS[@]}")
fi

echo "PR 状态 · $(date '+%Y-%m-%d %H:%M:%S')"
echo
printf "%-50s %-8s %-11s %-7s %-9s %-8s %-16s %s\n" \
  "PR" "STATE" "MERGE" "CHECKS" "COMMENTS" "REVIEWS" "UPDATED" "TITLE"
printf '%s\n' "--------------------------------------------------------------------------------------------------------------------------------------------------------------------------"

open=0
merged=0
closed=0
failed=0

for item in "${prs[@]}"; do
  if [[ "$item" != *"#"* ]]; then
    printf "%-50s %s\n" "$item" "跳过：格式应为 owner/repo#123"
    failed=$((failed + 1))
    continue
  fi

  repo="${item%#*}"
  num="${item##*#}"
  json="$(gh pr view "$num" -R "$repo" \
    --json state,mergeable,comments,reviews,statusCheckRollup,updatedAt,title 2>/dev/null)" || {
    printf "%-50s %s\n" "$item" "查询失败（网络/权限/PR 不存在？）"
    failed=$((failed + 1))
    continue
  }

  IFS=$'\t' read -r state merge checks comments reviews updated title < <(
    printf '%s' "$json" | jq -r '[
      .state,
      (if .mergeable == null or .mergeable == "UNKNOWN" then "-" else .mergeable end),
      ((.statusCheckRollup // []) | length),
      ((.comments // []) | length),
      ((.reviews // []) | length),
      (.updatedAt // ""),
      (.title // "")
    ] | @tsv'
  )

  if [[ -n "$updated" ]]; then
    updated="${updated:0:10} ${updated:11:5}"
  else
    updated="-"
  fi

  printf "%-50s %-8s %-11s %-7s %-9s %-8s %-16s %s\n" \
    "$item" "$state" "$merge" "$checks" "$comments" "$reviews" "$updated" "$title"

  case "$state" in
    OPEN) open=$((open + 1)) ;;
    MERGED) merged=$((merged + 1)) ;;
    CLOSED) closed=$((closed + 1)) ;;
  esac
done

echo
echo "合计 $((${#prs[@]} - failed)) 个 · OPEN $open · MERGED $merged · CLOSED $closed · 查询失败 $failed"
echo "注：MERGE 显示 - 通常是 PR 已合并或 GitHub 正在计算合并状态，稍后再运行一次即可。"
