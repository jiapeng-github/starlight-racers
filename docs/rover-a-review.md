# 橙色探险家 · A 方案建模

2026-10-12。按用户选定的 A 方案制作原创 3D 越野车型，已替换正式车库和赛道中的探险家。工作版仍为 0.4.0-dev7；本轮没有生成新 APK。Godot 打开 `project.godot`，按 F5，选择「橙色探险家」即可旋转预览、入赛试驾。

后续已完成 [P5 材质图集与资源优化](garage-p5-review.md)：几何保持不变，正式模型从 34 个网格表面整理为 14 个，GLB 为 2.33 MiB。本文初版建模统计作为历史记录保留，实时截图和旋转视频已更新为优化版。

## 实际模型

下图是 **Blender 对本次真实模型的离线渲染**，不是生成式概念图。

![实际模型前四分之三](../art/renders/garage_v2/rover_a/front-quarter.png)

[侧面](../art/renders/garage_v2/rover_a/side.png) · [后四分之三](../art/renders/garage_v2/rover_a/rear-quarter.png) · [正面](../art/renders/garage_v2/rover_a/front.png)

[A 方案概念目标](../art/reference/rover-redesign/a-rally-explorer-v1.png) 仅作为造型参考。模型采用橙色车身、深青轮拱与车顶、奶油中线、星形轮毂、双车顶探照灯、行李架、露营卷包及后挂备胎。四轮独立，车内有座椅、仪表台和方向盘。

完成三轮修订：第一轮建立连续车身、实际轮井和完整附件；第二轮将前灯改为沿车身曲面贴合、增加轮胎纹路与配色校准；第三轮修复灯具边缘相交、补齐座舱肩部过渡，并调整玻璃与车库接触阴影。

## Godot 实际画面

![Godot 实际车模](previews/garage-v2/rover-a/godot-0.png)

[90 度](previews/garage-v2/rover-a/godot-90.png) · [180 度](previews/garage-v2/rover-a/godot-180.png) · [270 度](previews/garage-v2/rover-a/godot-270.png)

[实际 360° 旋转视频](previews/garage-v2/rover-a/godot-turntable.mp4) 为 48 个 Godot 渲染角度编码的四秒转台，不代表设备性能测量。[正式车库截图](previews/garage-v2/p4/rover-return.png) 来自选择新探险家入赛后返回的实际界面。

实时车漆、玻璃使用现有工坊材质流程；车型缩略图由同一展示组件重新生成。车库依车轮底部校准落地高度和四轮接触阴影。车轮半径改为模型实际半径 0.545，沿用原来的速度、加速度、转向和碰撞参数，车辆内容修订号更新为 4。

## 源文件与复现

| 文件 | 用途 |
|---|---|
| [rover-a-master.blend](../art/source/garage_v2/rover_a/rover-a-master.blend) | 保留命名部件的可编辑建模母版 |
| [rover-a-runtime.blend](../art/source/garage_v2/rover_a/rover-a-runtime.blend) | 合并静态网格及游戏节点结构 |
| [rover-a-review.blend](../art/source/garage_v2/rover_a/rover-a-review.blend) | 摄影棚、相机、灯光和离线渲染 |
| [rover-a-optimized.blend](../art/source/garage_v2/rover_a/rover-a-optimized.blend) | P5 图集整理后的运行文件 |
| [rover-a.glb](../assets/garage_v2/rover-a.glb) | 游戏使用的优化模型，约 2.33 MiB |
| [build_rover_a.py](../tools/build_rover_a.py) | 可重复建模、导出、四视图渲染脚本 |
| [manifest.json](../art/source/garage_v2/rover_a/manifest.json) | 源网格、UV 和车轮尺寸 |

在工程根目录执行：

```sh
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/build_rover_a.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --editor --import --quit
/Applications/Godot.app/Contents/MacOS/Godot --path . tests/bake_workshop_thumbnails.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --path . tests/capture_rover_a.tscn -- --test-mode
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/encode_workshop_p3.py -- docs/previews/garage-v2/rover-a
```

模型为自建几何，无第三方车型模型。建模母版保留原始 UV，P5 优化运行版本已整理为车漆与细节图集，透明玻璃独立。

## 验证与剩余差距

- 完整回归 **715 项通过**：核心 553、友谊赛 19、车库 28、集成 85、驾驶 30。日志 `builds/rover-a-regression.log`。
- **8 项资产审计通过**。新模型 8 个 MeshInstance、34 个网格表面、64,896 三角形；30 个表面有导入 LOD。网格表面数不是完整场景 Draw Call 数。[审计数据](design/art-audit-v04.json)。
- 模型包含 Body、Glazing、四轮转轴、双排气与加速接口；各网格有 UV，顶点坐标有效。
- 独立采集验证四轮滚动/转向、连续换车 20 次只保留当前模型、四角度和 48 帧转台；[模型报告](previews/garage-v2/rover-a/audit.json) 无错误。采集脚本使用显式绘制，避免 macOS 窗口遮挡导致绘制信号等待停滞。
- 正式 UI 在 1600×1200、1280×960、1280×720、1600×720、844×390、667×375 六种窗口尺寸及模拟安全区检查通过；新探险家选车入赛返回后配置保持，旧车库视口释放。[UI 报告](previews/garage-v2/p4/audit.json) 无错误，日志 `builds/rover-a-ui-capture.log`。
- 当前座舱更高、更圆，保险杠、后灯和材质微细节比 A 概念目标简化，不能宣称已经完全还原概念图。后续可继续收紧 SUV 比例和大曲面高光。
- 尚未在移动真机测量持续帧率、温升、加载峰值和透明材质开销。材质合并已在 P5 落地；移动资源预算和最终美术验收继续保留。
