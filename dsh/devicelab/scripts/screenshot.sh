#!/usr/bin/env bash
# 截取当前设备画面到 PNG。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

out="${1:-$ROOT/artifacts/screen-$(date +%Y%m%d-%H%M%S).png}"
mkdir -p "$(dirname "$out")"
"$ADB" exec-out screencap -p > "$out"
[ -s "$out" ] || die "截图失败（设备是否在线？）"
info "已保存：$out"
