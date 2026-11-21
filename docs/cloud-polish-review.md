# 云端嘉年华 C0–C5 实施记录

此页保留 C0–C5 的历史画面与统计。当前版本见 [第二轮建模精修](cloud-refined-review.md)，其截图、视频和源文件使用独立目录。

2026-10-14。C0–C5 的工程实施、原创资产制作和桌面回归已完成，已接入正常比赛和车库地图预览。最终视觉评价仍以用户试玩反馈为准；当前画面尚未达到目标概念图的全部细节。移动设备验证按此前决定暂缓，本轮没有重新导出 Android / iOS 安装包。

## 实际画面与连续行驶

以下均为 Godot Compatibility 实际运行截图，没有后期合成。

![星穹爬坡](previews/cloud-polish/after/sector-42.png)

![花园连弯](previews/cloud-polish/after/sector-66.png)

- [完整一圈视频，58.5 秒](previews/cloud-polish/full-lap.mp4)
- [天文台约 200 米连续示范段，7.5 秒](previews/cloud-polish/observatory-200m.mp4)
- [实际全图俯视](previews/cloud-polish/after/overview.png)
- [车库地图预览](previews/cloud-polish/after/garage-map.png)

视频为 960×540 / 12 FPS、无声音；通过测试用转向输入驱动真实赛车物理，每 5 个 60 Hz 物理帧截取一次。整圈实际游戏时间 58.47 秒，完成一圈、零救援。不是相机沿路径播放，也不是移动设备实录；驾驶输入不是产品自动驾驶功能。原始帧索引、时间和路程见 [录制数据](previews/cloud-polish/driving-capture.json)。两段 MP4 已重新解码并检查首、中、尾画面，核对帧数与分辨率，见 [视频文件验证](previews/cloud-polish/video-audit.json)。

## 三机位对照

相机沿现有赛道的 42%、48%、55% 位置，分别约 667、762、874 米。实际截图统一高画质、1280×720、蓝色彗星、默认追车相机。生成目标仅约束美术方向，其镜头与几何不能视作精确匹配的测量基准。

| 机位 | 改造前实际画面 | C0 生成目标 | 改造后实际画面 |
|---|---|---|---|
| 入段远望 | [基线](previews/cloud-polish/before/sector-42.png) | [目标](../art/reference/cloud-polish/target-42.png) | [实际](previews/cloud-polish/after/sector-42.png) |
| 天文台近旁 | [基线](previews/cloud-polish/before/sector-48.png) | [目标](../art/reference/cloud-polish/target-48.png) | [实际](previews/cloud-polish/after/sector-48.png) |
| 坡顶离开 | [基线](previews/cloud-polish/before/sector-55.png) | [目标](../art/reference/cloud-polish/target-55.png) | [实际](previews/cloud-polish/after/sector-55.png) |

[材质与配色板](../art/reference/cloud-polish/palette.svg)；[生图提示词与来源](../art/reference/cloud-polish/prompts.txt)。

## 各阶段交付

| 阶段 | 已实施内容 | 证据与范围 |
|---|---|---|
| C0 | 保留三机位基线；制作三张目标图、六色材质板和资产清单 | 基线捕获脚本防止覆盖历史截图；目标明确标注为生成图 |
| C1 | 大块石材道路、浅接缝、连续倒角护栏、云簇、天空与光照 | 修复护栏端面倒角被纵向拉伸形成凹缝的问题；低对比接缝加入抗锯齿 |
| C2 | 天文台穹顶、翼楼、柱廊、窗框、星仪、层状浮岛、瀑布、花坛与植被 | 保持现有道路，装饰选址检查与所有道路段的水平净距；提供连续示范段视频 |
| C3 | 七赛段布景、园亭花园、风车群、起点庆典双塔和远景岛屿 | 10 个实际机位；不同区域使用不同花色、密度与地标 |
| C4 | 风车慢转、飞艇漂移、旗帜摆动、瀑布流动；分区风声、水声、花园环境声 | 统一可暂停时钟；声音进入原有 SFX 总线，支持静音、暂停、恢复及退出释放 |
| C5 | 图集、桥拱和布景实例化、导入 LOD、远处细节裁减、三档密度、回归与视频 | 2,015 项检查和 25 个模型审计通过；六尺寸截图；桌面三档采样；移动验收待进行 |

道路仍是 1,588.5 米/圈、192 采样点、19 个控制点、三组起伏、8 个检查点与两圈玩法；本轮不改变路线内容修订号 5。画质与渲染预算变化不重置圈速记录。

七赛段分别保留：启航双塔、S 弯花带、开阔云海与飞艇、主天文台、粉色花园、风车高桥、返回广场视线。新增物件沿现有路缘定位，主体浮岛有安全选址检查，装饰没有新增可撞击障碍。

## 资源与桌面采样

16 个新 GLB 均为原创 Blender 几何，每件一个材质表面，共享 1024×1024 色彩图集和 ORM 图集；主天文台 27,530 三角形。桥拱从重复场景节点改为共享 MultiMesh，布景按赛段和资产批次组织。花坛等细节在 420 米之外裁减，旗杆旗帜在 220 米之外裁减，使用距离滞回，主天文台保留。省电档减少树、云、远岛及摆动幅度并关闭实时阴影。

