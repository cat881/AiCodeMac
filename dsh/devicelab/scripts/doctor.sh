#!/usr/bin/env bash
# 检查宿主 Android 开发/测试环境；只读，不下载。
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

fail=0
row() { printf '%-22s %s\n' "$1" "$2"; }
mark() { if [ "$1" = ok ]; then row "$2" "OK"; else row "$2" "MISSING（$3）"; fail=1; fi; }

echo "== 宿主 =="
row "macOS" "$(sw_vers -productVersion 2>/dev/null || uname -s)"
row "arch" "$(uname -m)"
row "Hypervisor" "$(sysctl -n kern.hv_support 2>/dev/null || echo unknown)"

echo
echo "== JDK =="
if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/java" ]; then
  row "JAVA_HOME" "$JAVA_HOME"
  row "java" "$("$JAVA_HOME/bin/java" -version 2>&1 | head -1)"
else
  mark missing "JDK 17" "brew install openjdk@17"
fi

echo
echo "== Android SDK =="
row "SDK" "$SDK"
mark "$([ -x "$SDKMANAGER" ] && echo ok || echo missing)" "sdkmanager" "安装 command-line tools"
mark "$([ -x "$ADB" ] && echo ok || echo missing)" "adb" "sdkmanager platform-tools"
mark "$([ -x "$EMULATOR" ] && echo ok || echo missing)" "emulator" "运行 scripts/setup.sh"
if [ -x "$AVDMANAGER" ]; then
  avds="$("$AVDMANAGER" list avd 2>/dev/null | awk '/Name:/{print $2}' | paste -sd, -)"
  row "AVD" "${avds:-none}"
fi

echo
echo "== 设备 =="
if [ -x "$ADB" ]; then
  "$ADB" start-server >/dev/null 2>&1 || true
  devices="$("$ADB" devices 2>/dev/null | awk 'NR>1 && $2=="device" {print $1}' | paste -sd, -)"
  row "adb devices" "${devices:-none}"
  [ -n "$devices" ] || echo "  启动模拟器：scripts/emulator.sh start；或连接真机：scripts/device.sh connect <ip>:5555"
fi

echo
echo "== 画面 =="
if command -v scrcpy >/dev/null 2>&1; then
  row "scrcpy" "$(scrcpy --version 2>/dev/null | head -1)"
else
  row "scrcpy" "未安装（可选：实时画面，brew install scrcpy）"
fi
if command -v maestro >/dev/null 2>&1; then
  row "maestro" "$(maestro --version 2>/dev/null | head -1)"
else
  row "maestro" "未安装（可选：UI 测试，见 README）"
fi

echo
if [ "$fail" -eq 0 ]; then
  echo "环境就绪。"
else
  echo "按上面 MISSING 项补齐；首次安装运行 scripts/setup.sh。"
fi
exit "$fail"
