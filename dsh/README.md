# AiCode — DSH 模式

把 AiCode 的编程 Agent 体验内化为 DeepSeek Harness 的一个 Agent preset（模式），面向 **macOS 上的 Android 开发**。
身份、沟通、编码纪律与安全边界改写自开源项目 [jieapi/AiCode](https://github.com/jieapi/AiCode) 的提示词；模式本身只声明 DSH 插件，不引入独立进程。

## 包含什么

| 部分 | 作用 |
|---|---|
| `cordis.patch.yml` | 声明 preset `aicode`（模式列表显示为 **AiCode**） |
| persona | 中文优先、Android 优先的 Agent 身份与工作方式 |
| 工具 | bash、文件读写/搜索、后台任务、todo、web、终端（PTY）、子代理、plan mode、上下文压缩 |
| `skills/android-dev` | JDK/SDK 定位、Gradle 构建、adb 安装启动、logcat 排查、模拟器 |
| `skills/android-device` | 宿主模拟器/真机运行 APK、截图、实时画面与 Maestro 测试 |
| `devicelab/` | 宿主 arm64 模拟器 + adb + scrcpy + 可选 Maestro，无 Docker |

PLAN / BUILD / AUTO 的语义映射到 DSH 自身能力：

- **PLAN**：DSH plan mode（`/plan`，经 `exit_plan_mode` 审批）。
- **BUILD**：写操作按会话审批策略逐次确认。
- **AUTO**：放宽审批策略时自动执行，但仍保留删除/发布等操作的确认边界。

Preset 不自行提权，也不绕过 DSH 的 sandbox 与审批。

## 安装

要求 DSH Web profile（或任意支持 `plugin_manager` 的 profile），并具备 Full access 或审批。

```
plugin_manager(action="install_bundle", target="/Users/xusir/dsh-workspace/AiCodeMac/dsh")
```

安装后新建会话，在模式列表选择 **AiCode**。已存在的会话保持原组合，不会热切换。

卸载：

```
plugin_manager(action="remove_bundle", target="@local/dsh-aicode-preset")
```

## 使用

1. 设置工作区为 Android 项目根目录（含 `settings.gradle.kts`）。
2. 需要规划时输入 `/plan`；审批通过后开始实施。
3. 构建/调试直接让 Agent 按 `android-dev` 技能执行。
4. 需要运行 APK 或看画面时，按 `android-device` 技能执行 `devicelab/scripts/` 下的 setup/emulator/install-apk/screenshot。

## 已知边界

- 模式只提供提示词、工具与技能，不复制 AiCode 的原生 UI；界面由 DSH Web 客户端提供。
- MCP 由 DSH 的 MCP 设置在 Host 层配置，不在此 preset 内。
- 不引入 Docker：adb 与 Maestro 都不能单独执行 APK，必须有模拟器或真机；模拟器镜像约 2GB，见 `devicelab/README.md`。
- 技能目录通过 `baseUrl` 相对解析；若把本目录移出仓库后重新安装，需保证 `skills/` 随包存在。
