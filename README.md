# Logitech K380 macOS 控制中心

一个用于 macOS 的 Logitech K380 键盘顶排按键模式切换工具，提供菜单栏控制中心和命令行工具。无需安装 Logi Options，即可在 F1–F12 功能键与媒体键之间切换。锁定FN 和 取消锁定FN。

## 功能

- 切换 **F1–F12 模式**：顶排按键直接发送 F1 至 F12（`F-n keys: OFF`）。
- 切换 **媒体键模式**：顶排按键控制音量、播放等媒体功能（`F-n keys: ON`）。
- 菜单栏图标提供快速操作，并可打开独立控制窗口。
- 控制窗口显示键盘蓝牙连接状态、固件版本和电量。
- 显示输入监控授权状态，并提供系统设置入口。

模式命令通过 HID++ Output Report 发送。应用只报告命令是否被 HID 接口接受，不会读取当前按键模式，也不会把命令发送成功描述为已经验证键盘实际完成切换；切换后可直接按键确认效果。

## 系统要求

- **最低版本：macOS 15.0**。当前构建产物的最低系统版本为 macOS 15.0；macOS 15.8.3 可以运行。
- Logitech K380 已通过蓝牙连接到 Mac，才能执行模式切换并读取键盘信息。
- 构建需要 Xcode Command Line Tools，包含 Swift 编译器、Clang、Make 及 macOS SDK。
- 项目包含 x86_64 和 arm64 两种 macOS hidapi 静态库。GUI 可分别构建为 Intel 与 Apple Silicon 版本；macOS 15 SDK 构建的发布包最低要求为 macOS 15.0。

> 输入监控权限用于访问 HID 输入报告（例如查询键盘电量）。如果 macOS 未授权，相关信息可能显示为不可用。请在“系统设置 → 隐私与安全性 → 输入监控”中允许应用，然后重新打开应用或重试。

## 构建

在项目目录执行：

```sh
# 构建菜单栏 GUI 应用
make app

# 构建命令行工具（使用默认架构）
make

# 在 Apple Silicon Mac 上构建 arm64 命令行工具
make arm64

# 构建 GUI 发布包（分别生成 K380Menu-x86_64.zip 和 K380Menu-arm64.zip）
make app-x86_64
RELEASE_ARCH=x86_64 make release-zip
make app-arm64
RELEASE_ARCH=arm64 make release-zip
```

GUI 应用生成在 `K380Menu.app`。可以通过 Finder 打开，或运行：

```sh
open K380Menu.app
```

命令行工具生成在 `k380`。切换模式的用法如下：

```sh
./k380 -f off  # F1–F12 模式
./k380 -f on   # 媒体键模式
./k380 -l      # 列出 Logitech HID 设备
```

## 权限与签名

本地构建的 GUI 使用 ad-hoc（临时）签名，应用标识符为 `local.k380.menu`。macOS 可能要求在“输入监控”设置中手动授权；重新构建或更换应用位置后，如权限不再生效，请检查系统设置中的授权条目。

从 GitHub 下载的未公证版本首次打开时，macOS 可能提示应用已损坏或无法验证。确认 ZIP 来自本项目的 GitHub Release 并解压后，在“终端”中运行以下命令（将路径替换为实际的 `.app` 路径）：

```sh
xattr -dr com.apple.quarantine "/实际路径/K380Menu.app"
```

然后重新打开应用。该命令会移除该应用包上的下载隔离标记；仅对你信任来源的应用执行。

## 发布到 GitHub

1. 在 GitHub 创建一个空仓库，然后在项目目录初始化 Git 并提交源码：

   ```sh
   git init
   git add .
   git commit -m "Initial K380 macOS app"
   git branch -M main
   git remote add origin https://github.com/你的用户名/你的仓库名.git
   git push -u origin main
   ```

2. 推送版本标签后，GitHub Actions 会自动构建并创建 Release，附上 Intel 与 Apple Silicon 两个 ZIP：

   ```sh
   git tag v1.0.0
   git push origin v1.0.0
   ```

也可以在 GitHub 仓库的 **Releases → Draft a new release** 页面填写标签和版本说明。分发给其他用户时，建议使用 Developer ID 签名并公证；ad-hoc 签名的构建适合测试，下载后可能需要用户在“隐私与安全性”中手动允许。

发布给其他用户时，建议使用有效的 Apple Developer ID 对应用进行签名，并按需要进行公证。仓库构建脚本生成的临时签名适合本地构建和使用，不等同于面向分发的开发者签名。

## 实现说明

GUI 使用 Swift、AppKit 和 IOKit；HID 报告及设备信息查询实现位于 `k380_hid.c`。命令行工具基于 hidapi 与 IOKit。hidapi 在 macOS 上的设备路径枚举曾存在已知问题，仓库提供了对应补丁：[`0001-Mac-use-IORegistryEntryGetRegistryEntryID-to-resolve.patch`](0001-Mac-use-IORegistryEntryGetRegistryEntryID-to-resolve.patch)。

## 致谢

命令行配置工具基于早期 Logitech K480、K810 键盘配置工具及 hidapi 项目中的相关工作。详见源文件中的版权与许可证说明。
