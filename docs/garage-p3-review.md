# P3 实时工坊合成样板

更新：2026-10-11，第二轮精修。已将 P2 背景、P1 彗星和同源展台接入独立 Godot 场景。以下为 **Godot Compatibility 实际输出**，车辆和展台实时渲染，工坊为固定离线背景。P3 基础合成与交互已完成，视觉融合仍需精修；尚未替换正式车库或生成新安装包。

![Godot 主视角](previews/garage-v2/p3/1600x1200-hybrid.png)

[实际旋转视频](previews/garage-v2/p3/godot-turntable.mp4) · [侧面](previews/garage-v2/p3/1600x1200-rotate-90.png) · [车尾](previews/garage-v2/p3/1600x1200-rotate-180.png) · [另一侧](previews/garage-v2/p3/1600x1200-rotate-270.png)

## 在 IDE 中运行

在 Godot 打开 `scenes/experiments/workshop_p3_review.tscn`，按 **F6（运行当前场景）**。

- 鼠标或单指拖动车辆旋转；空格切换自动展示，R 复位。
- 1 选择精修彗星；2 选择旧版探险家，用于验证同一选车接口，探险家美术更新仍属 P5。
- 改变窗口宽高可检查画幅；F5 仍运行现有正式游戏。

## 本轮实现

从 P2 母版导出展台，保留五种材质，应用倒角后合并网格。背景提供 4:3、16:9 和宽屏版本，按当前比例选择最近画幅；居中覆盖裁切时同步调整相机垂直视角和水平位移，保持与背景的投影关系。覆盖测试还包括 16:10 中间比例。

同源 EXR 保留线性颜色，按 RGB 同比例限制异常太阳高亮到 8，避免极亮采样点支配反射。车漆与玻璃使用显式环境采样和视角相关反射补偿，属于实时近似；不能将其等同于 Cycles 的面积光、折射或 AgX 输出。保持原始 P1 资产不变，材质校准仅作用于该预览实例。

实时方向光负责车身投影，随车辆旋转；另添加随车旋转的软接触层和固定展台的地面接触层。修正展台顶面过曝、玻璃过透、车漆过饱和及阴影自遮挡条纹。移除旧车库的临时初始化，消除首轮退出时的 GL 纹理资源警告。

## 证据与验证

[自动检查记录](previews/garage-v2/p3/audit.json) 与 `builds/workshop-p3-capture.log` 对应最终版本，断言和引擎日志检查均通过。验证范围：

- 1600×1200、1280×720、1600×720、1440×900 实际截图尺寸及透明覆盖层。
- 四角度旋转，背景区域保持静止；连续 48 帧全周旋转，编码为 4 秒视频。视频是定角度逐帧采集，不能用于证明实时帧率。
- 连续切车 20 次，无车辆节点累积；鼠标拖动、外部释放、多指归属、失焦取消及画质档位切换。
- 最终引擎日志无脚本、着色器或资源退出错误。

在本机 Apple M5、Compatibility 渲染器上，主视角全帧绘制调用从第一轮约 184 次降至 129 次（本轮增加四个轮胎接触层，上一版为 125 次）。960×720、60 FPS 上限下，120 帧间隔中位数 16.660 ms、P95 17.361 ms；含垂直同步和限帧，不是 GPU 耗时，更不能推断手机持续帧率。

[16:9 截图](previews/garage-v2/p3/1280x720-hybrid.png) · [宽屏截图](previews/garage-v2/p3/1600x720-hybrid.png) · [16:10 截图](previews/garage-v2/p3/1440x900-hybrid.png)

## 与离线参考的剩余差距

对照 [P2 离线样板](../art/renders/garage_v2/workshop/1600x1200-reference.png) 和 [概念目标](../art/reference/garage-concept-v1.png)：车辆与展台的大小、位置及轮廓已对齐，但不应视为美术验收通过。

1. 已补充世界空间固定的宽柔光反射，车身、翼子板与玻璃共享光源方向；这是艺术化实时近似，尚不具备离线多次反射、折射与 AgX 的完整质感。
2. 已降低硬投影权重，并补充随车辆旋转的四轮软接触层。投影边缘仍有方向光特征，不包含真实地面反射。展台顶面仍采用纯色石材，尚未烘焙细微纹理。
3. 已从源场景延展两组完整拱窗模块并重渲染三种画幅，宽屏右侧建筑尽头已修复。精修源文件另存，P2 母版保持原样。
4. 云海层次、植物形态和整体细节密度仍低于概念目标；右侧正式面板、选车卡片属于 P4。

下一轮先收敛上述 P3 光照与材质差距，形成可确认的实时视觉样板，再进入 P4 UI。移动设备调试继续按用户要求暂缓。

## 重建与检查

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/export_workshop_p3.py
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/refine_workshop_p3_background.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --editor --path . --import
python3 tools/run_workshop_p3_checks.py
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/encode_workshop_p3.py
```

导出脚本只读取 P2 母版，不改写源场景。背景与运行时资源位于 `assets/garage_v2/workshop/`，实际截图和视频位于 `docs/previews/garage-v2/p3/`。

## 第二轮精修对照

[精修前主视角](previews/garage-v2/p3/before-refinement/1600x1200-hybrid.png) · [精修后主视角](previews/garage-v2/p3/refined-front.png) · [精修前宽屏](previews/garage-v2/p3/before-refinement/1600x720-hybrid.png) · [精修后宽屏](previews/garage-v2/p3/1600x720-hybrid.png)

本轮对车漆和青色翼子板应用同一宽高光模型，扩大高光覆盖；提高玻璃正视不透明度，保持侧视环境反射；将四个软接触层绑定至实际轮轴位置。审阅主视角、侧面、车尾和连续旋转帧后更新截图和视频。四画幅、20 次换车及输入状态检查通过，最终日志无错误或泄漏警告。

[精修工坊源文件](../art/source/garage_v2/workshop/workshop-p3-refined.blend) · [背景重建脚本](../tools/refine_workshop_p3_background.py) · [本轮资源哈希](previews/garage-v2/p3/refinement-manifest.json)

完整重建时务必在 `export_workshop_p3.py` 后运行背景精修脚本，否则基础导出会恢复 P2 背景。新增拱窗只增加离线资源制作量，不作为实时几何载入。玻璃与车漆的宽高光方向固定在工坊空间，车辆旋转时高光自然改变；它们仍是近似着色，不能当作物理面积光效果。
