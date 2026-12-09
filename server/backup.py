"""与原版 AiCode(Android) 备份格式同构的明文 tar.gz 备份。

文件结构与原版 BackupManagerImpl 导出完全一致：
  aicode-backup-<时间戳>.tar.gz
   ├── metadata.json           # BackupMetadata（providers/mcp/权限/主题…）
   ├── chatSessions.jsonl       # ChatSessionDto 每行一个 JSON
   ├── messages.jsonl           # AgentMessageDto 每行一个 JSON
   ├── todoItems.jsonl          # TodoItemDto 每行一个 JSON
   └── workspaces/<name>/…      # 工作区文件（可选）

字段命名与原版 kotlinx.serialization DTO 一一对应，明文导出可直接被原版导入。
"""
import gzip
import io
import json
import os
import shutil
import tarfile
import time
from pathlib import Path

import store

# 原版 tar 内固定文件名（BackupManagerImpl.FILE_*）
F_METADATA = "metadata.json"
F_SESSIONS = "chatSessions.jsonl"
F_MESSAGES = "messages.jsonl"
F_TODOS = "todoItems.jsonl"
F_WORKSPACE_PREFIX = "workspaces/"

# 模式映射：mac 小写 -> 原版大写
MODE_MAP = {"build": "BUILD", "plan": "PLAN", "auto": "AUTO", "BUILD": "BUILD", "PLAN": "PLAN", "AUTO": "AUTO"}

PROTOCOL_MAP = {"openai": "openai", "anthropic": "anthropic", "gemini": "gemini"}


def _now_ms():
    return int(time.time() * 1000)


# ---------------------------------------------------------------- 导出

def _provider_dto(p: dict) -> dict:
    """原版 ProviderDto；models 为逗号分隔的 model id 串。"""
    models = p.get("models") or []
    model_ids = ",".join(m.get("id", "") for m in models if isinstance(m, dict)) if isinstance(models, list) else (models or "")
    keys = p.get("keys") or []
    default = models[0].get("id", "") if models else (p.get("defaultModel") or "")
    return {
        "id": p.get("id", ""),
        "name": p.get("name", ""),
        "type": PROTOCOL_MAP.get(p.get("protocol", "openai"), "openai"),
        "apiKey": keys[0] if keys else "",
        "baseUrl": p.get("baseUrl", ""),
        "defaultModel": default,
        "models": model_ids,
        "selectedModel": p.get("model") or default,
        "isEnabled": True,
    }


def _session_dto(s: dict) -> dict:
    return {
        "id": s.get("id", ""),
        "title": s.get("title") or "新会话",
        "createdAt": s.get("createdAt", _now_ms()),
        "updatedAt": s.get("updatedAt", _now_ms()),
        "workspacePath": s.get("workspace") or "",
        "mode": MODE_MAP.get(str(s.get("mode", "build")).lower(), "BUILD"),
        "reasoningEffort": s.get("reasoningEffort", "MEDIUM"),
        "fastMode": bool(s.get("fastMode", False)),
        "providerId": s.get("providerId"),
        "model": s.get("model"),
        "isPinned": bool(s.get("pinned", False)),
    }


def _message_dto(session_id: str, m: dict, idx: int) -> dict:
    """原版 AgentMessageDto：把工具调用 JSON 序列化进 *_Json 字段。"""
    role = m.get("role", "")
    ts = m.get("ts") or (m.get("timestamp") or _now_ms())
    tool_calls = m.get("tool_calls") or []
    tc = tool_calls[0] if tool_calls else m
    return {
        "id": m.get("id") or "%s-%d" % (session_id, idx),
        "sessionId": session_id,
        "role": role,
        "content": m.get("content") or "",
        "timestamp": ts,
        "toolCallsJson": json.dumps(tool_calls, ensure_ascii=False) if tool_calls else None,
        "toolCallId": m.get("tool_call_id") or (tc.get("id") if tool_calls else None),
        "toolName": m.get("name") or (tc.get("name") if tool_calls else None),
        "toolArgs": (tc.get("arguments") if tool_calls else None),
        "isError": bool(m.get("isError", False)),
        "reasoning": m.get("reasoning"),
    }


def _todo_dto(session_id: str, t: dict, idx: int) -> dict:
    return {
        "id": t.get("id") or "%s-t%d" % (session_id, idx),
        "sessionId": session_id,
        "subject": t.get("subject", ""),
        "description": t.get("description", ""),
        "status": t.get("status", "PENDING"),
        "priority": t.get("priority", 0),
        "order": t.get("order", idx),
        "createdAt": t.get("createdAt", _now_ms()),
        "updatedAt": t.get("updatedAt", _now_ms()),
    }


