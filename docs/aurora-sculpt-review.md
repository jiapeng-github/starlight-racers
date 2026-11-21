# 极光雪境 · 雪山与冰洞模型、材质精修

日期：2026-10-26。已把雪山的块状断面、冰洞的逐面阴影和薄片雪檐，调整为连续山脊、平滑冰面与有厚度的积雪。延续[上一轮的封面色彩方向](aurora-color-review.md)，本轮重点是形体、表面层次与积雪堆积方式。

停止旧游戏窗口，重新 **F5 → 极光雪境 → 出发** 即可体验。使用正式驾驶相机、原车型尺寸，以及唯一的高画质设置和 60 帧上限。[绘制封面](../art/reference/aurora-snowland/cover-v2.png)继续保留为美术目标，没有替换成场景截图。

## 已接入的变化

| 区域 | 本轮改动 |
| --- | --- |
| 三组雪山 | 移除大尺度平面断层和逐面裸岩法线，保留多峰轮廓，改成连续岩脊、沟壑和平滑明暗。积雪通过真实几何增厚：背风凹槽更厚、雪缘滚圆，小尺度岩面凹凸被覆雪柔化。 |
| 冰洞内壁与洞口 | 横断面经三次曲线插值后重新采样；沿程与横向各 48 段，使用显式平滑法线。洞口、内壁与外山体连续相接，保留纵向冰脊，减少三角块和人工环形拱门的观感。 |
| 冰晶与积雪 | 晶柱使用 10 侧、5 层截面并修复圆周法线接缝；雪檐从薄片改为圆润厚边，雪层按坡度分布，洞顶与雪檐相接处保持连续。 |
| 蓝冰材质 | 增加柔和的内部色层与随视角变化的深浅，配合局部细霜纹、亮边和较低粗糙度；减弱覆盖整面墙的多边形分格。 |
| 路侧雪肩 | 圆滑雪肩衔接道路与周围地形，减轻直切边和突出的地形棱角；它是道路之外的装饰网格。 |

冰层的通透感来自**不透明材质的内部光学近似**，并非真实透射，也没有屏幕空间折射或透明排序；不能透过实体冰壁看见后方场景。模型与材质仍以手机、平板的实时渲染预算为约束。

路线、道路碰撞体、抓地力、车辆属性和驾驶相机均保持原有设置。当前友谊赛仍为 6 辆车。

## 同机位静态对照

以下为 Godot 4.6.3 原生视口截图，1280 × 720、高画质，未后期调色或合成。车辆固定放置在相同赛段，**计时与速度为零**，极光动画固定在第 12 秒；用于比较模型与材质，不代表实际驾驶或帧率结果。

| 位置 | 精修前：上一轮色彩版 | 精修后：本轮模型与材质 |
| --- | --- | --- |
| 冰洞内部，路线 50% | ![冰洞精修前](previews/aurora-sculpt/before/static-sector-50.png) | ![冰洞精修后](previews/aurora-sculpt/after/static-sector-50.png) |
| 极光山脊，路线 62% | ![雪山精修前](previews/aurora-sculpt/before/static-sector-62.png) | ![雪山精修后](previews/aurora-sculpt/after/static-sector-62.png) |
| 冰洞入口远景，路线 46% | ![入口精修前](previews/aurora-sculpt/before/static-sector-46.png) | ![入口精修后](previews/aurora-sculpt/after/static-sector-46.png) |

[本轮静态清单](previews/aurora-sculpt/after/capture-manifest-static.json)记录 12 张截图、0 个采集失败，区分正式追车相机静态摆位、总览镜头和场景预览镜头。目录中的 `garage-map.png` 仅为检查图，未覆盖正式绘制封面。调整前图片来自[上一轮原生采集](previews/aurora-color/after/capture-manifest-static.json)。

## 几何、材质与资源预算

| 项目 | 本轮实际值 | 约束 |
| --- | --- | --- |
| 三件山体，修订 2 | 每件 31,950 三角面、1 Mesh、1 Surface，约 1.52 MiB；三件原始几何合计 95,850 三角面 | 每件不超过 32,000 三角面、2 MiB |
| 山体材质 | 同一张 2048 × 2048 albedo 图集，运行时复用 `AuroraMountainAtlas` 材质实例 | 单张图集、不透明、无额外碰撞体 |
| 冰洞及局部灯具模型 | 实际共 23,616 三角面，含 MultiMesh 灯具实例 | 固定上限 24,000 三角面 |
| 冰洞主体 | 约 101.85 m，49 个纵向采样环；连续曲面和平滑法线 | 设计保护通道宽 24 m、高 11 m，原道路宽 14 m |
| 局部灯光 | 2 个 Omni 灯光，均不投射阴影 | 不增加局部阴影贴图 |

山体尺寸、字节数与材质信息见[修订 2 清单](../assets/models/aurora_refined/mountain-manifest.json)及[可编辑模型说明](../art/source/aurora_refined/MOUNTAINS.md)。原始资源面数与冰洞局部面数，不等于整个实例化场景每帧提交的图元数；后者需要独立运行采样。

## 验证记录

本轮增加了对实际提交网格的检查：冰洞与积雪法线必须有限、归一化，同位置法线连续，并确实存在曲面插值；实际网格面数须与报告一致且低于预算。材质与灯光检查读取真实资源和节点，避免仅依赖元数据声明。

