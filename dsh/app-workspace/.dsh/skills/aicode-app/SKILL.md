---
name: aicode-app
description: 操作原生 AiCode App 工作区：启动 App/后端、检查数据、导出与导入备份。
whenToUse: 当需要打开 AiCode App、运行其后端、查看会话/项目数据，或备份与恢复 App 数据时。
---

# AiCode App 工作区

这个工作区把 macOS 原生 AiCode App 当作一个项目来维护，不复制数据。

## 布局

| 路径 | 含义 |
|---|---|
| `app` | 指向已构建的 `AiCode.app` |
| `src` | 指向源码仓库 `AiCodeMac` |
| `data` | 指向 `~/Library/Application Support/AiCodeMac` |
| `bin/` | 启动、检查、备份脚本 |

## 常用命令

```bash
bin/doctor.sh                 # App/源码/数据/后端状态
bin/start-app.sh              # 打开 App
bin/start-server.sh           # 后端 8765，供浏览器或 DSH Browser 使用
bin/export-backup.sh [out]    # 导出 tar.gz 到 Downloads
bin/import-backup.sh <tar.gz> # 导入原版备份（先退出 App）
```

## 数据

- 会话：`data/sessions/*.json`
- 项目：`data/projects/<name>`
- 配置：`data/config.json`（含密钥，权限应为 600）
- 当前：259 条会话，主工作区 `projects/HP`

## 规则

- 不要直接编辑 `data/sessions` 或删除 `data/projects`；改动前先 `export-backup.sh`。
- 修改 App 源码去 `src/`（AiCodeMac 仓库），不要在此工作区复制源码。
- 导入备份会合并会话；运行中的 App 可能缓存配置，先退出再导入。
- 后端默认 8765；App 自己启动的后端使用随机端口，二者不要同时写同一数据目录。
