# syntax=docker/dockerfile:1
# testbox: 只跑 Android 测试客户端（adb + Maestro），不在容器内运行模拟器。
# Apple Silicon 上模拟器必须留在宿主（容器没有 KVM）。
FROM eclipse-temurin:17-jdk-jammy

ENV DEBIAN_FRONTEND=noninteractive \
    ANDROID_HOME=/opt/android-sdk \
    ANDROID_SDK_ROOT=/opt/android-sdk \
    MAESTRO_CLI_NO_ANALYTICS=1 \
    PATH=/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools:/root/.maestro/bin:$PATH

RUN apt-get update \
 && apt-get install -y --no-install-recommends bash ca-certificates curl git unzip \
 && rm -rf /var/lib/apt/lists/*

# Android command-line tools（版本可用 --build-arg CMDLINE_TOOLS_ZIP=... 覆盖）
ARG CMDLINE_TOOLS_ZIP=commandlinetools-linux-11076708_latest.zip
RUN mkdir -p "$ANDROID_HOME/cmdline-tools" \
 && curl -fsSL "https://dl.google.com/android/repository/${CMDLINE_TOOLS_ZIP}" -o /tmp/cmdline-tools.zip \
 && unzip -q /tmp/cmdline-tools.zip -d /tmp \
 && mv /tmp/cmdline-tools "$ANDROID_HOME/cmdline-tools/latest" \
 && rm -f /tmp/cmdline-tools.zip \
 && yes | sdkmanager --licenses >/dev/null \
 && sdkmanager "platform-tools" >/dev/null

# Maestro（UI 测试 CLI）
RUN curl -fsSL "https://get.maestro.mobile.dev" | bash

WORKDIR /work
CMD ["bash"]
