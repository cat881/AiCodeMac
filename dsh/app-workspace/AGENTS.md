# AiCode App 工作区规则

本目录是 macOS 原生 AiCode App 的运行/维护工作区，不是新的源码副本。

## 结构与事实

- `app` → `../AiCodeMac/build/AiCode.app`（已构建的 App）
- `src` → `../AiCodeMac`（源码仓库，改代码在这里）
- `data` → `~/Library/Application Support/AiCodeMac`（真实数据）
- 后端：`src/server/main.py`；App 壳：`src/mac/main.m`（Objective-C + WKWebView）

## 操作约定

- 启动/检查优先用 `bin/doctor.sh`、`bin/start-app.sh`、`bin/start-server.sh`。
- 修改 App 源码时在 `src/` 内操作，遵循该仓库的 `AGENTS.md` 与构建流程；不要在本工作区复制源码。
- `data/sessions` 与 `data/projects` 是用户数据：改动前先 `bin/export-backup.sh`。
- `data/config.json` 含凭据，不回显、不写入日志、不发给外部。
- 导入备份前先退出 App，避免运行中的后端覆盖配置。
- 不要删除 `data/` 或 `app` 链接；需要重置时先备份。

## 当前数据

- 259 条会话（258 条来自 Android 备份 + 1 条本地）
- 主工作区：`data/projects/HP`
- 供应商：DeepSeek（带 key）、其余默认项

## 常见任务

| 任务 | 做法 |
|---|---|
| 打开 App | `bin/start-app.sh` |
| 只开后端给浏览器 | `bin/start-server.sh` |
| 查看状态 | `bin/doctor.sh` |
| 导出备份 | `bin/export-backup.sh` |
| 导入原版备份 | `bin/import-backup.sh <tar.gz>`（先退出 App） |
| 重建 App | 在 `src/` 执行 `bash mac/build.sh` |