def _metadata_dto(cfg: dict, workspaces_meta: list) -> dict:
    providers = []
    for p in cfg.get("providers") or []:
        try:
            providers.append(_provider_dto(p))
        except Exception:
            continue
    mcp = []
    for name, conf in (cfg.get("mcpServers") or {}).items():
        try:
            mcp.append({
                "name": name,
                "url": conf.get("url"),
                "headers": conf.get("headers") or {},
                "command": conf.get("command"),
                "args": conf.get("args") or [],
                "env": conf.get("env") or {},
                "enabled": bool(conf.get("enabled", True)),
            })
        except Exception:
            continue
    perm = cfg.get("permissions") or {}
    rules = [{"toolName": k.title(), "pattern": "*",
              "decision": "ALLOW" if v == "allow" else ("ASK" if v == "ask" else "DENY")}
             for k, v in perm.items()]
    return {
        "schemaVersion": 67,
        "appVersion": "1.0.0",
        "createdAt": _now_ms(),
        "providers": providers,
        "remoteConnections": [],
        "remoteMounts": [],
        "mcpServers": mcp,
        "globalPermissionRules": rules,
        "themeMode": "dark" if cfg.get("theme") != "light" else "light",
        "themePresetId": "default",
        "dynamicColorEnabled": False,
        "keepaliveEnabled": False,
        "liveNotificationEnabled": False,
        "screenOnEnabled": False,
        "agentSoundEnabled": False,
        "approvalNotificationEnabled": False,
        "autoRemoveStaleModels": True,
        "startupSessionMode": "RECENT_SESSION",
        "firstByteTimeoutSec": cfg.get("firstByteTimeoutSec", 300),
        "streamIdleTimeoutSec": cfg.get("streamIdleTimeoutSec", 300),
        "maxNetworkRetries": cfg.get("maxNetworkRetries", 6),
        "enterToSend": bool(cfg.get("enterToSend", False)),
        "compactionThresholdPercent": cfg.get("contextLimit", 128000),
        "sendFileMaxSizeMb": 100,
        "deleteExternalWorkspaceSessions": False,
        "logLevel": "Info",
        "visionProviderId": "",
        "visionModel": "",
        "compactionProviderId": "",
        "compactionModel": "",
        "syncSettings": None,
        "workspaces": workspaces_meta,
        "includesAppSettings": True,
    }


def _write_mem(tar: tarfile.TarFile, name: str, data: bytes):
    """写入 tar 内存条目（非零尺寸需要 fileobj）。"""
    info = tarfile.TarInfo(name)
    info.size = len(data)
    info.mtime = time.time()
    tar.addfile(info, io.BytesIO(data))


def _jsonl_bytes(rows: list) -> bytes:
    buf = io.StringIO()
    for r in rows:
        buf.write(json.dumps(r, ensure_ascii=False))
        buf.write("\n")
    return buf.getvalue().encode("utf-8")


_IGNORE_PARTS = {".git", "node_modules", "build", "dist", "__pycache__", ".venv", "Library", ".cache"}
_MAX_WORKSPACE_FILES = 2000
_MAX_WORKSPACE_BYTES = 200 * 1024 * 1024


def _valid_workspace(base: Path) -> bool:
    """跳过家目录/过大的根节点，防止整机备份。"""
    if not base.is_dir():
        return False
    if base.resolve() == Path.home().resolve():
        return False
    return True


def _collect_workspace_files(base: Path):
    """收集工作区可备份文件，限制数量与总字节。返回 (files, total_bytes)。"""
    files, total = [], 0
    for f in base.rglob("*"):
        if len(files) >= _MAX_WORKSPACE_FILES:
            break
        if not f.is_file():
            continue
        parts = f.relative_to(base).parts
        if any(p in _IGNORE_PARTS for p in parts):
            continue
        try:
            sz = f.stat().st_size
        except Exception:
            continue
        if total + sz > _MAX_WORKSPACE_BYTES:
            continue
        files.append((parts, sz))
        total += sz
    return files, total


