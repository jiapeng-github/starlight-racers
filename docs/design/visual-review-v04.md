# v0.4 视觉评审：目标与实际差距

日期：2026-10-08。本页保留 dev1 美术基线；最新制作、修正及截图见 [dev2 美术交付](art-production-v04.md)。当前仍是开发样片，美术未签核。以下实际截图来自 Apple M5 / Godot 4.6.3 Compatibility，不是移动真机画面。

## 目标图

![目标概念图](../../art/reference/cloud-carnival-gameplay-v2.png)

概念图用于造型、材质和层次参考；其相机与地图并非当前可运行关卡，不宣称它与实机逐像素对应。下面的新旧游戏截图才使用相同赛道站点、相机参数和画质。

## 同机位版本对照：坡顶前方

v0.3 几何基准，由 v0.4 固定机位工具在修改护栏前捕获：

![修改前](../previews/baseline-v03/high-station-22.png)

v0.4 当前：增加沿路线方向的护栏标识，保持道路与车辆物理不变。

![当前](../previews/v04/high-station-22.png)

## 差距与下一件资产

| 维度 | 目前差距 | 制作动作 / 验收 |
|---|---|---|
| 车体轮廓 | 车壳和轮拱仍有明显块状拼接，大尾翼遮挡后舱，与概念车尾比例不同 | 先确认统一三视图和跟车机位；精修曲面、尾翼及车身过渡 |
| 材质与细节 | 车漆色块、玻璃、尾灯和排气口层次不足 | 做材质分区、灯腔、轮胎/轮毂和真实深度；在引擎内验证高光，避免只看外部渲染 |
| 道路 | 已有连续坡面和护栏方向标识，石材仍单调，横向接缝生硬 | 可复用铺装材质、边缘收口和桥梁模块；保持碰撞及坡度一致 |
| 地标 | 现有天文台仍由基本几何组合，穹顶和入口缺乏辨识度 | 一座正式天文台：玻璃穹顶、金属肋、主入口、露台和天文仪器 |
| 浮岛与云海 | 浮岛岩体/云层的球体感明显，远景层次和暖阳不足 | 定义近景岩体、远景剪影与低成本云层；光照调整后按设备验证 |
| HUD | 已支持四比例、顶部短教学和跳过，皮肤仍是功能样式 | 统一图标、边框和层级；儿童触控试玩后再细修尺寸 |

## 高低档及其他机位

| 站点 | 高档 | 省电档 |
|---|---|---|
| 12，上坡 | [截图](../previews/v04/high-station-12.png) | [截图](../previews/v04/battery-station-12.png) |
| 22，坡顶 | [截图](../previews/v04/high-station-22.png) | [截图](../previews/v04/battery-station-22.png) |
| 33，下坡 | [截图](../previews/v04/high-station-33.png) | [截图](../previews/v04/battery-station-33.png) |

相机/车辆位置清单：[当前](../previews/v04/capture-manifest.json)、[基准](../previews/baseline-v03/capture-manifest.json)。固定截图车辆静止，用于美术对照；坡面实际运动仍由连续驾驶检查验证。

## 教学布局

![16:9 顶部教学](../previews/v04/tutorial-1280x720.png)

[4:3 平板](../previews/v04/tutorial-1280x960.png) · [16:10 平板](../previews/v04/tutorial-1280x800.png) · [20:9 手机](../previews/v04/tutorial-1600x720.png)

已检查文字、按钮和道路视野；真实安全区与手指可达性仍待设备验证。

复现截图：

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/capture_v04.tscn -- --test-mode
```

资源任务和接口见 [美术交接清单](art-handoff-v04.md)。下一次视觉评审以正式彗星和天文台接入后的可运行样片为依据。
