#!/usr/bin/env bash
# 导出会话/配置/工作区为原版同构 tar.gz。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$HOME/Downloads/aicode-backup-$(date +%Y%m%d-%H%M%S).tar.gz}"
AICODE_DATA="$ROOT/data" python3 - "$ROOT/src/server" "$OUT" <<'PY'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import backup
import store

out = Path(sys.argv[2]).expanduser()
out.parent.mkdir(parents=True, exist_ok=True)
backup.export_targz(store.load_config(), out)
print(out)
PY
