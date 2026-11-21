# 云端嘉年华 · 第二轮建模精修

2026-10-15 补充：后续完整导入检查发现历史备份可能误注册为正式场景类，现已隔离。正式驾驶相机也已修复并适配两车型；默认画质的最新实际驾驶证据见 [相机修复记录](driving-camera-review.md)。本页保留此前高画质、静态机位的美术记录，不代表默认画质下的动态构图。

2026-10-14。已在 C0–C5 基础上完成第二轮原创建模和实时场景精修，接入正常比赛与车库地图预览。Godot 打开工程后 **F5 → 云端嘉年华 → 出发** 即可体验。

## 当前实际画面

以下为 Godot 4.6.3 Compatibility 运行截图，无后期合成。第一张是正式追车相机，第二张是用于检查模型的独立相机。

![星穹爬坡实际画面](previews/cloud-refined/after/sector-42.png)

![天文台模型在游戏中的细节](previews/cloud-refined/after/observatory-detail.png)

- [完整一圈，58.5 秒](previews/cloud-refined/full-lap.mp4)
- [天文台约 200 米连续驾驶，7.5 秒](previews/cloud-refined/observatory-200m.mp4)
- [花园连弯](previews/cloud-refined/after/sector-66.png)、[风车高桥](previews/cloud-refined/after/sector-79.png)、[全图俯视](previews/cloud-refined/after/overview.png)

视频来自真实 ArcadeVehicle 物理驾驶，通过测试用转向输入跑完一圈；不是路径相机动画或产品自动驾驶功能。实际游戏时间 58.47 秒，零救援。视频为 960×540、12 FPS、无声音，每 5 个 60 Hz 物理帧截取一次。录制数据见 [driving-capture.json](previews/cloud-refined/driving-capture.json)，解码检查见 [video-audit.json](previews/cloud-refined/video-audit.json)。

## 本轮具体改动

| 部分 | 实现 |
|---|---|
| 主天文台 | 重建蓝金穹顶、顶亭与尖塔、左右翼楼、真实开口拱廊、窗框、入口台阶、星仪和旗饰；将入口朝向主要行驶视线 |
| 园亭与风车 | 园亭重建通透拱廊；风车增加窗洞层次、檐口和实体帆面，保留慢速转动 |
| 植被与花卉 | 重塑树冠与分叉树干，添加立体花瓣；抬高并倾斜花朵，改善驾驶视角可读性；新增细长柏树 |
| 浮岛与花坛 | 岩层改为不规则轮廓，增加垂藤；新增石质悬挑花盆托架，并按模型包围范围计算道路净距；修正花木埋入台基和园亭浮空 |
| 云海与远景 | 云簇改为融合表面，降低连续高云墙；调整远景蓝灰层次和轻雾，在坡顶视线补入建筑浮岛与瀑布 |
| 材质与光照 | 石板接缝、浅凹凸和远距离抗闪烁；模型烘焙顶点环境遮蔽，增强檐口、树冠、石层的凹处明暗；调整环境光与阴影 |

保留约 1,588.5 米路线、七赛段、三组起伏、8 个检查点、两圈玩法和地图内容修订号 5。最新简化 HUD 保持接入：纯图标操作键、无前导零的速度、等宽名次/计时及居中赛段定位。没有新增可撞击装饰。

## 同机位对照

本轮基线是 C0–C5 场景加最新版 HUD，分别在路线 42%、48%、55% 截取；统一高画质、1280×720、蓝色彗星和正式追车相机。此前 C0–C5 的历史截图与原资产保留。

| 机位 | 本轮改造前 | 本轮改造后 | 原生成目标，仅作美术参考 |
|---|---|---|---|
| 入段远望 | [前](previews/cloud-refined/before/sector-42.png) | [后](previews/cloud-refined/after/sector-42.png) | [目标](../art/reference/cloud-polish/target-42.png) |
| 天文台近旁 | [前](previews/cloud-refined/before/sector-48.png) | [后](previews/cloud-refined/after/sector-48.png) | [目标](../art/reference/cloud-polish/target-48.png) |
| 坡顶离开 | [前](previews/cloud-refined/before/sector-55.png) | [后](previews/cloud-refined/after/sector-55.png) | [目标](../art/reference/cloud-polish/target-55.png) |

生成目标的镜头、构图和几何并非精确测量基准，不能据此计算还原度百分比。当前花草层次、远处城市密度、细部材质仍有提升空间。

## 资产与可编辑源文件

新套件共 **18 个单表面 GLB**：12 个重建资产、2 个新资产（柏树、花盆托架）、4 个保留几何并重新处理材质/顶点色的资产。共用 1024×1024 色彩与 ORM 图集，无外购模型或贴图。

