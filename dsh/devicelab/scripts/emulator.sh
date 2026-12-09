#!/usr/bin/env bash
# 启动/停止宿主模拟器，并等待系统启动完成。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

cmd="${1:-start}"
shift || true

case "$cmd" in
  start)
    [ -x "$EMULATOR" ] || die "未安装 emulator，先运行 scripts/setup.sh"
    "$EMULATOR" -list-avds 2>/dev/null | grep -qx "$AVD_NAME" \
      || die "AVD 不存在：${AVD_NAME}（运行 scripts/setup.sh 或设置 AICODE_AVD）"

    headless=0
    emu_args=()
    for a in "$@"; do
      case "$a" in
        --headless) headless=1 ;;
        *) emu_args+=("$a") ;;
      esac
    done
    no_window=""
    [ "$headless" -eq 1 ] && no_window="-no-window"

    log="$STATE/emulator.log"
    # 模拟器会写 ~/Library/Caches；沙箱内 home 不可写，改用工作区 home。
    emu_home="${AICODE_HOME:-$ROOT/.home}"
    mkdir -p "$emu_home/Library/Caches" "$emu_home/.android"
    info "启动 ${AVD_NAME}（日志：${log}）"
    HOME="$emu_home" CFFIXED_USER_HOME="$emu_home" \
      "$EMULATOR" -avd "$AVD_NAME" -no-snapshot -no-audio -no-boot-anim \
      -gpu swiftshader_indirect $no_window ${emu_args[@]+"${emu_args[@]}"} >"$log" 2>&1 &
    pid=$!
    echo "$pid" > "$STATE/emulator.pid"

    boot=""
    for _ in $(seq 1 150); do
      if ! kill -0 "$pid" 2>/dev/null; then
        echo "模拟器进程已退出，日志：" >&2
        tail -30 "$log" >&2
        exit 1
      fi
      boot="$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
      [ "$boot" = "1" ] && break
      sleep 2
    done
    if [ "$boot" != "1" ]; then
      echo "等待启动超时，日志：" >&2
      tail -30 "$log" >&2
      exit 1
    fi
    info "已启动：$("$ADB" devices | awk 'NR>1 && $2=="device"{print $1; exit}')"
    ;;
  stop)
    if "$ADB" devices 2>/dev/null | awk 'NR>1 && $2=="device"{found=1} END{exit !found}'; then
      "$ADB" emu kill >/dev/null 2>&1 || true
    fi
    if [ -f "$STATE/emulator.pid" ]; then
      kill "$(cat "$STATE/emulator.pid")" 2>/dev/null || true
      rm -f "$STATE/emulator.pid"
    fi
    info "已停止"
    ;;
  status)
    "$ADB" devices -l
    ;;
  *)
    die "用法: emulator.sh {start [--headless]|stop|status}"
    ;;
esac
