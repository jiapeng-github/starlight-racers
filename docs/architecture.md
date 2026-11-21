# 架构与扩展约定

## 目标与关键决定

一个工程覆盖 Android 手机/平板、iPhone/iPad；横屏支持左右翻转。游戏离线运行，中文 UI，面向 8 岁儿童，同时允许关闭驾驶辅助。以「云端嘉年华」概念图的精致卡通材质、清晰赛道、丰富场景层次为最终方向。

采用 Godot 4.6.3 Standard、GDScript、60 Hz 物理。版本固定以便复现，不自动追随每个新版本。当前 Compatibility 渲染器用来验证跨设备基础功能；制作第一段正式美术赛道时，对 Compatibility 和 Mobile 做真机对比，再确定正式发行的渲染器。运行时「高画质」不会自动切换渲染器。

## 模块关系

```mermaid
flowchart TD
  Catalog[轻量内容目录] --> Maps[地图定义]
  Catalog --> Cars[赛车定义]
  App[应用与车库] --> Session[比赛会话]
  App --> UI[菜单 / HUD / 暂停 / 结果]
  Maps --> World[赛道场景与检查点]
  Cars --> Vehicle[车辆控制与独立车模]
  Session --> World
  Session --> Vehicle
  Session --> Progress[圈数与顺序检查点]
  Touch[多指触控 / 键盘输入] --> Vehicle
  Layout[分辨率 / 安全区] --> UI
  Quality[画质档位] --> World
  Quality --> Viewport[3D 渲染分辨率]
  Session --> Save[本地成绩与设置]
```

| 模块 | 责任 | 不应承担的责任 |
|---|---|---|
| `app.gd` | 菜单、选择、启动/退出比赛、前后台暂停 | 车辆物理、赛道内容 |
| `Content` | 校验并加载轻量资源目录 | 把所有地图的完整场景常驻内存 |
| `MapDefinition` | 地图 ID、圈数、场景路径、修订号 | 玩家输入 |
| `VehicleDefinition` | 车型参数、外观路径、修订号 | 比赛名次或 UI |
| `RaceSession` | 倒计时、用时、救援、完成事件 | 保存到云端、操作原生平台 SDK |
| `RaceProgress` | 有序检查点、圈数、终点判定 | 引擎节点、渲染、输入 |
| `TrackWorld` | 赛道、碰撞、路线采样点、检查点与重生点 | 具体车型参数 |
| `ArcadeVehicle` | 加速/转向/重力/碰撞反馈 | 固定读取某个地图名称 |
| `DriveInput` / `TouchState` | 多指输入、按键映射、输入释放 | 直接改车的位置 |
| `DeviceLayout` | 安全区与控制区域的逻辑坐标 | 根据「苹果/安卓」硬编码屏幕分辨率 |
| `QualityProfile` | 帧率上限、渲染缩放、阴影和装饰数量 | 降低输入采样或改变比赛规则 |
| `SaveStore` | 版本化本地存档、数据清洗和写入 | 用户身份或商业化服务 |

## 比赛状态与生命周期

`车库 → COUNTDOWN → RACING → FINISHED → 车库`。

暂停通过 SceneTree 暂停当前会话；UI 保持响应。切后台/失焦/安卓返回键都会请求暂停并清空输入；返回前台后需主动继续，再执行三秒倒计时。恢复倒计时期间再次失焦会回到暂停。竖屏时禁止新开比赛，比赛中变竖屏会暂停。

每圈必须按顺序通过检查点，穿越方向必须正确，穿越位置在道路宽度与高度内。救援回到最后有效检查点前方，不跳过下一检查点；计时继续。当前机制适合离线家庭玩法，并不是联网防作弊系统。

## 新增地图

1. 在 `content/maps/` 新建 `MapDefinition` 的 `.tres`，提供唯一、稳定的 `id`。
2. 加入 `content/catalog.json` 的 `maps` 数组，菜单自动出现。
3. 原型阶段可留空 `world_scene_path`，用道路宽度、两个半径和配色生成测试环道。
4. 正式地图填写 `.tscn` 路径。场景根节点脚本继承 `TrackWorld`，覆盖 `build(map, quality)`：
   - 填写 `definition`、闭环中心线 `points`、按行驶方向排序的 `gates`。
   - 第 0 个检查点为起终点；每个门的局部 `-Z` 指向前进方向、`+Y` 向上。
   - 创建道路/护栏碰撞与起点的安全区域；至少 3 个门，至少 4 个中心线采样点。
   - 按 quality 配置显示装饰，不改变有效路线与判圈规则。
5. 非均匀曲线、高低差、桥下穿越等正式赛道，需要覆盖 `guidance()` / `spawn_at()` / `crossed_gate()` 的相应规则，并补充测试。当前测试环道是平面道路，不能据此宣称坡道、环形翻转已支持。
6. 改变有效路线或圈数时增加 `content_revision`，旧纪录不会与新路线混算。

## 新增赛车

1. 在 `content/vehicles/` 新建 `VehicleDefinition` 资源，加入 catalog。
2. 通过最高速度、加速度、转向率、加速倍率/时长/冷却控制手感。
3. 在 `visual_scene_path` 填写正式车模的 `.tscn`；根为 Node3D，只包含外观。
4. 米制，`+Y` 向上、`-Z` 为车头，原点是车体中心。碰撞尺寸由 `VehicleDefinition.collision_size` 提供，默认 1.7 × 0.8 × 3.0 米，彗星为 2.2 × 0.8 × 3.3 米；新车型必须匹配实际轮廓。
5. 物理参数发生影响成绩的变更时增加修订号。仅换颜色无需清空成绩。

## 存档与内容版本

存档 `user://profile_v1.json`：`version`、`settings`、`records`。设置值做范围限制；损坏或未知版本回退默认值，升级到 v2 时增加显式迁移函数，不能静默丢弃有效旧存档。

成绩键：`地图ID@修订|车辆ID@修订|圈数|assist/manual|rules1`。同一赛道、车型、辅助规则内比较最快用时。救援不暂停计时，结算显示次数。文件先写 `.tmp` 再替换原文件；失败时保留内存成绩并在结算提示。当前只保存最佳用时，不保存完整回放。

## 后续扩展点（尚未实现）

- AI：抽出驾驶命令接口，让玩家与 AI 共用车辆控制器；AI 读取中心线和速度曲线。
- 漂移：独立抓地/侧向速度模型，不把特效当作漂移物理。
- 影子车：单独存带时间戳的位置/旋转轨迹，不参与碰撞。
- 地图加载：当前只同步加载选中的地图；正式资源较大时改为线程加载、进度界面和失败重试。
- 音频：SFX 总线、音量存档、引擎/加速/碰撞提示与暂停生命周期已接入；Music 与正式声音制作尚未实现。
- 资源释放：当前退回车库销毁 RaceSession；大资源接入后用内存监测确认无残留引用。

## 官方依据

- [固定版本](https://godotengine.org/download/archive/4.6.3-stable/)
- [多分辨率、canvas_items 与 expand](https://docs.godotengine.org/en/4.6/tutorials/rendering/multiple_resolutions.html)
- [Android 导出](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_android.html)
- [iOS 导出](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_ios.html)

