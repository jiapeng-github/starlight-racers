# 蓝色彗星 P1 模型与材质候选

更新：2026-10-10。用户已确认整体造型符合期待，本轮在该方向上完成灯具、车漆和实时玻璃精修。保留多视角、连续离线转台和独立 Godot 旋转预览；完整车库尚未完成，正式游戏赛车仍未替换。

## 已确认方向后的精修

- 保留已认可的车身、车顶、轮拱和轮径比例；[认可时的主视角](../art/renders/garage_v2/comet/approved-direction/paint-front-quarter.png) 保留作对照。
- 去掉车头和车顶的叠层拉花网格，改为原创车漆与粗糙度/金属度贴图；使用车身空间的平面 UV 映射维持拉花宽度，避免曲率变化造成扭曲。ORM 的 AO 通道为常量白色，并未宣称完成 AO 烘焙。
- 前灯由凸出的椭球改为贴合车头曲面的灯罩、金属边框和底座；格栅收薄、缩小。灯罩生成加入前车身交点检查，越界时直接报错。
- 将玻璃从车体独立为 `Glazing`。离线母版保留厚度；实时导出只保留外层，预览用随观察角度改变透明度的 Fresnel 着色器，减少双层 alpha 叠加。它仍是实时近似，没有模拟离线折射。
- 统一 UV 层名称，保证合并导出后车体和车顶贴图使用正确坐标。



## 离线车辆样张

下图是同一 Blender 模型的 Cycles 离线渲染，64 samples、AgX 色彩管理、四盏大面积灯光，不是生图，也不是游戏实机截图。

![蓝色彗星离线候选](../art/renders/garage_v2/comet/paint-front-quarter.png)

[灰模前侧](../art/renders/garage_v2/comet/clay-front-quarter.png) · [灰模侧面](../art/renders/garage_v2/comet/clay-side.png) · [灰模车尾](../art/renders/garage_v2/comet/clay-rear-quarter.png) · [灰模正面](../art/renders/garage_v2/comet/clay-front.png)

[材质侧面](../art/renders/garage_v2/comet/paint-side.png) · [材质车尾](../art/renders/garage_v2/comet/paint-rear-quarter.png) · [材质正面](../art/renders/garage_v2/comet/paint-front.png) · [连续 360 度转台视频](../art/renders/garage_v2/comet/turntable.mp4)

转台视频由同一模型渲染 48 帧，720×540、12 FPS、约 4 秒。使用 16 samples 降噪预览，细节判断以静帧为准。没有拼接不同生成图片。

## 已制作与修订

| 部分 | 当前制作 |
|---|---|
| 车身 | 重新绘制纵向截面，形成完整饱满车头、连续车身和后肩；保留蓝、青、金主题 |
| 轮拱 | 闭合截面、圆润肩线、向内翻卷的边缘，不再是单层薄片；四轮位置独立 |
| 轮胎与轮毂 | 弧形胎肩、胎面纹路、细胎唇、金属轮圈、五辐条和有厚度的星形中心 |
| 座舱 | 玻璃厚度、屋顶、窗框、简化座椅与头枕、仪表台、方向盘；离线使用透射材质 |
| 灯具与装饰 | 圆润前灯、后灯环、排气口、低位尾翼、车门线和把手 |
| 工程资产 | 可编辑分件母版、运行时层级、GLB、导出清单和重建工具；与旧生成器输出隔离 |

第一轮灰模揭示座舱底缘悬浮、门线离开曲面和前格栅与车头穿插；第二轮降低座舱、重新投影门线、调整格栅与尾翼。第三轮发现车顶降低后头枕露出，随后降低座舱内饰。保留 [第一轮主视角](../art/renders/garage_v2/comet/revision-01/paint-front-quarter.png) 和 [第一轮侧面灰模](../art/renders/garage_v2/comet/revision-01/clay-side.png) 作为过程证据。

## 游戏引擎验证

[Godot 正向实际截图](previews/garage-v2/p1/godot-0.png) · [90°](previews/garage-v2/p1/godot-90.png) · [180°](previews/garage-v2/p1/godot-180.png) · [270°](previews/garage-v2/p1/godot-270.png)

在 P0 的简化工坊中导入同版 GLB，支持真实拖动和自动旋转。Compatibility 预览使用独立单层 Fresnel 玻璃近似材质，以显示座舱；这不等同于 Cycles 的透射。灯光和背景仍为 P0 技术场景，不能用上述实机图宣称概念车库已经达标。

导入检查：**58,600 三角形，28 个材质表面，0 项错误**；验证必需节点、UV 数量、顶点有限值、两种车漆贴图、独立玻璃着色器及关闭玻璃不透明投影。相比上一候选减少 10,532 个三角形；材质表面数量增加，不能据此推断实际帧率更高。四个方向已实际采集。见 [原始导入审计](previews/garage-v2/p1/import-audit.json) 和 `builds/comet-p1-capture.log`。面数与材质数是候选资产统计，尚非移动性能预算或测量成绩。

## 后续车库制作中的验收项

- 造型方向已获认可，后续不重新要求确认同一方向。将车辆放入工坊后再检查构图、车漆色彩和光照是否协调。
- Godot 的光照仍比离线样张硬，玻璃是透明近似；柔和环境反射、阴影和完整玻璃表现属于 P3 实时融合的验收内容。
- 车体和车顶已有 UV 车漆与 ORM 贴图；全车统一图集、按需法线/AO 烘焙和专门低档模型仍未完成，在资源优化阶段根据实际数据决定。
- 展示模型未接入生产车辆物理、碰撞和轮径参数。候选预览只调整展示高度，保持轮胎接地；导入检查不是驾驶验证。
- 移动性能、温升和透明材质表现仍待真机验收，继续遵循暂缓设备调试的安排。

## 源文件和使用方式

- [可编辑母版](../art/source/garage_v2/comet/comet-p1-master.blend)：分件模型、UV 和材质，可在 Blender 中继续精修。
- [离线展示场景](../art/source/garage_v2/comet/comet-p1-review-studio.blend)：含灯光、地面与相机，可重渲染样张。
- [运行时源文件](../art/source/garage_v2/comet/comet-p1-runtime.blend) 与 [GLB](../assets/garage_v2/comet-p1.glb)：独立车轮轴、车体、尾焰和挂点。
- [建模与导出脚本](../tools/build_comet_p1.py)、[转台渲染脚本](../tools/render_comet_p1_turntable.py)。全部为原创建模，无外部模型或贴图依赖。

在 Godot 打开 [comet_p1_review.tscn](../scenes/experiments/comet_p1_review.tscn)，按 **F6**。拖动旋转，空格自动展示，R 复位；F5 仍进入现有完整游戏。原有车型配置、成绩与物理未修改。

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/build_comet_p1.py
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/render_comet_p1_turntable.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --editor --path . --import --quit
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/capture_comet_p1.tscn -- --test-mode --capture-p0
```

建模脚本会覆盖本轮候选文件；手工修改前另存新版本，避免重建覆盖。`--capture-p0` 只用于关闭继承实验场景的自动背景捕获，由采集脚本控制捕获顺序。

## 下一步

进入 P2 云端工坊离线样板，沿用已确认的赛车方向，建立背景、车辆和展台统一的主光与反射基准。之后在 P3 对照离线与游戏实际画面，正式车库样板通过后再批量扩展内容。
