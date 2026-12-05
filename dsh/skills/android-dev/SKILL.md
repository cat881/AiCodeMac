---
name: android-dev
description: macOS 上构建、安装与调试 Android 应用的标准流程，覆盖 JDK/SDK 定位、Gradle 构建、adb 安装启动与 logcat 排查。
whenToUse: 当任务涉及 Android 项目的构建、运行、安装、日志排查、SDK 组件或模拟器配置时。
---

# Android 开发流程（macOS）

## 1. 先核实环境

```bash
/usr/libexec/java_home -v 17 2>/dev/null || echo "NO_JDK17"
echo "ANDROID_HOME=${ANDROID_HOME:-$HOME/Library/Android/sdk}"
ls "${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb" 2>/dev/null
./gradlew --version 2>/dev/null | head -8
```

- JDK 基线 17；没有时先说明并征求安装（`brew install --cask temurin@17`），不要静默换版本。
- SDK 常见路径 `~/Library/Android/sdk`；`cmdline-tools/latest/bin/sdkmanager` 管理组件。
- 项目根以 `settings.gradle.kts` 或 `settings.gradle` 为准；模块名从 `include(...)` 读取，不要假定 `app`。

## 2. 构建

```bash
./gradlew :app:assembleDebug --console=plain
```

- 没有 wrapper 时再用 `gradle`，并说明差异。
- 只构建受影响模块；跑单元测试用 `./gradlew :app:testDebugUnitTest`，静态检查按项目已有任务（`lintDebug` 等）。
- 构建失败先读第一条 Gradle 错误与 `--stacktrace` 尾部，不盲目 `clean`。
- 常见故障：JDK 版本不符（`Unsupported class file major version`）、SDK 缺平台或 build-tools、依赖下载失败（代理/镜像）。

## 3. 安装与启动

```bash
ADB="${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb"
"$ADB" devices -l
"$ADB" install -r app/build/outputs/apk/debug/app-debug.apk
"$ADB" shell monkey -p <package> -c android.intent.category.LAUNCHER 1
# 或显式 Activity
"$ADB" shell am start -n <package>/<activity>
```

- 多设备必须加 `-s <serial>`；先确认唯一目标再安装。
- 包名以 `AndroidManifest.xml` 或 `applicationId` 为准，不要从目录名猜。

## 4. 观察与排查

```bash
"$ADB" logcat -d -v time | tail -200
"$ADB" shell dumpsys activity activities | head -40
"$ADB" exec-out screencap -p > /tmp/aicode-screen.png
"$ADB" shell uiautomator dump /sdcard/window.xml && "$ADB" pull /sdcard/window.xml /tmp/window.xml
```

- 崩溃先看 `FATAL EXCEPTION` 与 `AndroidRuntime` 段，再定位到具体类与行号。
- 安装失败：`INSTALL_FAILED_UPDATE_INCOMPATIBLE` 需先 `adb uninstall <package>`（会清数据，先确认）。
- 网络/权限问题查 `adb shell dumpsys package <package>` 与 `logcat` 中的 `SecurityException`。

## 5. 模拟器（可选）

```bash
SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
"$SDK/cmdline-tools/latest/bin/sdkmanager" "emulator" "system-images;android-34;google_apis;arm64-v8a"
"$SDK/cmdline-tools/latest/bin/avdmanager" create avd -n aicode_test -k "system-images;android-34;google_apis;arm64-v8a" -d pixel_7
"$SDK/emulator/emulator" -avd aicode_test -no-snapshot -no-audio -gpu swiftshader_indirect
```

- Apple Silicon 只能跑 `arm64-v8a` 镜像；模拟器依赖 Hypervisor。
- 若在 DSH 沙箱内报 `HV_DENIED`：不要在沙箱里反复重试，改用宿主终端启动模拟器，或连接物理设备（见 `android-device` 技能）。
- 安装与启动脚本在 `dsh/devicelab/scripts/`；首次运行 `setup.sh` 安装 emulator 与 arm64 镜像。
- 首次启动慢属正常；用 `adb wait-for-device` 与 `getprop sys.boot_completed` 判断就绪。

## 6. 收尾

- 汇报实际执行的构建/测试命令、产物路径与真机/模拟器结果。
- 未执行的验证项明确标注，不把「构建通过」当成「功能正确」。
