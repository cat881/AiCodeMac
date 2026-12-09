# AiCode App 工作区

本工作区是 macOS 原生 **AiCode App** 的运行与维护入口；它用符号链接指向已有的构建、源码和数据，不复制文件。

## 布局

| 路径 | 指向 |
|---|---|
| `app` | `../AiCodeMac/build/AiCode.app` |
| `src` | `../AiCodeMac`（源码仓库） |
| `data` | `~/Library/Application Support/AiCodeMac` |
| `bin/` | 启动、检查、备份脚本 |
| `.dsh/skills/aicode-app` | 该工作区的项目技能 |

## 快速开始

```bash
bin/doctor.sh          # 先看状态
bin/start-app.sh       # 打开 App
bin/start-server.sh    # 只启动后端（8765）
```

备份：

```bash
bin/export-backup.sh                       # 输出到 ~/Downloads
bin/import-backup.sh ~/Downloads/xxx.tar.gz  # 先退出 App
```

## 在 DSH 中使用

1. 在 DSH 左侧项目列表点 **+ / 添加工作区**
2. 选择 `~/dsh-workspace/AiCodeApp`
3. 新建会话后即可使用 `aicode-app` 技能

如果想让 App 界面与 DSH 同屏，可另行启用 DSH 的 Browser 侧栏，地址填 `http://127.0.0.1:8765`（先 `bin/start-server.sh`）。

## 注意

- `data/` 是真实应用数据：259 条会话、`projects/HP` 等；不要直接删除或手改。
- `src/` 是指向源码仓库的符号链接；改代码在 `src/` 中进行，不要在此工作区再复制一份。
- `data/config.json` 含 API Key，权限已设为 `600`；不要外发或回显。
- App 自己启动后端时使用随机端口；和 `bin/start-server.sh`（8765）不要同时写同一份数据。
