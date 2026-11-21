# 极光雪境：雪山、冰洞与极光精修

2026-10-25。对照 [目标概念图](../art/reference/aurora-snowland/target-v1.png)，本轮完成原生场景建模、材质与天空调整，直接接入正式比赛。停止旧游戏窗口，Godot **F5 → 极光雪境 → 出发** 即可体验。

后续按用户要求，车库的赛道封面已换成[独立美术插画](aurora-cover-refresh.md)。本页保留精修时的原生场景预览与驾驶证据，两者来源不同。

## 本轮实际改进

| 部分 | 修改前 | 本轮实现 |
|---|---|---|
| 雪山 | 规则锥体、孤立山峰、背景重复 | 3 件连续多峰山体，包含鞍部、侧脊、雪槽和岩壁断面；15 组远山、9 组中景山错落布局，远山通过实例色偏蓝灰，底座埋入地形 |
| 冰洞 | 重复拱廊、光滑内壁 | 沿弯道连续建造约 101.85 m 冰洞；不对称洞口、真实晶面起伏、纵向晶柱、稀疏霜裂纹、暖色引导灯；外壳改成雪覆山脊并落入地形 |
| 极光 | 模糊单条光带 | 3 层缓慢流动的薄荷绿／青蓝／淡紫光幕，起伏亮边、细丝褶皱、明暗间隙与稀疏星点；高度按正式驾驶视角调整 |
| 车库预览 | 上一版冰拱截图 | 更新为本轮原生场景截图，仍显示实际可玩地图 |

原型经过多轮实拍修正：去掉了冰面全覆盖的深色蜂窝勾缝，避免像石砌墙；外壳由恒高长棚改成山脊；极光由等高竖条改成有起伏底边的光幕。概念图中的高密度山林、岩雪细节、透射与柔和间接光仍有差距，这次不作为最终概念还原验收。

## 原生画面对照

以下静态图在真实 Godot 世界中使用正式追车相机与高画质，但车辆由检查脚本摆位，计时为零；它们用于同位置对照美术，不作为连续驾驶证据。天空静态检查固定在 shader 的第 12 秒，正常游戏仍随时间流动。

| 冰洞精修前 | 冰洞精修后 |
|---|---|
| ![精修前](previews/aurora-polish/before/static-sector-50.png) | ![精修后](previews/aurora-polish/after/static-sector-50.png) |

| 山脊精修前 | 山脊精修后 |
|---|---|
| ![精修前](previews/aurora-polish/before/static-sector-62.png) | ![精修后](previews/aurora-polish/after/static-sector-62.png) |

[冰洞入口：探险家正式追车相机](previews/aurora-polish/after/static-cave-entry-rover.png) · [场景全景](previews/aurora-polish/after/overview.png) · [新车库地图素材](previews/aurora-polish/after/garage-map.png)。地图卡使用独立风景相机，不能代表驾驶视角。

## 建模、材质与资源预算

- [雪山资源与生成数据](../assets/models/aurora_refined/mountain-manifest.json)：3 个 GLB，各 **28,014 三角面、1 Surface**，约 1.6–1.7 MiB；使用同一张 2048×2048 图集。原始三件总面数 84,042，不等于实例化后的场景图元数。
- [可编辑 Blender 源文件与原生检查图](../art/source/aurora_refined/MOUNTAINS.md)，生成工具为 [build_aurora_mountains.py](../tools/build_aurora_mountains.py)。裸岩使用实际断面和平直法线，雪面保持平滑。
- [冰洞生成器](../src/world/aurora_ice_cave.gd)：**14,412 三角面**，43 个纵向断面，外壳最大半宽 47.10 m，峰顶高于道路 52.17 m，外壳底边沉入地形 2.3 m。冰洞保护通道宽 24 m、高 11 m，正常道路仍宽 14 m。
- 冰面使用不透明材质、低粗糙度与霜裂纹表现通透感，未使用屏幕折射、透明叠层或屏幕取样；新增两盏无阴影局部灯。
- 运行时仍通过 MultiMesh 合批，原有场景与新山分别共享 `AuroraSharedAtlas`、`AuroraMountainAtlas`，不为每座山重复创建材质。远近山的色差使用实例色；实际检查 90 个 GLB 表面绑定属于这两套共享材质。
- 天空只在背景计算动态极光；反射使用简化天空和 128 像素渐进更新。雪境单独将背景可见距离设为 1,100 m，其它地图默认仍是 650 m。这只影响远景裁剪，不修改相机跟随距离、俯视角或车型比例。

## 玩法保持与几何验收

[专项基线对照](previews/aurora-polish/validation-polish-baseline.json) **31 项检查、0 失败**。赛道路由、两车型属性、车辆控制器和追车相机五份源数据与精修前一致；地图比较仅忽略新增的远景裁剪字段。

- 对实际变换后的装饰网格发出 **186 条净空探针**，覆盖洞段三条车道位置和两车相机臂，没有探测到侵入。共涉及 358 个实例、25 个独立网格；这是针对性检查，不是全场景所有三角形相交的数学证明。
- 两车分别执行 650 个物理帧的「有布景／无布景」同输入对照，位置、速度、氮气和相机最大误差均为 **0**；各自 650 帧接地、0 护栏接触帧。
- 本轮保持现有 **6 车友谊赛**，没有为了画面隐藏伙伴、修改碰撞或调整驾驶参数。

