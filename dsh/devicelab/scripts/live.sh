#!/usr/bin/env bash
# 实时画面：scrcpy（窗口）。真机与模拟器都适用。
set -euo pipefail

command -v scrcpy >/dev/null 2>&1 || {
  echo "未安装 scrcpy：brew install scrcpy" >&2
  exit 1
}

exec scrcpy "$@"
