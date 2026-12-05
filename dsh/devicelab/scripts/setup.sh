#!/usr/bin/env bash
# 安装 emulator + arm64 系统镜像，并创建 AVD（约 2GB 下载）。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

resolve_java || die "需要 JDK 17：brew install openjdk@17"
export PATH="$JAVA_HOME/bin:$PATH"
bootstrap_sdk

IMAGE="${AICODE_IMAGE:-system-images;android-35;google_apis;arm64-v8a}"

if [ "${1:-}" != "--yes" ]; then
  echo "将安装：platform-tools、emulator、$IMAGE"
  echo "下载约 2GB，安装到 $SDK"
  read -r -p "继续？[y/N] " answer
  case "$answer" in [yY]*) ;; *) echo "已取消"; exit 1 ;; esac
fi

info "接受 SDK licenses"
yes | "$SDKMANAGER" --licenses >/dev/null 2>&1 || true

info "安装 SDK 组件（首次较慢）"
"$SDKMANAGER" --install "platform-tools" "emulator" "$IMAGE"

if "$AVDMANAGER" list avd 2>/dev/null | grep -q "Name: $AVD_NAME"; then
  info "AVD 已存在：$AVD_NAME"
else
  info "创建 AVD：$AVD_NAME"
  echo no | "$AVDMANAGER" create avd -n "$AVD_NAME" -k "$IMAGE"
fi

echo
echo "完成。启动："
echo "  scripts/emulator.sh start            # 窗口"
echo "  scripts/emulator.sh start --headless # 无窗口"