| 代表资产 | 三角形 | GLB 字节 |
|---|---:|---:|
| 主天文台 | 31,210 | 1,736,768 |
| 浮岛 | 9,868 | 421,240 |
| 花树 | 9,148 | 249,920 |
| 柏树 | 5,468 | 153,292 |
| 风车塔 | 5,206 | 269,340 |
| 云簇，每种 | 4,652 | 约 122,370 |

- [完整资产清单与包围盒](../art/source/cloud_refined/manifest.json)
- [天文台 Blender 源文件](../art/source/cloud_refined/observatory_palace.blend)、[浮岛源文件](../art/source/cloud_refined/garden_island.blend)、[花树源文件](../art/source/cloud_refined/tree_blossom.blend)
- [主生成器](../tools/build_cloud_refined.py)、[建筑建模模块](../tools/cloud_refine_architecture.py)、[自然建模模块](../tools/cloud_refine_nature.py)

`.blend` 保存合并前的可编辑部件与已打包的色彩图集；生成器在合并后烘焙顶点 AO 并导出 GLB。因此源文件打开后不会自动呈现最终顶点 AO，需要运行生成器重新烘焙。云的顶点色保持白色，明暗由专用云材质控制。手工修改源文件前请另存版本，重建会覆盖对应输出。

原 C0–C5 模型仍位于 `art/source/cloud_polish` 和 `assets/models/cloud_polish`；本轮前的场景脚本和着色器快照存于 `art/archive/cloud-c0-c5`。

## 渲染开销

这轮以细节提升为目标，几何和阴影提交增加。下表来自同一固定截图流程；图元包括阴影等多次提交，不是唯一模型三角形数。

| 机位 | 绘制调用：前 → 后 | 图元：前 → 后 |
|---|---:|---:|
| 42% | 503 → 516 | 680,036 → 909,468 |
| 48% | 404 → 417 | 649,692 → 814,328 |
| 55% | 453 → 473 | 546,022 → 734,712 |

该截图流程纹理计数仍约 56.9 MiB，没有明显变化。日志：`builds/cloud-refined-before.log`、`builds/cloud-refined-capture.log`。沿用共享图集、MultiMesh、导入 LOD、远处细节裁减及三档装饰/阴影设置。

另做独立桌面采样：Apple M5，Godot 4.6.3 Compatibility，1280×720，关闭 VSync 与帧率上限，每机位预热 90 帧、采样 180 帧，包含 HUD。下列为三机位各自统计值的范围：

| 档位 | 绘制调用 | 帧间隔中位数 | 帧间隔 P95 |
|---|---:|---:|---:|
| 省电 | 165–174 | 1.07–1.14 ms | 2.05–2.42 ms |
| 均衡 | 172–183 | 1.34–1.45 ms | 2.24–2.34 ms |
| 高 | 444–505 | 2.29–2.51 ms | 3.15–3.41 ms |

这是静止场景进程帧的墙钟间隔，**不是独立 GPU 耗时或手机帧率**，也不是持续驾驶性能测试。与固定截图流程的动画时刻、伙伴位置和资源缓存不同，不能混用计数。详见 [desktop-profile.json](previews/cloud-refined/desktop-profile.json)。

## 验证与复现

- **2,030 项检查通过**：核心 553、友谊赛 19、车库 30、集成 93、驾驶 30、扩建路线 163、场景 235、HUD 907，零失败。
- **27 个模型审计通过**：新套件 18 件及原有 9 件，检查几何、UV、LOD 和接口；新套件另检查顶点色、单表面、文件大小与三角形预算。
- 两车、辅助驾驶和加速组合的原有四组实际双圈回归通过，零救援。增加三档路边花坛净距检查；保留浮岛净距、暂停/恢复、动画与音量检查。
- 六尺寸截图：[1280×720](previews/cloud-refined/after/screen-1280x720.png)、[1280×960](previews/cloud-refined/after/screen-1280x960.png)、[1600×1200](previews/cloud-refined/after/screen-1600x1200.png)、[1600×720](previews/cloud-refined/after/screen-1600x720.png)、[844×390](previews/cloud-refined/after/screen-844x390.png)、[667×375](previews/cloud-refined/after/screen-667x375.png)。手机尺寸包含模拟安全区，不是六台真机测试。
- 更新 [正式车库地图缩略图](../assets/ui/garage/map-0.png)。完整回归日志 `builds/cloud-refined-regression.log`。

```bash
# 原创模型重建（会覆盖 cloud_refined 输出）
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/build_cloud_refined.py
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py
# 以下捕获新版本画面，不覆盖 C0–C5 历史记录
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/capture_cloud_refined.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/profile_cloud_refined.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 res://tests/capture_cloud_refined_drive.tscn -- --test-mode
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/encode_cloud_review.py -- docs/previews/cloud-refined
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/verify_cloud_video.py -- docs/previews/cloud-refined
```

仍为 dev7 工程更新，本轮没有重新导出 Android/iOS 安装包。移动设备持续帧率、温升、触控和儿童试玩按此前决定留待设备阶段；最终美术验收以用户实际体验为准。
