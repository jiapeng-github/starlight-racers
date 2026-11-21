# 首轮开发交付：云端 3D 样片 v0.2.0-dev1

日期：2026-10-07。这是实际 Godot 场景的首轮美术样片，不是 M2 验收完成，也未达到概念图的最终细节与材质标准。

## 本轮实现

- 蓝色彗星使用独立场景：分段曲面车身、玻璃座舱、车漆条纹、尾翼、轮毂、灯组和排气管，替换原方块占位车；轮胎随车速旋转，前轮随转向变化，加速时显示尾焰。
- 云端嘉年华使用独立 TrackWorld 场景：可驾驶桥面、双侧碰撞护栏、桥墩、花坛、浮岛、带望远镜的天文台、飞艇、云层和简化瀑布。
- 场景复用网格与材质，以 MultiMesh 合并重复静态装饰；质量档控制云层密度与阴影，高/中档使用 4×/2× MSAA。
- 跟车相机降低高度并调整距离、视野；HUD 标题/圈数增加深色背景，修复明亮天空上的文字对比。
- 云端地图修订号升为 2，避免与旧环境下的成绩混算；Android 版本号为 0.2.0-dev1，versionCode 2。
- 保留极光地图和探险家旧测试内容，用于确认新旧资源接口均可工作。

## 实际截图

以下均由本机 Apple M5 / Compatibility 渲染器运行项目取得，高画质，不是移动真机截图。

![16:9 样片](previews/cloud-sample-16x9.png)

[4:3 平板比例](previews/cloud-sample-4x3.png) · [20:9 长屏比例](previews/cloud-sample-20x9.png) · [车体细节](previews/comet-detail.png)

## 验证

- 530 项核心检查 + 51 项集成检查通过，0 失败。
- 新增检查覆盖桥面沿线 8 个采样点的碰撞支撑、独立地图/车模加载、轮胎动画与加速效果。
- 既有多指输入、暂停恢复、掉落救援、顺序检查点、两圈结束、成绩存档和切图流程通过回归。
- 实际检查 16:9、4:3、20:9 比例，主要驾驶控件无重叠，车体与 UI 未拉伸。
- 最初图形检查发现过曝光和地标离开主视野，已调整线性色调映射、光照、相机和地标位置。
- 本机 Xcode 27.0 已出现，但 xcrun 获取 iOS SDK 仍被首次许可确认阻断；尚未更改全局开发者目录。

复现：`GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py`。
截图：`/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 --quit-after 450 res://tests/capture_preview.tscn -- --test-mode`。

## 实现与编辑入口

| 文件 | 用途 |
|---|---|
| src/vehicle/comet_visual.gd | 可重建的车体曲面、零件与动画 |
| scenes/vehicles/comet.tscn | 独立赛车外观入口 |
| src/world/cloud_carnival.gd | 桥面模块、碰撞和环境布置 |
| scenes/worlds/cloud_carnival.tscn | 独立关卡入口 |
| src/art/mesh_palette.gd | 网格/材质缓存、静态实例批处理 |
| src/vehicle/chase_camera.gd | 跟车相机参数 |

本轮为代码生成的 3D 样片，场景在运行时创建几何；在编辑器打开场景根节点时不会显示全部生成内容。可用 F5 运行，或运行后通过 Remote 场景树检查。没有将生成图片贴到背景冒充可驾驶 3D 场景。

## 与最终目标的差距

- 赛车轮廓仍需三视图定稿与专业建模精修，尚无 LOD；这些程序网格不是最终交付车模。
- 道路仍是完整的平面测试环道，本轮没有实现 150～200 米的独立坡道样片或正式路线设计。
- 天文台、云海、植被、瀑布均为简化几何，缺少最终贴图、烘焙和细节，不能宣称高还原度。
- 音效、AI、教程、正式车库、异步加载和相机碰撞尚未接入。
- 未进行 Android/iPhone/iPad 实机安装、持续性能、触控和温升验证；桌面截图不代替这些验收。

下一步：在目标设备试跑，完成车型三视图与样片材质标准；再替换精细车模、补齐缓坡路线和声音，进行概念图/实机对照验收。

## 更新后的 Android 包

`builds/android/starlight-racers.apk`：v0.2.0-dev1 / code 2，27657067 字节；arm64，min SDK 24 / target SDK 36；v2/v3 签名验证通过。新增车模与地图脚本均已打包，文档、测试与概念图已排除。

SHA-256：`e85eb87aec3680f49bc52dc0ea592356ff533f004caea7d2e980a3ff39d31cc2`。尚未安装到移动设备。