def export_targz(cfg: dict, out_path: Path, include_workspace: bool = True):
    """导出与原版同构的明文 tar.gz。"""
    sessions = store.list_sessions()
    workspaces_meta = []
    workspace_roots = {}

    if include_workspace:
        root = cfg.get("workspace") or str(Path.home())
        base = Path(root)
        if _valid_workspace(base):
            files, _ = _collect_workspace_files(base)
            if files:
                workspaces_meta.append({"name": base.name, "fileCount": len(files)})
                workspace_roots[base.name] = (base, files)

    metadata = _metadata_dto(cfg, workspaces_meta)

    with gzip.open(str(out_path), "wb") as gz:
        with tarfile.open(fileobj=gz, mode="w") as tar:
            _write_mem(tar, F_METADATA, json.dumps(metadata, ensure_ascii=False).encode("utf-8"))

            ses_rows, msg_rows, todo_rows = [], [], []
            for it in sessions:
                s = store.load_session(it["id"])
                ses_rows.append(_session_dto(s))
                for i, m in enumerate(s.get("messages") or []):
                    msg_rows.append(_message_dto(s["id"], m, i))
                for i, t in enumerate(s.get("todos") or []):
                    todo_rows.append(_todo_dto(s["id"], t, i))
            _write_mem(tar, F_SESSIONS, _jsonl_bytes(ses_rows))
            _write_mem(tar, F_MESSAGES, _jsonl_bytes(msg_rows))
            _write_mem(tar, F_TODOS, _jsonl_bytes(todo_rows))

            for name, (root, collected) in list(workspace_roots.items()):
                for parts, _sz in collected:
                    rel = F_WORKSPACE_PREFIX + name + "/" + "/".join(parts)
                    info = tarfile.TarInfo(rel)
                    info.size = _sz
                    info.mtime = time.time()
                    with open(root.joinpath(*parts), "rb") as fh:
                        tar.addfile(info, fh)
    return out_path


# ---------------------------------------------------------------- 导入

def _restore_provider(dto: dict) -> dict:
    model_ids = [x for x in (dto.get("models") or "").split(",") if x]
    return {
        "id": dto.get("id", ""),
        "name": dto.get("name", ""),
        "protocol": "openai" if dto.get("type") != "anthropic" and dto.get("type") != "gemini" else dto.get("type"),
        "baseUrl": dto.get("baseUrl", ""),
        "keys": [dto["apiKey"]] if dto.get("apiKey") else [],
        "models": [{"id": m, "name": m, "input": 0, "output": 0} for m in model_ids],
    }


def _restore_message(dto: dict) -> dict:
    m = {
        "role": dto.get("role", ""),
        "content": dto.get("content") or "",
        "ts": dto.get("timestamp", _now_ms()),
    }
    if dto.get("reasoning"):
        m["reasoning"] = dto["reasoning"]
    if dto.get("toolCallsJson"):
        try:
            m["tool_calls"] = json.loads(dto["toolCallsJson"])
        except Exception:
            m["tool_calls"] = []
    if dto.get("toolCallId"):
        m["tool_call_id"] = dto["toolCallId"]
        m["name"] = dto.get("toolName") or ""
    elif dto.get("role") == "tool":
        m["tool_call_id"] = dto.get("toolCallId") or ""
        m["name"] = dto.get("toolName") or ""
    m["isError"] = bool(dto.get("isError", False))
    return m


def _read_jsonl(fileobj) -> list:
    rows = []
    data = fileobj.read()
    if isinstance(data, bytes):
        data = data.decode("utf-8", errors="replace")
    for line in data.splitlines():
        line = line.strip()
        if line:
            try:
                rows.append(json.loads(line))
            except Exception:
                continue
    return rows


_MAX_IMPORT_FILES = 5000
_MAX_IMPORT_BYTES = 500 * 1024 * 1024


def _extract_workspaces(tar, members, root: Path):
    """把 workspaces/<name>/… 安全解到 root/<name>/…；返回写入文件数。"""
    root = root.resolve()
    root.mkdir(parents=True, exist_ok=True)
    count = 0
    total = 0
    for member in members:
        rel = member.name[len(F_WORKSPACE_PREFIX):]
        parts = rel.split("/")
        if not rel or rel.startswith("/") or any(p in ("", ".", "..") for p in parts):
            continue
        dest = root.joinpath(*parts)
        try:
            dest.resolve().relative_to(root)
        except ValueError:
            continue
        if count >= _MAX_IMPORT_FILES or total + member.size > _MAX_IMPORT_BYTES:
            break
        src = tar.extractfile(member)
        if src is None:
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        with open(dest, "wb") as fh:
            shutil.copyfileobj(src, fh)
        os.chmod(dest, 0o755 if member.mode & 0o111 else 0o644)
        count += 1
        total += member.size
    return count


