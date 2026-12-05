#!/usr/bin/env bash
# 设备管理：列出、无线连接、开启无线调试。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

cmd="${1:-devices}"
shift || true

case "$cmd" in
  devices)
    "$ADB" start-server >/dev/null
    "$ADB" devices -l
    ;;
  connect)
    target="${1:?用法: device.sh connect <ip>:5555}"
    "$ADB" connect "$target"
    "$ADB" devices -l
    ;;
  tcpip)
    serial="${1:?用法: device.sh tcpip <serial>}"
    "$ADB" -s "$serial" tcpip 5555
    echo "已开启无线调试；用 device.sh connect <手机IP>:5555 连接。"
    ;;
  *)
    die "用法: device.sh {devices|connect <ip:port>|tcpip <serial>}"
    ;;
esac
