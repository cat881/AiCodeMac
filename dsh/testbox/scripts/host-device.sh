#!/usr/bin/env bash
# 管理宿主 Android 设备：列出、启动模拟器、连接无线真机。
# 模拟器必须跑在宿主；Apple Silicon 的 Linux 容器没有 KVM。
set -euo pipefail

SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
ADB="$SDK/platform-tools/adb"
[ -x "$ADB" ] || ADB="$(command -v adb || true)"
if [ -z "$ADB" ]; then
  echo "找不到 adb：请安装 Android platform-tools，或设置 ANDROID_HOME" >&2
  exit 1
fi

cmd="${1:-devices}"
shift || true

case "$cmd" in
  devices)
    "$ADB" start-server >/dev/null
    "$ADB" devices -l
    ;;
  share)
    # 容器需要访问宿主 adb server：让它监听所有接口（仅在可信网络使用）。
    "$ADB" kill-server >/dev/null 2>&1 || true
    "$ADB" -a start-server >/dev/null
    "$ADB" devices -l
    echo "adb server 已监听 0.0.0.0:5037；容器通过 host.docker.internal:5037 访问。" >&2
    echo "注意：同一局域网内的其他机器也能连接该端口，用完可 adb kill-server 恢复。" >&2
    ;;
  emulator)
    avd="${1:?用法: host-device.sh emulator <avd-name>}"
    emulator="$SDK/emulator/emulator"
    if [ ! -x "$emulator" ]; then
      echo "未安装 emulator 组件。先执行：" >&2
      echo "  \"$SDK/cmdline-tools/latest/bin/sdkmanager\" \"emulator\" \"system-images;android-34;google_apis;arm64-v8a\"" >&2
      exit 1
    fi
    echo "启动 $avd（无窗口）；如报 HV_DENIED，请在宿主终端执行同样命令。" >&2
    exec "$emulator" -avd "$avd" -no-snapshot -no-audio -gpu swiftshader_indirect
    ;;
  connect)
    target="${1:?用法: host-device.sh connect <ip>:5555}"
    "$ADB" connect "$target"
    "$ADB" devices -l
    ;;
  tcpip)
    serial="${1:?用法: host-device.sh tcpip <serial>}"
    "$ADB" -s "$serial" tcpip 5555
    echo "已开启无线调试；用 host-device.sh connect <手机IP>:5555 连接。"
    ;;
  *)
    echo "用法: host-device.sh {devices|share|emulator <avd>|connect <ip:port>|tcpip <serial>}" >&2
    exit 2
    ;;
esac
