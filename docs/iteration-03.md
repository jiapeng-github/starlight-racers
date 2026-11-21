# v0.3.0-dev1：缓坡驾驶、独立车模与音效

日期：2026-10-07。此记录描述实际完成的开发和检查，真机验收状态单独列出。

## 本轮完成

- 云端环道增加约 208 米的连续缓坡，高差 6 米，两端平滑接回原有路线。桥面、护栏及碰撞随高度变化，宽度不因坡度缩窄。
- 车辆沿地面法线计算速度，外观平滑贴合坡面，补偿水平碰撞盒在坡面接触时的车轮悬空。
- 救援沿赛道折线前进 12 米选取落点，避免把检查点切线延长到弯道外或坡面内；碰撞车体保持竖直，外观独立俯仰。
- 跟车镜头使用球形扫掠检测道路和护栏，障碍出现时收近；平移跟随与旋转平滑分开，避免高速时镜头持续落后、赛车缩小。
- 彗星补齐轮拱、前唇/进气口细节，导出独立 GLB，并提供同一模型的前/侧/后正交图。运行时保留转轮、前轮转向和加速尾焰。
- 加入原创合成引擎循环、加速和碰撞提示声；引擎音高随速度变化，连续碰撞有触发间隔。音量可在菜单调节，暂停页可静音，设置保存在原 v1 存档格式内。
- 音效暂停/恢复与比赛同步，退出会话显式停止并释放音频。测试清理阶段等待音频混音线程结束，避免高速 headless 测试退出时误留下播放引用。
- 云端路线版本 3、两辆车参数版本 2，旧纪录不与新物理规则混算。Android versionCode 3。

## 实际运行截图

![上坡](previews/hill-12-v03.png)

[坡顶](previews/hill-22-v03.png) · [下坡](previews/hill-33-v03.png) · [模型三视图](design/comet-model-v03.md)

图像来自本机 Apple M5 / Godot Compatibility 高画质运行，不是移动真机截图。整体材质、场景密度和模型细节仍明显低于最终概念图，本轮不宣称美术目标已经达标。

## 检查结果

| 验证 | 结果 |
|---|---|
| 核心 | 533 项通过，包含旧存档补默认音量、音量限幅、静音保留 |
| 集成 | 55 项通过，包含新 GLB、坡面道路碰撞、比赛/暂停与声音暂停恢复 |
| 连续驾驶 | 25 项通过，包含上/下坡、8 个检查点救援、镜头碰撞/恢复、高速构图和音效静音 |
| 实际运动数据 | 800 个模拟物理帧；车体最高约 6.39 米；785 帧接地（含起始落地过程）；0 次救援；车身俯仰约 -0.088～0.095 弧度 |
| 模型 | GLB 能导入、展示和动画；同一几何输出三视图 |
| 音频文件 | 16-bit 单声道 / 22050 Hz；峰值低于满幅，没有样本削波；主观音质仍待试玩 |

总计 613 项检查，0 失败。连续驾驶由测试夹具注入转向命令，走真实车辆物理，不是传送车辆跨检查点；它不能证明孩子的驾驶手感或移动设备性能。固定步长测试不是帧率基准。

复现：

```bash
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 --quit-after 1500 res://tests/capture_hill.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 --quit-after 200 res://tests/capture_model.tscn -- --test-mode
```

`tools/generate_audio.py` 可用 Python 标准库重建当前音效，它们是开发用合成声音，后续可以替换为正式声音资源。

## 真机与 iOS 状态

- Xcode 27.0 已初始化，实际读取到 iOS SDK 27.0；不再被许可确认阻挡。
- 通过每条命令的 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` 使用 Xcode；未改变全局开发者目录。
- `devicectl list devices` 没有发现 Apple 真机；本机 `security find-identity -v -p codesigning` 返回 0 个有效签名身份。因此没有生成已签名 IPA，也没有安装到 iPhone/iPad。
- `adb devices -l` 没有连接设备。因此未完成 Android 安装、20 分钟性能/温升记录或儿童触控试玩。
- 目标设备型号和基线性能仍待提供；记录模板见 [设备测试记录](device-test-record.md)。

## 下一步

连接并授权设备后安装新版 APK；iOS 在 Xcode 配置 Apple 开发团队与设备签名后导出试跑。美术继续以当前可编辑 GLB 和三视图为基础精修，先完成小段赛道的材质、光照与真机性能验收，再扩展地图与 AI。

## Android 产物

`builds/android/starlight-racers.apk`：v0.3.0-dev1 / versionCode 3，arm64-v8a，28104663 字节，v2/v3 签名校验通过；新车模、控制器和三段音频已打包，测试与设计资料已排除。

SHA-256：`dfff83b691c5fe834d50f05d371969c8bdc12f5264df820fc6e03244e5bb2c7b`。尚未安装到真机。
