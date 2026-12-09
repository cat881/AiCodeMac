---
name: android-device
description: 在 macOS 宿主用 Android 模拟器或真机运行 APK、获取截图与实时画面，并用 devicelab 脚本完成安装调试与可选 Maestro 测试。
whenToUse: 当需要运行 APK、查看设备画面、做冒烟/UI 测试，或搭建近实机测试环境时。
---

# devicelab：宿主模拟器 / 真机

## 先澄清能力边界

- `adb`（platform-tools）只是客户端，不能执行 APK；
- Maestro 只是 UI 驱动，必须有模拟器或真机；
- Apple Silicon 的 Linux 容器没有 KVM，`docker-android` / `redroid` 都跑不了模拟器；
- 所以不要为「运行 APK」引入 Docker，直接用宿主模拟器或真机。

## 环境（一次性）

```bash
dsh/devicelab/scripts/doctor.sh
dsh/devicelab/scripts/setup.sh        # 安装 emulator + android-35 arm64 镜像，约 2GB
```

- 需要 JDK 17（`/opt/homebrew/opt/openjdk@17` 或 `/usr/libexec/java_home -v 17`）。
- 沙箱内 `~/Library/Android/sdk` 不可写时，脚本自动使用 `dsh/devicelab/.sdk`；也可在 `devicelab/.runtime.env` 里统一指定 SDK、AVD、HOME 与产物目录。
- 已有真机可跳过镜像下载。

## 启动与运行 APK

```bash
scripts/run.sh app-debug.apk <package> [Activity]   # 按需起模拟器 → 安装 → 启动 → 开窗口
scripts/run.sh status / stop [--all]                # 查看 / 关闭窗口（--all 连模拟器）

scripts/emulator.sh start              # 只起模拟器（窗口可见）
scripts/emulator.sh start --headless   # 无窗口，用截图/scrcpy
scripts/emulator.sh stop

scripts/install-apk.sh app-debug.apk <package> [Activity]
```

- 等待 `sys.boot_completed=1` 后才算就绪。
- 多设备时设置 `ANDROID_SERIAL`。

## 画面输出

| 方式 | 命令 | 说明 |
|---|---|---|
| 模拟器窗口 | `emulator.sh start` | 直接看到画面，可鼠标操作 |
| 截图 | `screenshot.sh [out.png]` | `adb exec-out screencap`，默认写 `AICODE_ARTIFACTS`（`artifacts/`） |
| 实时流 | `live.sh` | scrcpy 窗口，模拟器/真机都适用 |
| Maestro 截图 | `maestro.sh` | 测试产物写 `AICODE_ARTIFACTS`，非实时 |

## 可选 Maestro UI 测试

```bash
curl -Ls https://get.maestro.mobile.dev | bash
APP_ID=<package> scripts/maestro.sh smoke.yaml
```

- 仍需要已启动的设备；Maestro 只负责驱动与断言。
- flow 放在 `flows/`，以 `appId: ${APP_ID}` 开头。

## 真机（最轻）

```bash
scripts/device.sh devices
scripts/device.sh tcpip <serial>            # 无线
scripts/device.sh connect <ip>:5555
scripts/install-apk.sh app-debug.apk
scripts/live.sh
```

## 故障

| 现象 | 处理 |
|---|---|
| `HV_DENIED` | 模拟器被沙箱拒绝 Hypervisor；改在宿主 Terminal 运行，或 `launchctl` 启动，不要反复重试 |
| 启动超时 | 看 `$AICODE_STATE/emulator.log`（默认 `dsh/devicelab/emulator.log`）；首次冷启动较慢 |
| `adb devices` 为空 | `device.sh devices`；模拟器是否已启动；真机是否授权 USB 调试 |
| 截图全黑 | 无窗口模式需要 GPU 渲染完成；先等 `boot_completed`，再重试 |
| 多设备冲突 | `ANDROID_SERIAL=<serial>` 或 `adb -s` |

## 边界

- 模拟器不是真机：触控、传感器、厂商 ROM 差异仍需真机验证。
- SDK + 系统镜像 + AVD 约占 5–7GB；不测时用 `emulator.sh stop` 释放内存。
- 凭据与签名不写入 devicelab 目录。
