# v0.4-dev6：车库概念图落地

2026-10-08。本轮以 [生图概念目标](../art/reference/garage-concept-v1.png) 为美术依据，对实际 3D 车库、UI 和第二辆车进行较大幅度重做。以下截图来自 Godot Compatibility 桌面实际渲染，不是概念图合成。

![实际车库](previews/garage-concept-v04/car-0-1280x720.png)

[修改前 dev5](previews/garage-v04/car-0-1280x720.png) · [目标概念图](../art/reference/garage-concept-v1.png) · [平板](previews/garage-concept-v04/car-0-1280x960.png) · [宽屏](previews/garage-concept-v04/car-0-1600x720.png)

## 已落实的目标要素

| 概念图要素 | 本轮实际实现 |
|---|---|
| 云端工坊 | 可编辑 Blender 模型：开放拱窗、奶油色窗框、青蓝镶条、石材地板、抽屉工作台、奖杯、轮胎与盆栽；窗外是真实天文台与云团模型 |
| 精致展台 | 多层金属/奶油色圆台、环形镶边、嵌入灯带；车底接触阴影、定向灯和车辆专用补光 |
| 赛车主体 | 保留真实彗星模型，优化展厅取景与照明；加入一次更新的环境反射探针，探针排除车辆自身以避免自反射 |
| 选车卡片 | 实际模型离线渲染的透明缩略图、青蓝选中背景、勾选标记，切车与比赛配置同步 |
| 第二辆车 | 橙色探险家升级为独立越野车模型：曲面车体、驾驶舱、车架、轮拱、越野胎、轮毂、车顶灯和前保险杠；比赛与预览共用 |
| 右侧出发卡 | 奶油圆角卡片、真实地图缩略图、玩法切换、辅助驾驶、醒目的金色出发按钮；主操作无需滚动 |
| 隐藏高级选项 | 右上设置打开画质、音量、按钮大小、重学教学和调试采样；音量图标可直接静音/恢复 |
| 保留交互 | 拖动旋转、旋转按钮、复位、自动展示、返回车库、进入比赛和重试仍可使用 |

[探险家实际画面](previews/garage-concept-v04/car-1-1280x720.png) · [旋转后的车尾](previews/garage-concept-v04/rotated.png) · [设置面板](previews/garage-concept-v04/settings.png) · [省电档](previews/garage-concept-v04/battery.png)

## 制作、迭代与源文件

实际渲染对照后修正了展厅过曝、工作台超出构图、拱窗高度、过小缩略图、车辆展示比例、主面板出现滚动条等问题。还校正了反射探针环境光，避免浅色石材和车漆被冲白。截图按最终固定角度、关闭自动旋转捕获；高画质与省电图分别保存。

- [展厅分件 Blender 源文件](../art/source/garage/workshop_v1-editable.blend)
- [展厅合并导出源文件](../art/source/garage/workshop_v1.blend)
- [探险家 Blender 源文件](../art/source/garage/rover_v1.blend)
- [生成脚本](../tools/build_garage_art.py)，复用已有美术工具的轴向、曲面、UV 与 GLB 流程；原工具改为只在直接执行时构建资产，便于安全复用。
- GLB：`assets/models/garage/workshop_v1.glb`、`rover_v1.glb`。
- 原生界面资源：`src/ui/garage_style.gd`、`assets/ui/icons/{settings,sound,sound-off,selected}.svg`。
- [缩略图重建工具](../tests/bake_garage_thumbnails.gd)：从项目模型和地图渲染，输出 `assets/ui/garage/`。无第三方模型依赖。

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/build_garage_art.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --editor --path . --import --quit
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/bake_garage_thumbnails.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --headless --editor --path . --import --quit
```

生成器会覆盖本轮展厅和探险家生成资源。手工编辑前应复制成独立版本，避免后续重建覆盖。完整生产 `.blend` 留在 `art/source/`，不打入移动包。

## 验证

- **715 项检查通过，0 失败**：核心 553、友谊赛 19、车库 28、集成 85、驾驶 30；另有 **7 个资产审计通过**。
- 新增验证覆盖设置入口、可视化玩法按钮、地图/车型缩略图、静音恢复、新探险家模型、省电/高画质切换；既有 GUI 拖动、手势归属、失焦清理、出赛车型及资源释放继续通过。
- 工坊：57,156 三角形、10 个材质表面；探险家：28,596 三角形、22 个材质表面。均具备 UV，所有导入表面检测到 LOD。详见 [导入审计](design/art-audit-v04.json)。
- 探险家轮径动画已按 0.46 米同步，碰撞尺寸改为 2.5 × 0.9 × 3.6 米；车型修订号升至 3，旧占位车纪录不与新车型混算。
- 省电车库：目标 30 FPS、0.7 渲染比例、无 MSAA、关闭实时阴影与探针；均衡：目标 60 FPS、0.85 比例；高画质：目标 60 FPS、原比例，后二者保留 2× MSAA、阴影与反射。以上是配置，不是移动实测成绩。
- 日志：`builds/check-concept-garage.log`、`builds/capture-concept-garage.log`。
- Android：`builds/android/starlight-racers.apk`，**0.4.0-dev6 / versionCode 9**。Godot 按 F5 直接进入新版车库。

## 与目标仍存在的差距

概念图的柔和间接光、大理石反射、玻璃层次、云层细腻度和工坊装饰密度仍高于当前实时画面；当前阴影较硬，部分宽屏机位会裁去拱窗上缘。车库布局和主要元素已落地，但不以单一“还原百分比”宣称全部完成。下一轮若继续提高画质，应优先做固定展厅的光照烘焙和材质精修，而不是继续增加装饰数量。

移动真机性能、温升与触控手感仍按用户要求暂缓验收；没有新的已签名 iOS 包。新车型全圈儿童手感仍需后续试玩，自动化回归不能替代体验判断。

APK v2/v3 签名验证通过；文件大小 34793121 字节；SHA-256：`1b2926ad6834212d14842de32322febdd5be50a1451a3872504d3b01d2ae4c39`。
