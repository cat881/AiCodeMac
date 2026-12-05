#!/usr/bin/env bash
# 安装 APK；包名可选，给出后自动启动 Launcher。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

apk="${1:?用法: install-apk.sh <apk> [package] [activity]}"
pkg="${2:-}"
activity="${3:-}"
[ -f "$apk" ] || die "找不到 APK：$apk"

info "安装 $apk"
"$ADB" install -r "$apk"

if [ -n "$pkg" ]; then
  if [ -z "$activity" ]; then
    activity="$("$ADB" shell cmd package resolve-activity --brief "$pkg" 2>/dev/null | tail -n 1 | tr -d '\r')"
  fi
  case "$activity" in
    ""|*"No activity"*|*"Error"*)
      info "已安装，但未解析到启动 Activity：$pkg" ;;
    *)
      info "启动 $activity"
      "$ADB" shell am start -n "$activity" >/dev/null ;;
  esac
fi
