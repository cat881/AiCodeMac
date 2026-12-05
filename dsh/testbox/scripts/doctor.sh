#!/usr/bin/env bash
# 检查宿主是否具备运行 testbox 的条件；只报告，不改变环境。
set -uo pipefail

SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
ADB="$SDK/platform-tools/adb"
[ -x "$ADB" ] || ADB="$(command -v adb || true)"

fail=0
line() { printf '%-18s %s\n' "$1" "$2"; }
need() { if [ "$1" = "ok" ]; then line "$2" "OK"; else line "$2" "MISSING ($3)"; fail=1; fi; }

echo "== host =="
line "macOS" "$(sw_vers -productVersion 2>/dev/null || uname -s)"
line "arch" "$(uname -m)"

echo
echo "== android =="
if [ -n "$ADB" ] && [ -x "$ADB" ]; then
  need ok adb
  line "adb path" "$ADB"
  "$ADB" start-server >/dev/null 2>&1 || true
  devices="$("$ADB" devices 2>/dev/null | awk 'NR>1 && $2=="device" {print $1}' | paste -sd, -)"
  if [ -n "$devices" ]; then line "devices" "$devices"; else line "devices" "NONE（启动模拟器或连接真机）"; fail=1; fi
else
  need missing adb "安装 Android platform-tools"
fi

echo
echo "== container runtime =="
if command -v docker >/dev/null 2>&1; then
  need ok docker
  if docker info >/dev/null 2>&1; then line "daemon" "OK"; else line "daemon" "NOT RUNNING（启动 Docker Desktop 或 colima start）"; fail=1; fi
elif command -v podman >/dev/null 2>&1; then
  need ok podman
else
  need missing runtime "brew install colima docker && colima start"
fi

echo
if [ "$fail" -eq 0 ]; then
  echo "环境就绪：运行 testbox/scripts/run.sh <package> 开始测试。"
else
  echo "环境未就绪：按上面 MISSING 项补齐；模拟器请在宿主终端启动。"
fi
exit "$fail"