完整工程回归 **22 个检查套件、11,807 项检查、0 失败**，另有 **48 件美术资产审计、0 失败**。日志为 `builds/aurora-polish-full-regression.log`，包含一条既有的鼠标 Viewport 重复通知警告，没有脚本或引擎错误。[本轮资产审计快照](previews/aurora-polish/after/art-audit.json)保留实际导入结果。

[雪境完整驾驶矩阵](previews/aurora-polish/after/validation-driving.json)共 450 项检查；两车 × 辅助开关 × 氮气开关的 8 种组合全部完成两圈、零救援。

## 连续驾驶与正式车库

最终捕获从真实起跑开始，以脚本转向和周期氮气驱动正常车辆控制器；没有传送玩家、改圈数、隐藏伙伴或替换背景。[捕获清单](previews/aurora-polish/after/capture-manifest.json)包含 26 张图、两场完整比赛与两段视频，0 捕获失败。

| 车型 | 实际双圈用时 | 名次 | 救援 |
|---|---:|---:|---:|
| 蓝色彗星 | 124.80 s | 1 / 6 | 0 |
| 橙色探险家 | 141.04 s | 1 / 6 | 0 |

这是当前 6 车规则下的自动驾驶检查，成绩不代表儿童试玩结果，也不能拿来与旧 8 车版直接归因比较。美术对操控是否产生影响，以前述有／无布景对照为依据。

![蓝色彗星真实驶入冰洞](previews/aurora-polish/after/drive-comet-ice.png)

![橙色探险家真实驶过极光山脊](previews/aurora-polish/after/drive-rover-aurora.png)

上面两张图逐字节复制自连续驾驶录像的原始 PNG，[来源记录](previews/aurora-polish/after/driving-stills.json)包含真实时间、速度、里程与原始帧路径，没有二次调色。

- [彗星实驾视频](previews/aurora-polish/after/drive-comet.mp4)：16.7 秒，167 帧；[探险家实驾视频](previews/aurora-polish/after/drive-rover.mp4)：18.1 秒，181 帧。只录首圈 **44%–70%** 的冰洞、出口与山脊路段，并非两圈完整视频；均为 1280×720、10 fps、无声。
- [彗星编码核查](previews/aurora-polish/after/drive-comet-video.json)与[探险家编码核查](previews/aurora-polish/after/drive-rover-video.json)记录源帧哈希、解码帧数及中帧对照；没有调色、合成、插帧。
- 实驾截图覆盖 1280×720、844×390、1280×960、667×375、1600×720、1600×1200 六种桌面模拟画幅。录像期间保持 1280×720；原计划 51% 处的小手机截图延期至录像窗口之后，实际位置在清单 `actual_fraction` 字段中。文件名保留请求位置，不应解读为此图恰好拍于 51%。
- [正式地图选择器](previews/aurora-polish/after/garage-map-picker.png)、[选中雪境后的车库](previews/aurora-polish/after/garage-selected-aurora.png)均由正常 App 流程获取，车库检查 2 张图、0 失败。

移动真机与儿童试玩仍按未验收记录；固定步进录像和桌面画幅模拟不能证明移动端持续 60 FPS。

## 独立桌面性能采样

[完整帧耗时记录](previews/aurora-polish/after/performance.json)：Apple M5、Godot 4.6.3 Compatibility、1280×720、高画质、60 帧上限与 VSync。每车从赛道 24% 处初始化后持续驾驶 30 秒墙钟，排除最初 5 秒；结束约在 62%–67%。采样期间已停止录像、编码和整套回归。

| 车型 | 平均 FPS | p50 帧耗时 | p95 | p99 | 最大帧间隔 |
|---|---:|---:|---:|---:|---:|
| 蓝色彗星 | 59.97 | 16.67 ms | 17.01 ms | 17.53 ms | 42.73 ms |
| 橙色探险家 | 59.75 | 16.68 ms | 17.13 ms | 17.67 ms | 75.46 ms |

绘制调用峰值 754、场景图元峰值约 181.9 万，Godot 显存监视器峰值约 102.2 MiB。这里包含所有正在绘制的实例和车辆，不是源资产三角面的简单加总；监视器显存也不等于系统总 GPU 内存。

彗星采样期间有一次窗口失焦，两车结束时均非焦点窗口；最大帧间隔保留在报告中，没有剔除卡顿点。平均值接近 60 不表示每帧都在 16.67 ms 内，也不能据此定位纯 GPU 耗时。此项只证明本机该局部路段的表现，Android / iPhone / iPad 的持续性能、温升和触控仍待真机验收。

## 复现

```bash
# 导入模型
/Applications/Godot.app/Contents/MacOS/Godot --headless --editor --path . --import --quit

# 包含精修前玩法基线的专项
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 res://tests/test_aurora_polish.tscn -- --test-mode --baseline-check

# 完整工程回归
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py

# 静态构图 + 两车真实双圈驾驶 + 冰洞到山脊的原始视频帧
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 res://tests/capture_aurora_run.tscn -- --test-mode --polish-views --video --video-start=0.44 --video-end=0.70 --output=res://docs/previews/aurora-polish/after

# 编码原始帧；保留源图，不调色、不合成、不插帧
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/encode_aurora_review.py -- --source docs/previews/aurora-polish/after/video-frames --output docs/previews/aurora-polish/after

# 独立桌面性能采样，须停止录像、编码和重负载；不加 --fixed-fps
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/profile_aurora_run.tscn -- --test-mode
```

历史 A1–A5 路线设计、检查点与坡顶贴地说明仍见 [首轮实现记录](aurora-implementation-review.md)。本轮没有生成新的移动安装包。
