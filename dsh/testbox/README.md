# testbox — 容器化近实机测试

在 Linux 容器里运行 **adb + Maestro**，设备（模拟器或真机）留在 macOS 宿主。
这是 Apple Silicon 上可用的分工：容器没有 KVM，不承担模拟器；它只提供可复现的测试执行环境。

## 快速开始

```bash
# 0. 检查环境（宿主 adb、设备、容器运行时）
./scripts/doctor.sh

# 1. 宿主准备设备（二选一）
./scripts/host-device.sh emulator aicode_test     # 已有 AVD
./scripts/host-device.sh connect 192.168.1.20:5555  # 无线真机

# 2. 宿主构建设备并让容器可访问 adb
./scripts/host-device.sh share                   # 监听 0.0.0.0:5037，容器才连得上
./gradlew :app:assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk

# 3. 容器内执行 Maestro
./scripts/run.sh com.example.app flows/smoke.yaml
```

首次运行会构建镜像（JDK 17 + Android platform-tools + Maestro），之后复用 `aicode-testbox:1`。

## 文件

| 路径 | 说明 |
|---|---|
| `Dockerfile` | linux/arm64 测试镜像；可用 `--build-arg CMDLINE_TOOLS_ZIP=...` 换 SDK 工具版本 |
| `compose.yaml` | 注入 `host.docker.internal:5037`，挂载 `flows/` 与 `artifacts/` |
| `flows/smoke.yaml` | 最小冒烟流：启动、截图 |
| `scripts/doctor.sh` | 宿主/设备/运行时检查，只读 |
| `scripts/host-device.sh` | 列出设备、启动模拟器、连接无线真机 |
| `scripts/run.sh` | 在容器内跑 Maestro，产物写入 `artifacts/` |

## 为什么不在容器里跑模拟器

- `docker-android` 依赖 KVM，官方要求 Linux 宿主；macOS 需要嵌套虚拟化，Apple Silicon 的 Docker VM 不提供。
- `redroid` 需要宿主 Linux 内核的 binder 模块，macOS 不满足。
- Android Emulator 的 arm64 镜像在 macOS 上用 Hypervisor.framework（HVF）最快；放进容器反而不可用。

因此：**模拟器在宿主，测试在容器**。容器通过 TCP 连宿主 adb server，`adb devices` 与 `maestro` 看到的是同一批设备。

## 真机

- USB：宿主 `adb devices` 出现 `device` 后即可。
- 无线：`adb tcpip 5555`，然后 `adb connect <手机IP>:5555`；同一网段，首次需在手机上授权。
- 多设备：`ANDROID_SERIAL=<serial> ./scripts/run.sh ...`。

## 故障排查

| 现象 | 处理 |
|---|---|
| `doctor.sh` 报 runtime MISSING | `brew install colima docker && colima start` |
| 容器内 `adb devices` 为空 | 宿主 `./scripts/host-device.sh share`（监听 0.0.0.0:5037）；确认 5037 未被占用 |
| `HV_DENIED` | 模拟器改在宿主终端启动；DSH 沙箱内不重试 |
| Maestro 找不到设备 | 设置 `ANDROID_SERIAL`，或断开多余设备 |
| 镜像拉取慢 | 首次构建正常；后续复用镜像层 |

## 安全

- 容器不保存签名、API Key 或用户数据；产物只写 `artifacts/`。
- 不要把 `adb` 5037 暴露到公网；`share` 会监听所有接口，仅在可信局域网使用，测试结束可 `adb kill-server`。
