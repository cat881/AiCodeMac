# AiCodeMac

由 Trae 项目记忆迁移而来（2026-12-05）。原路径 `/Applications/AiCodeMac`，现路径 `~/dsh-workspace/AiCodeMac`。
git 仓库（`main`，remote `origin`）。

## 硬性约束

- 在 GitHub Actions 中构建 macOS 应用时，避免使用 `macos-14` runner（可能出现配置不支持的错误），应使用 `macos-latest` 或 `macos-15`。

## 校验

改动后至少跑：

```bash
python3 -m compileall -q server
python3 -m unittest discover -s tests -v
for f in web/js/*.js; do node --check "$f"; done
for f in dsh/devicelab/scripts/*.sh dsh/app-workspace/bin/*.sh; do bash -n "$f"; done
```

交付 App 时再执行 `bash mac/build.sh`（产物 `build/AiCode.app`，不入库）。

## 项目背景

- AiCodeMac 是 Ai code 的 macOS 原生移植版，使用 Objective-C + WKWebView 作为壳程序，后端运行 Python（`server/main.py`）。
- 后端启动后会向 stdout 输出 `AICODE_PORT`，壳程序读取该端口并加载对应的本地页面。
- 图标通过 Python 脚本生成 PNG 后使用 `iconutil` 转换为 `.icns` 格式。
- Android 调试/测试走 `dsh/devicelab/`：`scripts/run.sh <apk> <包名>` 一条命令起模拟器、装 APK、开 scrcpy；运行期目录可用 `devicelab/.runtime.env` 重定向。
- 用户要求 macOS 版本的功能与原项目完全一致。

## 经验教训

- 在 GitHub Actions 环境中，当 Swift 编译器或 SDK 版本不匹配导致编译失败时，切换到 Objective-C 使用 clang 编译通常能提供更好的环境兼容性。
- 必须在应用退出时明确终止后端 Python 进程，以防止进程残留。

## 迁移备注

- 原目录位于 `/Applications` 下（Trae 里以 `/Applications` 为工作区打开），本次连同 `.git`、`build/`、`.github/` 完整拷贝。
- 原始记忆：`../_trae-migration/memory/AiCodeMac/`。
