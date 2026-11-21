# 运行、测试与移动端打包

## 固定环境

- Godot 4.6.3 Standard（GDScript，不需要 .NET）。
- 工程：`/Users/penn/Projects/starlight-racers/project.godot`。
- 引擎已安装：`/Applications/Godot.app`。引擎与导出模板均已核对官方 SHA-512。
- 完整本机路径和验收状态见 [环境安装记录](environment.md)。

## 桌面试驾

用 Godot 导入 `project.godot` 后 F5，或运行：

```bash
"/Applications/Godot.app/Contents/MacOS/Godot" --path /Users/penn/Projects/starlight-racers
```

自动检查：

```bash
cd /Users/penn/Projects/starlight-racers
GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot" python3 tools/check.py
```

测试入口检查退出码、引擎错误日志和测试结束标记；Godot 个别脚本错误可能返回 0，不能只根据退出码判定通过。

## Android

已提供 Android 导出预设，64 位 ARM，离线权限配置。预设包名是开发占位 ID，正式分发前确认。

1. 安装匹配 4.6.3 的导出模板。
2. 按官方文档配置 JDK（推荐 17）、Android SDK；检查 Editor Settings 中两个路径。
3. 用调试预设导出 APK，安装到获授权的设备，执行真机矩阵。
4. 发布签名材料由开发者管理，不能写进源码。需要商店发布时再配置 AAB、发行签名与当时商店要求。

```bash
mkdir -p builds/android
"/Applications/Godot.app/Contents/MacOS/Godot" --headless --path . --export-debug Android builds/android/starlight-racers.apk
```

2026-10-08 已成功生成 v0.4.0-dev2 调试 APK（32,241,809 字节；versionCode 5），APK v2/v3 签名验证通过。实际模板产物为 min SDK 24 / target SDK 36 / arm64-v8a，签名时使用本机已有 Build-Tools 36.0.0；另已补齐文档基线 35.0.1。地图/车辆 catalog 已包含，测试、文档和概念图已排除。

移动端导出要求 `textures/vram_compression/import_etc2_astc=true`，已在工程设置启用并重新导入。ADB 已成功启动，目前没有连接设备，尚未安装到手机/平板。

## iPhone / iPad

已提供 iOS 预设，目标包含 iPhone 和 iPad。Apple Team ID 留空，不能假造签名配置。

1. 在 macOS 安装完整 Xcode 和 iOS SDK；只有 CommandLineTools 不够。
2. 安装匹配的 Godot 导出模板。
3. 在 Godot 导出预设填写自己的 Team ID 和确认的 Bundle ID。
4. 导出 Xcode 项目，用 Xcode 配置签名与目标设备，实际安装到 iPhone、iPad。
5. 按设备矩阵测试，完成后再安排分发渠道。

Godot 4.6 官方文档当前提示 iOS 模拟器导出不受支持；不要把模拟器作为本项目默认验收路径。Apple Silicon Mac 的 iOS 应用运行能力不能替代实际手机/平板触控测试。

## 打包内容

`catalog.json` 使用导出 include filter 显式包含。排除 `tests/`、`docs/`、`tools/` 和概念图目录，避免把测试与设计资料塞进移动端包。运行时通过路径加载正式场景，因此首次接入正式资产后需检查资源是否被导出、可正确加载。

## 官方参考

- [Android 导出环境与流程](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_android.html)
- [iOS 导出环境、签名字段及限制](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_ios.html)


教学、重试与开发性能报告已接入。采集方式见 [性能报告](performance-capture.md)；本次包校验及未完成项见 [v0.4 美术交付](design/art-production-v04.md)。

最新试玩包现为 **0.4.0-dev3 / versionCode 6**，新增友谊赛；上文 dev2 大小是历史记录。当前校验见 [dev3 交付](iteration-04-friendly.md)。

## 2026-10-08 · dev4 更新

[云端完整路线首版](iteration-04-cloud-route.md) 已接入约 1.10 公里路线、五赛段和小地图，687 项检查及 5 个资产审计通过。最新 APK 为 0.4.0-dev4 / versionCode 7；旧版本包大小和摘要仅保留作历史记录。真机调试按用户要求暂缓，最终美术与移动验收仍待完成。

## 2026-10-08 · dev5 更新

[可视化车库](iteration-04-garage.md) 已完成真实 3D 展示、选车、手动/自动旋转。704 项检查与 5 个资产审计通过。当前 APK 为 0.4.0-dev5 / versionCode 8，旧版本包的摘要与大小保留为历史记录。

## 2026-10-08 · dev6 更新

[概念车库落地](iteration-04-concept-garage.md)：真实工坊、第二车型、缩略图和新 UI。715 项检查及 7 个资产审计通过；当前 APK 为 0.4.0-dev6 / versionCode 9。之前版本的包摘要保留作历史记录，最终视觉与移动验收仍未完成。
