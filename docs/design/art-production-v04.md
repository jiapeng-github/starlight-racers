# v0.4 美术制作交付 · dev2

日期：2026-10-08。用户已将车辆和场景美术制作交由本项目开发代理执行。本次交付可运行资产、可编辑源文件和实际引擎截图；不是新生成的概念图，也不表示最终概念图质量已经验收。

## 当前实际画面

![当前跟车画面](../previews/art-v04/gameplay/high-station-22.png)

同一机位、相机与路线的 [修改前](../previews/v04/high-station-22.png)。截图来自 Apple M5 / Godot 4.6.3 Compatibility 高画质；不是 Android 或 Apple 移动真机截图。

![天文台与浮岛](../previews/art-v04/observatory-overview.png)

[天文台近景](../previews/art-v04/observatory-detail.png) · [桥梁结构](../previews/art-v04/bridge-overview.png)

## 彗星模型与三视图

![赛车后侧视角](../previews/art-v04/comet-rear-quarter.png)

[前视](../previews/art-v04/comet-front.png) · [侧视](../previews/art-v04/comet-side.png) · [后视](../previews/art-v04/comet-rear.png) · [前侧视角](../previews/art-v04/comet-front-quarter.png)

五张图来自同一个 GLB。车体保留连续曲面，轮拱/车轮独立，旧大尾翼改为低位鸭尾；车漆、轮胎、轮毂、玻璃、灯组和扩散器有独立材质。尾灯为完整环形结构，排气口含内壁与暗色底面。当前玻璃采用不透明有色高光材质，分区框架已接入，尚无透明内饰展示。

- [完整可编辑赛车](../../art/source/comet/comet.blend)：包含车体、四个轮轴、车轮和尾焰。
- [车壳分件源文件](../../art/source/comet/comet-body-editable.blend)：保留合并前车壳、车灯、窗框等部件；不含后续装配的轮轴。
- [车身 UV 布局](../../art/source/comet/comet-body-uv.svg)：U 沿周向、V 沿车长；主车漆条纹直接映射，不依赖悬浮条纹几何。
- [基础色贴图](../../assets/textures/comet/comet_paint_basecolor.png) · [ORM 贴图](../../assets/textures/comet/comet_paint_orm.png)：1024 × 1024；ORM 的 R 为 1（本轮未烘焙 AO），G 为粗糙度，B 为金属度。
- 其他部件保留 UV，主要使用常量标准材质；尚未将全部零件整理到统一手绘材质图集。

## 资产与资源预算

| 资产 | 导入后三角形 | Mesh / 材质表面数 | 源文件 |
|---|---:|---:|---|
| 蓝色彗星 | 28,632 | 7 / 27 | `art/source/comet/comet.blend` |
| 天文台 | 50,570 | 8 / 8 | `art/source/cloud_carnival/observatory-editable.blend` |
| 浮岛 | 3,548 | 2 / 4 | `art/source/cloud_carnival/floating_island-editable.blend` |
| 云团 | 3,356 | 1 / 1 | `art/source/cloud_carnival/cloud.blend` |
| 桥拱/桥墩模块 | 1,780 | 2 / 2 | `art/source/cloud_carnival/bridge_arch-editable.blend` |

这是单资产最高细节几何，不是整场景渲染预算或移动设备已验证上限。所有导入表面均检测到自动 LOD；天文台按材质合并，云团用 MultiMesh 重用。桥面仍由现有路线生成以保持坡度/碰撞一致，新增独立桥拱模块和连续道路 UV。

车型外观沿用 -Z 前、+Y 上、米制及现有四轮/尾焰接口。碰撞尺寸和驾驶参数未改。旧 `comet.glb` 与旧生成器仍保留；当前运行资源为 `comet_v04.glb`，不会被旧 `tools/bake_comet.gd` 覆盖。

资源检查详情：[Godot 导入审计](art-audit-v04.json)。美术源文件、测试、文档和构建目录已排除在移动包之外。

## 反复调整记录

