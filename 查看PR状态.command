#!/bin/bash
# Slot PR 状态 · macOS 双击启动器
# 在 Finder 里双击即可运行 scripts/pr-status.sh 并查看各 PR 的当前状态。

set -u

# 从网上下载/解压后可能丢掉可执行位，这里自己补一下
if [ ! -x "$0" ]; then chmod +x "$0" 2>/dev/null; fi

# ---------- 定位脚本自身的真实路径（兼容软链接） ----------
SELF="$0"
while [ -L "$SELF" ]; do
  LINK="$(readlink "$SELF" 2>/dev/null)" || break
  case "$LINK" in
    /*) SELF="$LINK" ;;
    *)  SELF="$(dirname "$SELF")/$LINK" ;;
  esac
done
SELF_DIR="$(cd "$(dirname "$SELF")" 2>/dev/null && pwd)"

# Finder 启动的 Terminal 不一定带上 Homebrew 的 PATH（gh、jq 在这里）
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

find_root() {
  local d
  for d in "$SELF_DIR" "$SELF_DIR/.." "$HOME/project/slot" "$HOME/Projects/slot" "$HOME/slot"; do
    if [ -f "$d/scripts/pr-status.sh" ]; then
      (cd "$d" && pwd)
      return 0
    fi
  done
  return 1
}

ROOT="$(find_root)" || {
  echo "找不到 Slot 仓库（需要 scripts/pr-status.sh）。"
  echo "请把这个 .command 文件放回 Slot 仓库根目录再运行。"
  echo
  read -r -n 1 -s -p "按任意键关闭窗口…"
  echo
  exit 1
}

SCRIPT="$ROOT/scripts/pr-status.sh"
chmod +x "$SCRIPT" 2>/dev/null

if [ -t 1 ]; then printf '\033]0;Slot PR 状态\007'; fi

"$SCRIPT" "$@"
status=$?

if [ "${PR_STATUS_NO_PAUSE:-}" != "1" ] && [ -t 0 ] && [ -t 1 ]; then
  echo
  read -r -n 1 -s -p "按任意键关闭窗口…"
  echo
fi

exit "$status"
