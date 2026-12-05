#!/usr/bin/env bash
# 在 testbox 容器内对宿主设备执行 Maestro 测试。
# 用法: run.sh <package> [flow.yaml]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_ID="${1:-}"
FLOW="${2:-flows/smoke.yaml}"
if [ -z "$APP_ID" ]; then
  echo "用法: run.sh <package> [flow.yaml]" >&2
  exit 2
fi
if [ ! -f "$ROOT/$FLOW" ] && [ ! -f "$FLOW" ]; then
  echo "找不到 flow: $FLOW" >&2
  exit 2
fi

cd "$ROOT"
mkdir -p artifacts
FLOW_NAME="$(basename "$FLOW")"
exec docker compose run --rm \
  -e APP_ID="$APP_ID" \
  testbox bash -lc "adb devices && maestro test --test-output-dir /artifacts /flows/$FLOW_NAME"
