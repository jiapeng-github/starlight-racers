# 极光雪境 · 封面色彩方向精修

日期：2026-10-25。目标是把[已确认封面](../art/reference/aurora-snowland/cover-v2.png)中的青绿、蓝紫极光、冰蓝道路与暖金灯光带入实际游戏。本轮已完成环境光和材质调整；概念图的细节密度与光照质感仍是后续目标。

重新运行项目，**F5 → 极光雪境 → 出发** 即可查看。仍使用唯一的高画质设置与 60 帧上限。

## 本轮变化

| 区域 | 已接入的变化 |
| --- | --- |
| 天空 | 青绿、蓝青、紫粉三层动态极光；地平线改为淡桃色，保留上方夜空与星点。 |
| 场景照明 | 暖色主光配合偏中性的冷环境光，减轻原先整幅画面的灰蓝感；降低雾密度，保留山体远近层次。 |
| 道路 | 冰蓝压实雪面、顺路细纹与柔和高光；两侧增加与护栏发光嵌条对应的暖色光池。光池由道路材质绘制，不代表每一盏灯都新增了真实 Omni 光源。 |
| 积雪 | 珍珠白雪面与浅紫色暗部，减少原先统一的青蓝底色。 |
| 冰洞 | 深蓝冰层、蓝紫面差与局部青色亮边，加强冰晶层次，同时保留道路与车辆的可见度。 |

路线、碰撞几何、车辆属性、驾驶相机和车库封面均未调整。当前封面仍作为目标图保留，未用新的游戏截图替换。

## 同机位静态对照

下图均为 Godot 4.6.3 原生视口截图，1280 × 720、高画质。车辆被放置到固定赛段，计时与速度均为零，极光动画固定在第 12 秒，以便比较色彩；这些图用于静态观感验收，不是驾驶成绩或性能证据。

| 场景 | 调整前 | 调整后 |
| --- | --- | --- |
| 极光山脊，路线 62% | ![山脊调整前](previews/aurora-color/before/static-sector-62.png) | ![山脊调整后](previews/aurora-color/after/static-sector-62.png) |
| 水晶穿山，路线 50% | ![冰洞调整前](previews/aurora-color/before/static-sector-50.png) | ![冰洞调整后](previews/aurora-color/after/static-sector-50.png) |
| 冰川盘山，路线 38% | ![盘山调整前](previews/aurora-color/before/static-sector-38.png) | ![盘山调整后](previews/aurora-color/after/static-sector-38.png) |

[调整前来源](previews/aurora-color/before/source.json)记录原生截图出处；[本轮静态采集清单](previews/aurora-color/after/capture-manifest-static.json)包含 12 张图片，其中 10 张为驾驶相机的静态构图，另有场景总览和独立预览镜头。预览镜头文件仅用于检查，没有覆盖车库的绘制封面。

## 验证记录

| 项目 | 本轮状态 | 证据与范围 |
| --- | --- | --- |
| 静态视口采集 | 完成，12 张图片，0 个采集失败 | [采集清单](previews/aurora-color/after/capture-manifest-static.json)；默认高画质，仅桌面渲染。 |
| 美术变更基线检查 | 完成，31 项检查，0 失败 | [基线报告](previews/aurora-color/after/validation-polish-baseline.json)；用于确认既有路线、车型和相机约束等，没有代替全项目回归。 |
| 两车连续驾驶采集 | 完成，2 段连续驾驶，0 采集失败、0 救援 | [实驾清单](previews/aurora-color/after/capture-manifest-video.json)；从真实起跑至首圈 70%，两车分别行驶 45.67 s / 49.58 s，本轮未跑完整双圈。 |
| 独立实时性能采样 | 完成，平均 59.78 / 59.87 FPS | [完整报告](previews/aurora-color/after/performance.json)；Apple M5、1280 × 720、高画质、60 帧上限与 VSync；每车 30 秒墙钟，剔除前 5 秒预热。 |
| 移动真机 | 本轮未测 | Android、iPhone 和 iPad 的持续帧率、温升与实际显示色彩仍待设备验证。 |

本轮尚未执行全套检查，不引用之前轮次的检查数量作为本次结果。

## 实际驾驶画面

以下画面逐字节复制自正常车辆控制器运行中的原始视口帧；使用正式追车相机，未调色、合成或替换背景。[帧来源](previews/aurora-color/after/driving-stills.json)包含实际时间、速度、位置与 SHA-256。

![蓝色彗星驶入冰洞](previews/aurora-color/after/drive-comet-ice.png)

![橙色探险家驶过极光山脊](previews/aurora-color/after/drive-rover-aurora.png)

本次由检查脚本提供转向和周期氮气输入，保留 6 车友谊赛；彗星在采样段有 1 个护栏接触帧，探险家有 7 个车辆接触帧，两车均无需救援。画面与帧率检测用途不同，固定步进采集不能证明移动端持续 60 FPS。

- [蓝色彗星实驾短片](previews/aurora-color/after/drive-comet.mp4) · [橙色探险家实驾短片](previews/aurora-color/after/drive-rover.mp4)：各 18.1 秒、181 帧，1280 × 720、10 fps、无声；只记录首圈 44%–70% 的冰洞至山脊路段。
- [彗星编码核查](previews/aurora-color/after/drive-comet-video.json) · [探险家编码核查](previews/aurora-color/after/drive-rover-video.json)：原始帧哈希、解码数量与中帧检查均完成；编码未调色或插帧。

## 独立桌面性能

停止图像捕获、编码和其它重负载检查后运行。每车从赛道 24% 初始化，持续驾驶 30 秒，排除前 5 秒预热；这是局部路段运行采样，未包含完整两圈、加载过程或移动温升。

| 车型 | 平均 FPS | p50 | p95 | p99 | 最大帧间隔 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 蓝色彗星 | 59.78 | 16.65 ms | 17.47 ms | 17.77 ms | 64.82 ms |
| 橙色探险家 | 59.87 | 16.66 ms | 17.22 ms | 17.69 ms | 74.51 ms |

两车采样期间均无失焦，结束时窗口均在前台。绘制调用峰值 746，场景图元峰值约 168.3 万，Godot 显存监视器峰值约 102.2 MiB。保留了全部长帧数据，平均接近 60 FPS 不表示没有卡顿，也不能代替 Android / iOS 真机验收。

## 实现入口

- [雪境环境、主光与补光](../src/world/aurora_world.gd)
- [三色极光与地平线](../assets/shaders/aurora/sky.gdshader)
- [冰蓝道路、细纹与暖色光池](../assets/shaders/aurora/snow_road.gdshader)
- [积雪材质](../assets/shaders/aurora/terrain.gdshader)
- [冰洞材质](../assets/shaders/aurora/ice.gdshader)
- [雪境场景材质实例](../src/world/aurora_scenery.gd)

后续以实际驾驶中的道路辨识、车辆颜色和持续性能为准继续收敛；本轮不声称已达到封面的一比一还原。
