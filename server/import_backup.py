#!/usr/bin/env python3
"""从 AiCode 原版备份（明文 tar.gz）恢复会话、配置与工作区。

用于把 Android 版 AiCode 的备份迁移到 AiCodeMac：原版 backup 导入只恢复
会话/供应商/MCP，不恢复 workspaces/，且会话里的 Android 路径在 macOS 上无效。
本脚本补齐这两点，可先写入暂存目录，再复制到应用数据目录。

用法：
  python3 server/import_backup.py BACKUP.tar.gz \
      --data /tmp/aicode-import/data \
      --projects /tmp/aicode-import/projects \
      --final-projects "$HOME/Library/Application Support/AiCodeMac/projects"
"""
import argparse
import json
import os
import shutil
import sys
import tarfile
from pathlib import Path

SERVER_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SERVER_DIR))

ANDROID_PROJECTS = "/data/user/0/com.aicode/files/projects/"


def _safe_rel(name: str) -> Path:
    rel = Path(name)
    if rel.is_absolute() or ".." in rel.parts:
        raise SystemExit("备份包含非法路径：%s" % name)
    return rel


def extract_workspaces(archive: Path, projects: Path) -> int:
    """把 workspaces/<name>/... 解到 projects/<name>/...，跳过链接与设备文件。"""
    count = 0
    with tarfile.open(archive, "r:gz") as tar:
        for member in tar:
            if not member.name.startswith("workspaces/"):
                continue
            rel = member.name[len("workspaces/"):]
            if not rel:
                continue
            dest = projects / _safe_rel(rel)
            if member.isdir():
                dest.mkdir(parents=True, exist_ok=True)
                continue
            if not member.isfile():
                continue
            src = tar.extractfile(member)
            dest.parent.mkdir(parents=True, exist_ok=True)
            with open(dest, "wb") as fh:
                shutil.copyfileobj(src, fh)
            os.chmod(dest, 0o755 if member.mode & 0o111 else 0o644)
            os.utime(dest, (member.mtime, member.mtime))
            count += 1
    return count


def rewrite_sessions(data: Path, final_projects: Path) -> int:
    """把会话里的 Android 工作区路径映射到 macOS 恢复目录。"""
    rewritten = 0
    for path in (data / "sessions").glob("*.json"):
        session = json.loads(path.read_text("utf-8"))
        workspace = session.get("workspace") or ""
        if workspace.startswith(ANDROID_PROJECTS):
            name = workspace[len(ANDROID_PROJECTS):].strip("/")
            session["workspace"] = str(final_projects / name)
            tmp = path.with_suffix(".tmp")
            tmp.write_text(json.dumps(session, ensure_ascii=False), "utf-8")
            tmp.replace(path)
            rewritten += 1
    return rewritten


def main() -> int:
    parser = argparse.ArgumentParser(description="导入 AiCode 原版备份并恢复工作区")
    parser.add_argument("archive", type=Path)
    parser.add_argument("--data", type=Path, required=True, help="会话/配置写入目录（可为暂存）")
    parser.add_argument("--projects", type=Path, required=True, help="workspaces 解压目录")
    parser.add_argument("--final-projects", type=Path,
                        help="会话中记录的工作区最终路径；默认同 --projects")
    args = parser.parse_args()

    archive = args.archive.expanduser().resolve()
    data = args.data.expanduser().resolve()
    projects = args.projects.expanduser().resolve()
    final_projects = (args.final_projects or args.projects).expanduser().resolve()
    if not archive.is_file():
        raise SystemExit("找不到备份：%s" % archive)
    data.mkdir(parents=True, exist_ok=True)
    projects.mkdir(parents=True, exist_ok=True)

    files = extract_workspaces(archive, projects)

    # store 在导入时读取 AICODE_DATA，必须在 import 之前设置。
    os.environ["AICODE_DATA"] = str(data)
    import backup  # noqa: E402
    import store  # noqa: E402

    stats = backup.import_targz(archive, store.load_config())
    rewritten = rewrite_sessions(data, final_projects)

    cfg = store.load_config()
    if (projects / "HP").is_dir():
        cfg["workspace"] = str(final_projects / "HP")
    if not (cfg.get("active") or {}).get("providerId"):
        for provider in cfg.get("providers") or []:
            if provider.get("keys"):
                models = provider.get("models") or [{}]
                cfg["active"] = {
                    "providerId": provider.get("id", ""),
                    "model": models[0].get("id", ""),
                }
                break
    store.save_config(cfg)
    os.chmod(store.CONFIG_FILE, 0o600)

    print(json.dumps({
        "workspaceFiles": files,
        "sessions": stats["sessions"],
        "messages": stats["messages"],
        "todos": stats["todos"],
        "providers": stats["providers"],
        "mcp": stats["mcp"],
        "rewrittenSessions": rewritten,
        "workspace": cfg.get("workspace", ""),
    }, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
