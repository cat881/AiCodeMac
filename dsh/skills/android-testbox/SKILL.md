---
name: android-testbox
description: 使用 testbox 容器对宿主 Android 模拟器或真机执行近实机 UI 测试（adb + Maestro），并给出 Apple Silicon 上的正确分工。
whenToUse: 当需要在设备端做 UI 冒烟测试、截图、复现界面问题，或搭建可复现的 Android 测试环境时。
---

# testbox：容器化近实机测试

## 架构（Apple Silicon 约束）

```
macOS 宿主                          Linux 容器 (linux/arm64)
┌──────────────────────┐           ┌──────────────────────────┐
│ Android Emulator     │  adb TCP  │ testbox                  │
│ (arm64, HVF)         │◄─────────►│  platform-tools + Maestro│
│ 或 USB/无线真机       │  5037     │  只做测试，不跑模拟器      │
└──────────────────────┘           └──────────────────────────┘
```

- 模拟器必须跑在宿主：Apple Silicon 的 Linux 容器没有 KVM，`docker-android` / `redroid` 在这类环境不可用。
- 容器通过 `host.docker.internal:5037` 连接宿主的 adb server；设备对容器透明。
- 容器只负责可复现的测试执行，适合 CI 与「几乎实机」（arm64 Google APIs 镜像或真机）。

## 前置

```bash
testbox/scripts/doctor.sh          # 检查宿主设备、adb、容器运行时
```

- 需要容器运行时（Docker Desktop / Colima / Podman machine）。没有时先安装并启动，例如：
  ```bash
  brew install colima docker
  colima start --cpu 2 --memory 4
  ```
- 宿主需要 Android SDK platform-tools；模拟器或已授权 USB 调试的真机。

## 设备准备

```bash
testbox/scripts/host-device.sh devices            # 列出宿主设备
testbox/scripts/host-device.sh share              # 让容器能连宿主 adb（0.0.0.0:5037）
testbox/scripts/host-device.sh emulator aicode_test   # 无窗口启动已有 AVD
testbox/scripts/host-device.sh connect 192.168.1.20:5555  # 无线真机
```

- 无线真机先执行 `adb tcpip 5555` 并在同一网段连接；首次需要 USB 授权。
- 模拟器启动后确认 `adb devices` 中状态为 `device`，而不是 `offline`。

## 运行测试

```bash
# 构建并安装 APK（宿主执行）
./gradlew :app:assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk

# 在容器内跑 Maestro 冒烟流
testbox/scripts/run.sh <package> flows/smoke.yaml
```

- `run.sh` 会先 `adb devices` 再执行 `maestro test`；`APP_ID` 通过环境变量传给 flow。
- 失败截图与日志写入 `testbox/artifacts/`（已挂载）。
- 自定义 flow 放在 `testbox/flows/*.yaml`，用 `appId: ${APP_ID}` 开头。

## 排查

| 现象 | 处理 |
|---|---|
| 容器内 `adb devices` 为空 | 宿主 `adb start-server`；确认 `extra_hosts` 与 5037 未被占用 |
| `HV_DENIED` / 模拟器起不来 | 改在宿主终端启动；不要放进容器 |
| Maestro 找不到设备 | 设置 `ANDROID_SERIAL=<serial>`，或只保留一个设备 |
| 镜像构建慢 | 首次拉取 JDK 与 platform-tools；之后复用 `aicode-testbox:1` |
| Apple Silicon 拉错架构 | 确认 `docker build --platform linux/arm64`，不要用 amd64 镜像 |

## 边界

- 容器不替代真机；触控、传感器、厂商 ROM 差异仍需真机验证。
- 容器不持有 Android 签名或 API Key；凭据只留在宿主。
- 若没有容器运行时，可先在宿主直接运行 Maestro，命令与容器内一致。
