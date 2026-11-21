# 蓝色彗星 v0.3 模型规格与三视图

当前模型是可继续精修的独立 GLB 样车，不是最终美术签核版本。三张图来自同一模型的正交相机，没有分别生成不同车身。

| 项目 | 当前规格 |
|---|---|
| 模型 | `assets/models/comet.glb`，208,592 字节 |
| 实例三角形 | 16,358（包含车轮、灯组与隐藏尾焰） |
| 坐标 | 米制，车头 -Z，车顶 +Y，原点位于车体中心 |
| 碰撞体 | 2.2 × 0.8 × 3.3 米；通过 VehicleDefinition 配置 |
| 外观 | 蓝色车身、青绿轮拱/侧裙、橙色条纹、深色玻璃和橡胶 |
| 动画挂点 | FrontLeft/FrontRight/RearLeft/RearRight、ExhaustLeft/ExhaustRight、BoostSocket |
| 可编辑入口 | `scenes/vehicles/comet.tscn`，Model 子场景在编辑器可见 |

## 前视

![前视](../previews/comet-front-v03.png)

## 侧视

![侧视](../previews/comet-side-v03.png)

## 后视

![后视](../previews/comet-rear-v03.png)

## 来源与重建

原创几何由 `src/vehicle/comet_visual.gd` 构造，运行以下命令重建 GLB：

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tools/bake_comet.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --editor --path . --import --quit
```

重建会覆盖 `assets/models/comet.glb`；如果先在外部建模软件里手工修改 GLB，须另存并切换资源引用，避免被重建覆盖。运行时使用 GLB 和 `comet_controller.gd`，不再生成车体几何。

本轮补齐轮拱、前唇/进气口与可复用模型结构。后续仍需精修玻璃分区、灯腔、曲面过渡、材质细节与 LOD，并与概念图按同机位比较；当前三视图供下一轮审阅，不意味着最终外观已经认可。