| 项目 | 当前状态 | 证据与范围 |
| --- | --- | --- |
| 最终美术与驾驶基线 | **42 项，0 失败** | [专项报告](previews/aurora-sculpt/after/validation-polish-baseline.json)。包含几何预算、法线、材质共享、186 条真实装饰网格净空探测，以及两车型有/无装饰各 650 帧的驾驶、氮气与相机一致性；保留原有源码基线检查。 |
| 导入资源审计 | **48 个资源，0 失败** | [资源审计报告](previews/aurora-sculpt/after/art-audit.json)。检查导入模型、UV、材质、资源预算与清单一致性；不是 48 项游戏功能测试。 |
| 雪境驾驶矩阵 | **450 项，0 失败** | [驾驶检查报告](previews/aurora-sculpt/after/validation-driving.json)。两车型 × 辅助驾驶开/关 × 氮气开/关，共 8 种双圈驾驶组合均完赛且无救援；不替代图形渲染和真机性能测试。 |
| 两车连续实驾采集 | **0 采集失败，两车均 0 救援** | [原生采集清单](previews/aurora-sculpt/after/capture-manifest-video.json)。从真实起跑到首圈 70%，控制器自动输入转向和周期氮气，保留正常车辆物理、伙伴与 HUD；录像为首圈 44%–70% 片段，不是完整比赛。 |
| 独立桌面性能采样 | **两车平均约 60 FPS** | [本轮性能报告](previews/aurora-sculpt/after/performance.json)。在停止截图与其它重负载工作后单独测量，设备、采样窗口与帧时间见下表。 |
| 移动真机 | 本轮未测 | Android、iPhone、iPad 的持续帧率、温升与实际显示仍需设备验证。 |

这些是本轮专项验证，未将历史全项目检查数量算作本次结果。186 条探测覆盖冰洞附近三个道路横向位置与两车型相机臂，不是对所有可能视角的穷举几何证明。

## 正式驾驶画面与视频

以下两张图直接复制自本轮连续驾驶的原始帧，保留游戏速度、计时和界面，没有后期调色、合成或修改相机。[图片来源与 SHA-256](previews/aurora-sculpt/after/driving-stills.json)可核对。蓝色彗星画面位于约 50% 路段、31.6 秒、97 km/h；橙色探险家画面位于约 63% 路段、44.9 秒、氮气加速 121 km/h。

![蓝色彗星实际通过冰洞](previews/aurora-sculpt/after/drive-comet-ice.png)

![橙色探险家实际驶向极光山脊](previews/aurora-sculpt/after/drive-rover-mountains.png)

原生短片：[蓝色彗星](previews/aurora-sculpt/after/drive-comet.mp4) · [橙色探险家](previews/aurora-sculpt/after/drive-rover.mp4)。每段 18.1 秒、1280 × 720、10 FPS、无声，由 181 张原生视口帧编码；视频的 10 FPS 是采集帧率，不是游戏运行帧率。编码核验见[彗星记录](previews/aurora-sculpt/after/drive-comet-video.json)与[探险家记录](previews/aurora-sculpt/after/drive-rover-video.json)。

两车均无需救援；彗星记录到 1 个物理帧的护栏接触，探险家记录到 7 个物理帧的车辆接触。此次自动输入采集验证几何与驾驶连续性，不等同于儿童人工试玩。

## 独立运行性能

Apple M5、macOS 26.6.2、Godot 4.6.3 Compatibility，1280 × 720、高画质、60 FPS 上限和 VSync、6 辆车。每车从路线 24% 开始运行约 30 秒，前 5 秒预热不计，分别采样 1,500 帧；测量时没有并行截图或视频编码。

| 车型 | 平均 FPS | 帧时间 P95 | 帧时间 P99 | 最长单帧 |
| --- | --- | --- | --- | --- |
| 蓝色彗星 | 60.01 | 17.88 ms | 18.34 ms | 19.32 ms |
| 橙色探险家 | 60.00 | 17.95 ms | 18.47 ms | 19.14 ms |

两车峰值均为 626 次绘制调用、1,465,644 个提交图元；Godot 报告的视频内存峰值约 101 MiB，不代表系统 GPU 总内存。帧时间包含 VSync、帧率上限等待与系统调度，不是独立 GPU 耗时。彗星预热阶段记录到一次窗口失焦，正式采样期两车均无新的焦点变化，但结束时窗口均处于非焦点状态；后运行车型也可能受益于共享缓存。

这是桌面局部路段采样，不能据此保证手机、平板持续 60 FPS，也不代表全赛道或长时间温升测试。

## 实现与后续差距

- [雪山生成脚本](../tools/build_aurora_mountains.py)与[Blender 源模型目录说明](../art/source/aurora_refined/MOUNTAINS.md)。目录中的 Blender 渲染只用于模型检查，不等同于游戏画面。
- [连续冰洞、雪檐和冰晶几何](../src/world/aurora_ice_cave.gd)。
- [蓝冰材质](../assets/shaders/aurora/ice.gdshader)、[厚积雪材质](../assets/shaders/aurora/sculpted_snow.gdshader)与[圆滑道路雪肩](../src/world/aurora_world.gd)。
- [本轮几何与驾驶基线检查](../tests/test_aurora_polish.gd)。

本轮减少了大块棱面和积雪薄片感，仍未达到封面的一比一效果。封面的细密冰层结构、近景岩石与雪粒细节、复杂灯光反射和布景密度，在实际赛道中仍有差距；下一轮应继续以正式驾驶视角和持续性能为准细化。
