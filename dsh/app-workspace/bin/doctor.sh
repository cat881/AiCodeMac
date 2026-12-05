#!/usr/bin/env bash
# 检查 App、源码、数据与后端状态；只读。
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
row() { printf '%-18s %s\n' "$1" "$2"; }

row "App bundle" "$([ -d "$ROOT/app" ] && echo OK || echo MISSING)"
row "源码" "$([ -f "$ROOT/src/server/main.py" ] && echo OK || echo MISSING)"
row "数据目录" "$([ -f "$ROOT/data/config.json" ] && echo OK || echo MISSING)"
if [ -f "$ROOT/data/config.json" ]; then
  python3 - "$ROOT/data" <<'PY'
import json, sys
from pathlib import Path
d = Path(sys.argv[1])
cfg = json.loads((d / "config.json").read_text())
print("  workspace       ", cfg.get("workspace", ""))
print("  active          ", cfg.get("active", {}))
print("  sessions        ", len(list((d / "sessions").glob("*.json"))))
print("  projects        ", len([p for p in (d / "projects").iterdir() if p.is_dir()]) if (d / "projects").is_dir() else 0)
PY
fi
if curl -fsS --max-time 2 http://127.0.0.1:8765/api/health >/tmp/aicode-app-health.json 2>/dev/null; then
  row "后端 8765" "$(cat /tmp/aicode-app-health.json)"
else
  row "后端 8765" "未运行（bin/start-server.sh）"
fi
