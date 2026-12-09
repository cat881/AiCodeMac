# devicelab — 宿主 Android 模拟器 / 真机

不依赖 Docker。模拟器直接跑在 macOS 上（arm64 镜像 + Hypervisor.framework），
adb 负责安装与调试，scrcpy 提供实时画面，Maestro 可选做 UI 测试。

## 为什么没有容器

- `platform-tools`（adb）只是客户端，不能执行 APK；
- Maestro 只是 UI 驱动，必须有模拟器或真机；
- Apple Silicon 的 Linux 容器没有 KVM，`docker-android` / `redroid` 都跑不了模拟器。

所以容器无法替代 Android 运行时，只会额外占 1–2GB。这里直接用宿主模拟器。

## 组成与体积

| 组件 | 用途 | 约占用 |
|---|---|---|
| JDK 17 | sdkmanager / Gradle / Maestro | 200 MB（本机已装 openjdk@17） |
| Android Emulator | 运行 APK | 300 MB |
| `android-35;google_apis;arm64-v8a` | 系统镜像 | 1.5 GB |
| platform-tools | adb / fastboot | 20 MB |
| scrcpy（可选） | 实时画面与操作 | 已安装 4.1 |
| Maestro（可选） | UI 冒烟测试 | 100 MB + JRE |

不装 Maestro 也能安装、启动 APK 并截图；Maestro 只用于自动化断言。

## 快速开始

```bash
# 1. 安装 emulator + 镜像，创建 AVD（约 2GB，一次）
./scripts/setup.sh

# 2. 一条命令跑 APK：按需起模拟器 → 安装 → 启动 → 打开交互窗口
./scripts/run.sh path/to/app.apk com.example.app

# 3. 只截屏 / 只看画面
./scripts/screenshot.sh              # 截图到 artifacts/
./scripts/live.sh                    # scrcpy 实时窗口
```

## 命令

| 命令 | 说明 |
|---|---|
| `scripts/doctor.sh` | 检查 JDK/SDK/模拟器/设备/画面工具，只读 |
| `scripts/setup.sh [--yes]` | 安装 emulator + 系统镜像并建 AVD |
| `scripts/run.sh <apk> [包名] [Activity]` | 一条命令跑起来：按需起模拟器、安装、启动、开 scrcpy 窗口 |
| `scripts/run.sh status` / `stop [--all]` | 查看 / 关闭交互窗口（`--all` 连模拟器一起关） |
| `scripts/emulator.sh start [--headless]` | 启动并等待 `sys.boot_completed=1` |
| `scripts/emulator.sh stop` / `status` | 停止 / 查看 |
| `scripts/device.sh devices` | 列出 adb 设备 |
| `scripts/device.sh connect <ip>:5555` | 连接无线真机 |
| `scripts/device.sh tcpip <serial>` | 真机开启无线调试 |
| `scripts/install-apk.sh <apk> [包名] [Activity]` | 安装并启动；省略 Activity 自动解析 |
| `scripts/screenshot.sh [输出.png]` | 截屏 |
| `scripts/live.sh` | scrcpy 实时画面 |
| `APP_ID=<包名> scripts/maestro.sh [flow]` | 可选 UI 测试 |

## 画面从哪来

- 启动 `emulator.sh start` 不帶 `--headless` 时，模拟器自带窗口，直接可见；
- `--headless` 时用 `screenshot.sh` 取静态画面，或 `live.sh` 用 scrcpy 看实时画面；
- Maestro 的 `takeScreenshot` 也写 `AICODE_ARTIFACTS`（默认 `artifacts/`），但它不提供实时流。

## 已验证（2026-12-05，Apple M1）

- emulator 37.3.10 + `android-35;google_apis;arm64-v8a` 在宿主启动成功；
- AiCode `aicode-arm64-v1.13.0.apk` 安装并启动到欢迎页；
- `screenshot.sh` 输出 1080×1920 PNG（见 `artifacts/`）；
- 实测占用：`.sdk` 约 5.2GB（system image 3.8GB + emulator 1.2GB），AVD 约 1GB。

这是「能真正执行 APK」的最低成本方案；如果磁盘紧张，改用真机可只保留 adb + scrcpy，删除 `.sdk/` 与 `.avd/` 即可。

## 真机（最轻）

```bash
scripts/device.sh devices
scripts/device.sh tcpip <serial>          # 可选：无线
scripts/device.sh connect <ip>:5555
scripts/install-apk.sh app-debug.apk
scripts/live.sh
```

真机不需要下载镜像，`scrcpy` 几十 MB 即可有实时画面。

## 运行期目录

SDK、AVD、模拟器 HOME、日志与截图默认都在 devicelab 内（`.sdk/`、`.avd/`、`.tmp/`、`artifacts/`）。
要把它们放到别处（例如放进某个工作区，避免沙箱只允许写工作区），在 `devicelab/.runtime.env` 里写：

```sh
AICODE_SDK=/path/to/sdk
ANDROID_AVD_HOME=/path/to/avd
ANDROID_USER_HOME=/path/to/userhome
AICODE_HOME=/path/to/emulator-home      # 模拟器进程的 HOME/CFFIXED_USER_HOME
AICODE_TMPDIR=/path/to/tmp
AICODE_STATE=/path/to/state             # emulator.log、*.pid、scrcpy.log
AICODE_ARTIFACTS=/path/to/artifacts     # screenshot.sh 默认输出
```

`.runtime.env` 不入库（已在 `.gitignore`），脚本里不写死路径；换机器只改这一处。
本机指向 `~/dsh-workspace/AiCodeApp/android/*`，入口是该工作区的 `bin/aistudy.sh`。

## 沙箱与路径

- 默认优先 `AICODE_SDK` / `.runtime.env` 指定的 SDK；否则用带 emulator 的那个 SDK（用户 SDK 常只有 platform-tools，此时回落到 devicelab 的 `.sdk/`）。
- 可用 `AICODE_SDK=/path/to/sdk`、`AICODE_AVD=名称`、`AICODE_IMAGE=镜像` 覆盖。
- `~` 不可写时 AVD 落到 `.avd/`；若某个 AVD 只存在于 `.avd/`，会自动改用它，不遮蔽用户自己的 AVD。

## 已知问题

- **沙箱内 scrcpy 没有窗口**：在 DSH 沙箱里跑 `run.sh` 时，scrcpy 能连上设备、日志里有 `Device: ...`，但建不出窗口（`CGWindowListCopyWindowInfo` 里查不到），进程会静默挂住。改在宿主 Terminal 运行 `run.sh`，或以 full access 跑；脚本本身不需要改。
- **HV_DENIED**：模拟器在 DSH 沙箱内可能被拒绝 Hypervisor。改在宿主 Terminal 运行同一命令，或用 `launchctl` 启动；不要反复重试。
- 首次启动慢、镜像大属正常；后续启动会复用 AVD。
- 多个设备时给 adb 加 `-s <serial>` 或设置 `ANDROID_SERIAL`。
- 模拟器不是真机：触控、传感器、厂商 ROM 差异仍需真机验证。

## 清理

```bash
scripts/emulator.sh stop
rm -rf .sdk .avd .android-home artifacts
```
