#!/usr/bin/env bash
# 一条命令把 APK 跑起来：必要时启动模拟器 → 安装 → 启动 → 打开可交互窗口。
#
# 用法:
#   run.sh <apk> [包名] [Activity] [--no-window] [--windowed]
#   run.sh stop [--all]          # 关窗口；--all 连模拟器一起关
#   run.sh status                # 设备、窗口、模拟器状态
#
# --no-window   只装和启动，不开 scrcpy 窗口（适合脚本/CI）
# --windowed    没有设备时用带窗口的模拟器启动（默认无窗口 + scrcpy）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

SCRCPY_LOG="$STATE/scrcpy.log"
SCRCPY_PID="$STATE/scrcpy.pid"
# 模拟器里的音频转发在部分镜像上不可用，默认关掉，需要时用 SCRCPY_ARGS 覆盖
SCRCPY_ARGS="${SCRCPY_ARGS:---no-audio --window-title Android}"

device_online() {
  "$ADB" devices 2>/dev/null | awk 'NR>1 && $2=="device"{f=1} END{exit !f}'
}

current_serial() {
  "$ADB" devices 2>/dev/null | awk 'NR>1 && $2=="device"{print $1; exit}'
}

scrcpy_running() {
  [ -f "$SCRCPY_PID" ] && kill -0 "$(cat "$SCRCPY_PID")" 2>/dev/null
}

cmd="${1:-}"
case "$cmd" in
  stop)
    if scrcpy_running; then
      kill "$(cat "$SCRCPY_PID")" 2>/dev/null || true
      info "已关闭交互窗口"
    else
      info "交互窗口未在运行"
    fi
    rm -f "$SCRCPY_PID"
    if [ "${2:-}" = "--all" ]; then
      "$ROOT/scripts/emulator.sh" stop
    fi
    exit 0
    ;;
  status)
    "$ADB" start-server >/dev/null 2>&1 || true
    if device_online; then
      info "设备：$(current_serial)"
    else
      info "设备：无"
    fi
    if scrcpy_running; then
      info "交互窗口：运行中（PID $(cat "$SCRCPY_PID")）"
    else
      info "交互窗口：未运行"
    fi
    exit 0
    ;;
  ""|-h|--help)
    sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
esac

apk="" pkg="" activity="" window=1 windowed_emu=0
for a in "$@"; do
  case "$a" in
    --no-window) window=0 ;;
    --windowed) windowed_emu=1 ;;
    -*) die "未知参数：$a" ;;
    *)
      if [ -z "$apk" ]; then apk="$a"
      elif [ -z "$pkg" ]; then pkg="$a"
      elif [ -z "$activity" ]; then activity="$a"
      else die "参数过多：$a"
      fi
      ;;
  esac
done
[ -n "$apk" ] || die "用法：run.sh <apk> [包名] [Activity] [--no-window] [--windowed]"
[ -f "$apk" ] || die "找不到 APK：$apk"

if device_online; then
  info "复用在线设备：$(current_serial)"
else
  if [ "$windowed_emu" -eq 1 ]; then
    "$ROOT/scripts/emulator.sh" start
  else
    "$ROOT/scripts/emulator.sh" start --headless
  fi
fi

"$ROOT/scripts/install-apk.sh" "$apk" "$pkg" "$activity"

if [ "$window" -eq 0 ]; then
  info "已启动（未开窗口；需要时执行 scripts/live.sh）"
  exit 0
fi

command -v scrcpy >/dev/null 2>&1 || die "未安装 scrcpy：brew install scrcpy"
if scrcpy_running; then
  info "交互窗口已在运行（PID $(cat "$SCRCPY_PID")）"
  exit 0
fi

# shellcheck disable=SC2086
nohup scrcpy $SCRCPY_ARGS >"$SCRCPY_LOG" 2>&1 </dev/null &
echo $! > "$SCRCPY_PID"
sleep 2
if ! scrcpy_running; then
  tail -20 "$SCRCPY_LOG" >&2 || true
  rm -f "$SCRCPY_PID"
  die "scrcpy 启动失败，日志：$SCRCPY_LOG"
fi
info "已打开交互窗口（PID $(cat "$SCRCPY_PID")，日志 ${SCRCPY_LOG}）"
info "关闭：scripts/run.sh stop；连同模拟器：scripts/run.sh stop --all"