| 轮次 | 实際观察 | 本轮修正 |
|---|---|---|
| 1：车体造型 | [初版后侧](../previews/art-v04/round-01/comet-rear-quarter.png) 中尾灯被壳体遮挡，门缝/座舱饰条悬浮 | 将环形灯组移至壳体之外，接缝按实际车体曲面投射，重做窗框轨迹和进气口位置 |
| 2：材质与场景 | [第二轮跟车](../previews/art-v04/round-02/high-station-22.png) 中石材曝光过高，主地标未进入前方视线 | 调整石材基色与主光/环境光，把天文台移至驾驶路线前方侧边 |
| 3：轮廓与界面 | 座舱过黑、近景桥下单调、天空灰且缺少层次 | 增加玻璃分区、调整玻璃色，接入桥拱和统一矢量按钮图标；增加远景浮岛、天空渐变和高空云 |
| 4：整体氛围 | 环境俯视暴露下层空白，瀑布像静态色条 | 补下层云海背景，瀑布改为有 UV 的连续曲面与不透明流动着色器；高低画质和四比例重新截图 |

整组固定机位采用相同相机变换，已比较清单确认一致。瀑布随时间变化，截图中的水纹无需逐像素相同。

## UI 与四种屏幕比例

原创 SVG 图标六个：左右转向、加速、救援、暂停、播放，位于 `assets/ui/icons/`；前五个已接入比赛 HUD，播放图标作为后续统一界面资源保留。

[16:9](../previews/art-v04/gameplay/tutorial-1280x720.png) · [4:3](../previews/art-v04/gameplay/tutorial-1280x960.png) · [16:10](../previews/art-v04/gameplay/tutorial-1280x800.png) · [20:9](../previews/art-v04/gameplay/tutorial-1600x720.png)

高低画质仍使用相同赛道碰撞与清晰 UI。[高画质坡顶](../previews/art-v04/gameplay/high-station-22.png) / [省电档坡顶](../previews/art-v04/gameplay/battery-station-22.png)。

## 验证与试玩包

- 核心 553 + 集成 85 + 连续驾驶 25 = **663 项通过，0 失败**；另有 5 个资产审计通过。检查实际车轮枢轴、前进方向、UV、挂点、有限顶点与 LOD。
- 缓坡驾驶、8 个救援点、镜头避障、教学、重试、暂停和存档均无回归。日志 `builds/check-art-v04.log`。
- Android：`builds/android/starlight-racers.apk`，v0.4.0-dev2 / versionCode 5，32,241,809 字节；arm64-v8a、min SDK 24 / target SDK 36，v2/v3 签名通过。
- SHA-256：`8a68e1bd84fd7de445027e28a70638d935b19e91dd9a30f3f71fb1588d432142`。
- 包内已核对车型、天文台、浮岛、桥拱、云团及天空/瀑布着色器；没有打包 `art/` 源文件或文档测试资料。

## 制作与重建

已安装 Blender 4.5.14 LTS（Apple Silicon），路径 `/Applications/Blender.app`。安装包取自 Berkeley Blender 镜像，使用 Blender 官方镜像发布的 SHA-256 校验：`65134d9b07b20e2fa8d3c9e44f6f44ffb5c9774dd521b95f50387310241ca170`。版本背景见 [Blender 4.5 LTS 官方页面](https://www.blender.org/releases/4-5/)。

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/build_art_v04.py -- comet
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/build_art_v04.py -- environment
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/build_art_v04.py -- cloud
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/build_art_v04.py -- bridge
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/export_comet_uv.py
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/pack_art_sources.py
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py
```

生成器会覆盖本轮生成的 v04 GLB 和对应源文件。若后续手工编辑 `.blend`，应复制成新的制作版本并更改导出路径，或把修改同步回脚本后再重建。`.blend` 已打包外部贴图，可直接在 Blender 打开；`art/source/.gdignore` 避免 Godot 自动导入生产源文件。

本轮模型、贴图、图标、着色器为本项目原创程序化/矢量制作，没有采购或嵌入第三方模型。每个资产的来源、统计保留在对应 `*-manifest.json` 中。

## 与最终目标仍存在的差距

- 精致度仍低于概念图：场景密度、植物、岩体细腻度、柔和光照和车内细节还可继续提高；目前地形保持技术测试环道。
- 自动 LOD 已生成，不代表切换阈值/轮廓和各设备性能已完成验收；主车和天文台仍需真机数据指导预算。
- 移动端 20 分钟帧时间/温升、四类设备握持及儿童试玩尚未验证；本轮没有新的已签名 iOS 真机产物。
- 音频仍用已有合成开发音效。正式车库皮肤、第二张正式地图与其他车型不在本轮美术交付中。

下一次打磨优先依据孩子试玩和真机结果修正驾驶视野、颜色与资源密度，然后继续精修植被、岩体、车漆和玻璃。当前交付可直接 F5 运行并逐项评审，不能以截图替代移动端验收。