同一高画质截图流程下，Godot 每帧渲染计数对比如下。图元包含多次渲染/阴影提交，不是唯一模型三角形数。

| 机位 | 绘制调用：前 → 后 | 图元：前 → 后 | 图元下降 |
|---|---:|---:|---:|
| 42% | 666 → 509 | 1,595,362 → 680,086 | 57.4% |
| 48% | 490 → 410 | 1,622,050 → 649,742 | 59.9% |
| 55% | 546 → 459 | 1,487,046 → 546,072 | 63.3% |

纹理计数约 57.1 MiB → 57.0 MiB，变化很小，不能据此宣称显著节省纹理内存。数据见 `builds/cloud-polish-baseline.log` 和 `builds/cloud-polish-capture.log`。

另外对三个画质做独立采样：Apple M5，Godot 4.6.3 Compatibility，1280×720，关闭 VSync 和帧率上限，每机位预热 90 帧、采样 180 帧，包含 HUD。下面是三个机位各自统计值的范围：

| 档位 | 绘制调用 | 帧间隔中位数 | 帧间隔 P95 |
|---|---:|---:|---:|
| 省电 | 163–170 | 0.99–1.05 ms | 1.92–2.66 ms |
| 均衡 | 171–182 | 1.35–1.54 ms | 3.04–3.92 ms |
| 高 | 437–498 | 1.96–2.16 ms | 3.95–4.38 ms |

这些是静止场景进程帧的墙钟间隔，**不是独立 GPU 耗时，不代表手机帧率**；没有改造前的对应帧时间基线。此流程与上面的固定截图采样在伙伴位置、动画时刻和资源缓存上不同，不混用比较。完整条件及计数见 [desktop-profile.json](previews/cloud-polish/desktop-profile.json)。

## 验证结果

- 核心 553、友谊赛 19、车库 30、集成 93、驾驶 30、扩建路线 163、新场景 220、HUD 907，共 2,015 项检查，零失败；25 个模型的几何、UV、LOD 及接口审计零失败。
- 原有两车/辅助开关/加速配置的四组实际双圈回归保持通过，无救援。新增检查覆盖各画质的装饰净距、密度、动画冻结与恢复、环境声音量和跨地图隔离。
- 六尺寸截图：[1280×720](previews/cloud-polish/after/screen-1280x720.png)、[1280×960](previews/cloud-polish/after/screen-1280x960.png)、[1600×1200](previews/cloud-polish/after/screen-1600x1200.png)、[1600×720](previews/cloud-polish/after/screen-1600x720.png)、[844×390](previews/cloud-polish/after/screen-844x390.png)、[667×375](previews/cloud-polish/after/screen-667x375.png)。手机尺寸包含模拟安全区；不是六台真机测试。
- 声音为原创程序合成循环，来源见 [sources.json](../assets/audio/cloud/sources.json)，峰值/RMS 见 [audio-audit.json](previews/cloud-polish/audio-audit.json)。完成控制逻辑与波形检查，实际扬声器听感仍需试玩。

## 源文件与复现

- [Blender 制作脚本](../tools/build_cloud_polish.py)、[资产清单](../art/source/cloud_polish/manifest.json)；可编辑母版在 `art/source/cloud_polish/*.blend`。
- [场景布景](../src/world/cloud_scenery.gd)、[道路和光照](../src/world/cloud_carnival.gd)、[音效生成](../tools/generate_cloud_ambience.py)、[运行时声音](../src/audio/race_audio.gd)。
- [新场景测试](../tests/test_cloud_polish.gd)、[截图脚本](../tests/capture_cloud_polish.gd)、[桌面采样](../tests/profile_cloud_polish.gd)、[实际驾驶录制](../tests/capture_cloud_drive.gd)、[视频编码](../tools/encode_cloud_review.py)。
- [最新资产审计](design/art-audit-v04.json)；完整检查日志 `builds/cloud-polish-regression.log`。

正常体验：Godot 打开本工程，F5 → 云端嘉年华 → 出发。单独复查截图可 F6 运行 `tests/capture_cloud_polish.tscn`，会更新评审截图及车库地图卡。

```bash
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/capture_cloud_polish.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/profile_cloud_polish.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 res://tests/capture_cloud_drive.tscn -- --test-mode
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/encode_cloud_review.py
```

## 仍需美术和设备验收

当前已形成完整可玩的场景精修版本，但生成图中的云层微细节、自然花草、复杂建筑群密度、石材接触明暗仍比实时版本丰富。本轮没有以离线渲染图冒充游戏画面，也没有给出“还原度百分比”。后续应优先打磨这几项，再依据实际手机的持续帧时间决定密度。

按此前决定，Android / iPhone / iPad 的持续运行、温升、触控、扬声器听感及儿童试玩仍待设备阶段完成；不能用桌面报告替代。用户最终审美验收、移动性能达标和安装包发布均不包含在本次完成声明中。
