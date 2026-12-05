#!/usr/bin/env bash
# 启动 App 的后端（默认 8765），供浏览器或 DSH Browser 侧栏使用。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/src/server/main.py" ] || { echo "缺少 src 链接，无法启动后端" >&2; exit 1; }
AICODE_DATA="$ROOT/data" exec python3 "$ROOT/src/server/main.py" --port "${AICODE_PORT:-8765}"
