# 本地开发环境安装记录

2026-10-07，macOS 26.6.2 / Apple Silicon。

## 已安装并验证

| 工具 | 版本 / 路径 | 验证 |
|---|---|---|
| Godot Standard | 4.6.3；`/Applications/Godot.app` | 命令行启动和实际导出通过 |
| Godot 导出模板 | `~/Library/Application Support/Godot/export_templates/4.6.3.stable` | 官方 SHA-512 校验；Android / iOS 模板齐全 |
| Eclipse Temurin JDK | 17.0.20.1+1；`~/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home` | 官方 SHA-256 校验；java -version 通过 |
| Android SDK | `~/Library/Android/sdk` | Android Studio 已有；Build-Tools 35.0.1 本轮补齐 |
| Android 实际导出工具 | 已有 Build-Tools 36.0.0 / platform 36 | Godot 自动选用并成功导出 target 36 APK |
| ADB | SDK platform-tools | start-server 成功；当前无设备 |

Godot Editor Settings 已配置上述 Java SDK / Android SDK 路径。JDK 25 和其他 SDK 保留，没有修改全局 JAVA_HOME。旧编辑器设置备份为 `~/Library/Application Support/Godot/editor_settings-4.6.tres.before-jdk17`。

Homebrew openjdk@17 下载出现多个缺失包错误，已停止该安装进程，改用 Eclipse Adoptium 官方 Temurin 发行包。

## Android 早期验收产物（历史记录）

- `builds/android/starlight-racers.apk`
- 27,635,652 字节，arm64-v8a，min SDK 24，target SDK 36。
- APK Signature Scheme v2 / v3 验证通过；开发调试签名，不是发行签名。
- SHA-256：`c1f93acc95c6d2181410fcd5eb5c9791043bb7cb25aed9b4f59ded9d407c24dc`。
- 导出日志：`builds/android/export.log`。
- 这是现有灰盒框架原型，尚未达到概念图的美术目标；尚无移动真机运行结果。

最新 APK 已更新为 v0.4.0-dev2；当前文件大小、摘要和检查以 [最新交付](design/art-production-v04.md) 为准。

## 待完成

- 最新复查：Xcode 27.0（27A266a）已初始化，成功查询到 iOS SDK 27.0；当前无连接的 Apple 真机，也没有可用签名身份。
- iOS 命令使用 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`；Apple Team/设备签名待配置。
- Android 与 iOS 真机安装、触控和性能验证。
- Gradle / AAB / 原生插件工具链在需要时单独验收；已有 NDK / CMake 未作为本次 APK 导出的依赖使用。
- Blender 4.5.14 LTS 已安装在 `/Applications/Blender.app`；官方 SHA-256 校验通过，实际制作、保存 `.blend` 及导出 GLB 均已验证。见 [美术交付](design/art-production-v04.md)。

## 官方参考

- https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_android.html
- https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_ios.html
- https://adoptium.net/temurin/releases/?version=17&os=mac&arch=aarch64