def import_targz(path: Path, cfg: dict, workspace_root=None) -> dict:
    """导入原版/同构明文 tar.gz，合并式恢复。返回统计。

    workspace_root 不为 None 时，把 workspaces/<name>/… 解到该目录，并把对应
    会话的 workspace 改写成新路径；否则只恢复配置、会话与消息。
    """
    stats = {"sessions": 0, "messages": 0, "todos": 0, "providers": 0, "mcp": 0,
             "workspaceFiles": 0}
    cfg = dict(cfg)
    ws_root = None
    ws_members = []
    ws_names = set()

    with gzip.open(str(path), "rb") as gz:
        with tarfile.open(fileobj=gz, mode="r") as tar:
            metadata = None
            session_dtos, message_dtos, todo_dtos = [], [], []
            members = tar.getmembers()
            if workspace_root is not None:
                ws_root = Path(workspace_root).expanduser().resolve()
                ws_members = [m for m in members if m.isfile()
                              and m.name.startswith(F_WORKSPACE_PREFIX)]
                for m in ws_members:
                    parts = m.name.split("/")
                    if len(parts) > 2 and parts[1]:
                        ws_names.add(parts[1])
            for member in members:
                if not member.isfile():
                    continue
                f = tar.extractfile(member)
                if member.name == F_METADATA:
                    try:
                        metadata = json.loads(f.read().decode("utf-8"))
                    except Exception:
                        metadata = None
                elif member.name == F_SESSIONS:
                    session_dtos = _read_jsonl(f)
                elif member.name == F_MESSAGES:
                    message_dtos = _read_jsonl(f)
                elif member.name == F_TODOS:
                    todo_dtos = _read_jsonl(f)

            # 供应商
            if metadata and metadata.get("providers"):
                existing = {p.get("id") for p in cfg.get("providers") or []}
                for dto in metadata["providers"]:
                    if dto.get("id") in existing:
                        continue
                    cfg["providers"].append(_restore_provider(dto))
                    stats["providers"] += 1

            # MCP
            if metadata and metadata.get("mcpServers"):
                for srv in metadata["mcpServers"]:
                    cfg.setdefault("mcpServers", {})[srv.get("name", "")] = {
                        "url": srv.get("url"), "command": srv.get("command"),
                        "args": srv.get("args") or [], "env": srv.get("env") or {},
                        "headers": srv.get("headers") or {}, "enabled": bool(srv.get("enabled", True)),
                    }
                    stats["mcp"] += 1

            # 主题
            if metadata and metadata.get("themeMode"):
                cfg["theme"] = "dark" if metadata.get("themeMode") == "dark" else "light"

            # 会话与消息
            msg_by_session = {}
            for mdto in message_dtos:
                msg_by_session.setdefault(mdto.get("sessionId"), []).append(_restore_message(mdto))
            msg_meta = {}
            for mdto in message_dtos:
                msg_meta.setdefault(mdto.get("sessionId"), []).append(mdto)

            for sdto in session_dtos:
                sid = sdto.get("id")
                if not sid:
                    continue
                try:
                    existing = store.load_session(sid)
                except Exception:
                    existing = None
                msgs = msg_by_session.get(sid) or []
                # 按原版原始顺序排序（由 dtos 的顺序决定）
                order = {m.get("toolCallId"): i for i, m in enumerate(msg_meta.get(sid, []))}

                topics = []
                for i, mdto in enumerate(msg_meta.get(sid, [])):
                    topics.append(mdto)

                todos = []
                for tdto in todo_dtos:
                    if tdto.get("sessionId") == sid:
                        todos.append({
                            "id": tdto.get("id"), "subject": tdto.get("subject", ""),
                            "description": tdto.get("description", ""),
                            "status": tdto.get("status", "PENDING"),
                            "priority": tdto.get("priority", 0),
                        })
                if existing:
                    merged = existing
                    merged["messages"] = msgs
                    merged["todos"] = todos
                else:
                    merged = {
                        "id": sid,
                        "title": sdto.get("title") or "导入会话",
                        "createdAt": sdto.get("createdAt", _now_ms()),
                        "updatedAt": sdto.get("updatedAt", _now_ms()),
                        "workspace": sdto.get("workspacePath") or cfg.get("workspace") or "",
                        "messages": msgs,
                        "todos": todos,
                        "checkpoints": [],
                        "mode": str(sdto.get("mode", "BUILD")).lower(),
                    }
                ws_name = Path(str(sdto.get("workspacePath") or "")).name
                if ws_root is not None and ws_name in ws_names:
                    merged["workspace"] = str(ws_root / ws_name)
                store.save_session(merged)
                stats["sessions"] += 1
                stats["messages"] += len(msgs)
                stats["todos"] += len(todos)

            if ws_root is not None:
                stats["workspaceFiles"] = _extract_workspaces(tar, ws_members, ws_root)

    store.save_config(cfg)
    return stats