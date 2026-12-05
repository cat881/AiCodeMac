#!/usr/bin/env bash
# 导入原版 AiCode 备份（会写入 data/，建议先退出 App）。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCHIVE="${1:?用法: import-backup.sh <aicode-backup.tar.gz>}"
[ -f "$ARCHIVE" ] || { echo "找不到备份：$ARCHIVE" >&2; exit 1; }
echo "导入会合并/覆盖会话，建议先退出 App 并运行 bin/export-backup.sh 留底。" >&2
python3 "$ROOT/src/server/import_backup.py" "$ARCHIVE" \
  --data "$ROOT/data" \
  --projects "$ROOT/data/projects" \
  --final-projects "$ROOT/data/projects"
