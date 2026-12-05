#!/usr/bin/env bash
# 打开原生 AiCode App。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/app"
[ -d "$APP" ] || { echo "缺少 app 链接：$APP" >&2; exit 1; }
open "$APP"
echo "已打开 AiCode App"
