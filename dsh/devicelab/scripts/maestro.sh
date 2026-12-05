#!/usr/bin/env bash
# 可选：用 Maestro 对当前设备跑 UI 测试。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
flow="${1:-smoke.yaml}"
app_id="${APP_ID:-}"

command -v maestro >/dev/null 2>&1 || {
  echo "未安装 Maestro：curl -Ls https://get.maestro.mobile.dev | bash" >&2
  exit 1
}
[ -n "$app_id" ] || {
  echo "用法: APP_ID=<package> maestro.sh [flow.yaml]" >&2
  exit 2
}
[ -f "$ROOT/flows/$flow" ] || {
  echo "找不到 flow：$ROOT/flows/$flow" >&2
  exit 2
}

mkdir -p "$ROOT/artifacts"
exec maestro test -e APP_ID="$app_id" --test-output-dir "$ROOT/artifacts" "$ROOT/flows/$flow"
