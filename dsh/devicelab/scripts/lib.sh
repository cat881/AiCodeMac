#!/usr/bin/env bash
# devicelab 公共解析：JDK、Android SDK、AVD 目录。
# 被其他脚本 source，不单独执行。

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# 可选的本机运行期配置（SDK/AVD/HOME/产物目录），不入库
if [ -f "$ROOT/.runtime.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$ROOT/.runtime.env"
  set +a
fi

# 模拟器会写 TMPDIR/running；沙箱下 ~/Library/Caches 不可写，统一落到工作区。
export TMPDIR="${AICODE_TMPDIR:-$ROOT/.tmp}"
mkdir -p "$TMPDIR"

# 日志、pid 等运行期状态，默认与 devicelab 同目录
STATE="${AICODE_STATE:-$ROOT}"
ARTIFACTS="${AICODE_ARTIFACTS:-$ROOT/artifacts}"
mkdir -p "$STATE" "$ARTIFACTS"

die() { echo "错误：$*" >&2; exit 1; }
info() { echo "==> $*"; }

resolve_java() {
  if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/java" ]; then
    return 0
  fi
  if /usr/libexec/java_home -v 17 >/dev/null 2>&1; then
    JAVA_HOME="$(/usr/libexec/java_home -v 17)"
    export JAVA_HOME
    return 0
  fi
  local cand
  for cand in /opt/homebrew/opt/openjdk@17 /usr/local/opt/openjdk@17 \
              "$HOME"/Library/Java/JavaVirtualMachines/*/Contents/Home; do
    if [ -x "$cand/bin/java" ]; then
      JAVA_HOME="$cand"
      export JAVA_HOME
      return 0
    fi
  done
  return 1
}

resolve_sdk() {
  local user_sdk="$HOME/Library/Android/sdk"
  if [ -n "${AICODE_SDK:-}" ]; then
    SDK="$AICODE_SDK"
  elif [ -x "$user_sdk/emulator/emulator" ]; then
    SDK="$user_sdk"
  elif [ -x "$ROOT/.sdk/emulator/emulator" ]; then
    # 用户 SDK 常只有 platform-tools；模拟器装在工作区自包含 SDK 里，优先用它
    SDK="$ROOT/.sdk"
  elif [ -d "$user_sdk" ] && [ -w "$user_sdk" ]; then
    SDK="$user_sdk"
  else
    # DSH 沙箱内用户 SDK 不可写：落到工作区自包含 SDK
    SDK="$ROOT/.sdk"
  fi
  export AICODE_SDK="$SDK"
  export ANDROID_HOME="$SDK"
  export ANDROID_SDK_ROOT="$SDK"
  ADB="$SDK/platform-tools/adb"
  EMULATOR="$SDK/emulator/emulator"
  SDKMANAGER="$SDK/cmdline-tools/latest/bin/sdkmanager"
  AVDMANAGER="$SDK/cmdline-tools/latest/bin/avdmanager"
  AVD_NAME="${AICODE_AVD:-aicode_test}"
}

# 自包含 SDK 缺少命令行工具时，从用户 SDK 复制基础组件（不复制模拟器/镜像）。
bootstrap_sdk() {
  [ -x "$SDKMANAGER" ] && return 0
  local src="${AICODE_SDK_SOURCE:-$HOME/Library/Android/sdk}"
  [ -x "$src/cmdline-tools/latest/bin/sdkmanager" ] \
    || die "找不到 sdkmanager：请安装 Android command-line tools，或设置 AICODE_SDK_SOURCE"
  info "初始化工作区 SDK：$SDK"
  mkdir -p "$SDK"
  cp -R "$src/cmdline-tools" "$SDK/"
  [ -d "$src/platform-tools" ] && cp -R "$src/platform-tools" "$SDK/"
  [ -d "$src/licenses" ] && cp -R "$src/licenses" "$SDK/"
}

# AVD 与 adb 用户目录：宿主机可写时默认用用户目录，沙箱或 AVD 在工作区时落到自包含目录。
setup_android_home() {
  if ! [ -w "$HOME" ]; then
    export ANDROID_USER_HOME="${ANDROID_USER_HOME:-$ROOT/.android-home}"
    export ANDROID_AVD_HOME="${ANDROID_AVD_HOME:-$ROOT/.avd}"
  fi
  # 只有工作区 AVD 里有这个实例时才切过去，避免遮蔽用户自己建的 AVD
  if [ -z "${ANDROID_AVD_HOME:-}" ] && [ -d "$ROOT/.avd/$AVD_NAME.avd" ] \
     && [ ! -d "$HOME/.android/avd/$AVD_NAME.avd" ]; then
    export ANDROID_AVD_HOME="$ROOT/.avd"
    export ANDROID_USER_HOME="${ANDROID_USER_HOME:-$ROOT/.android-home}"
  fi
  [ -n "${ANDROID_USER_HOME:-}" ] && mkdir -p "$ANDROID_USER_HOME"
  [ -n "${ANDROID_AVD_HOME:-}" ] && mkdir -p "$ANDROID_AVD_HOME"
}

resolve_java || true
resolve_sdk
setup_android_home
