# 极光雪境封面与车库悬浮文字调整

2026-10-25。极光雪境已改用独立美术封面，赛道选择和车库地图预览共用同一张图片。构图以极光、连绵雪山、透亮冰洞和 S 弯雪道为主，保留界面自身的赛道名称与选中标记，图片内不重复放文字。

![正式赛道选择界面](previews/aurora-cover-refresh/garage-map-hover.png)

- 运行资源：[map-1.png](../assets/ui/garage/map-1.png)
- 原始封面：[cover-v2.png](../art/reference/aurora-snowland/cover-v2.png)，1536×1024
- 来源：内置 `image_gen.imagegen`，使用 imagegen 技能；[完整提示词及来源记录](../art/reference/aurora-snowland/cover-v2.json)。这是生成的赛道封面插画，实际比赛场景保持原样。

车库流程已删除 9 处悬浮提示赋值，包括赛道卡、地图入口、车辆卡、预览控制、属性按钮以及声音、设置和关闭按钮。常驻文字、选中高亮、键盘焦点和点击属性详情保留；比赛内暂停与救援按钮的提示不属于此次车库修改。

现有车库布局检查 **1,744 项**、属性界面检查 **568 项**通过，共 **2,312 项、0 失败**。正式 App 捕获 5 张图，包括鼠标停留超过提示延迟后的赛道卡和两辆车，0 捕获失败。

[彗星停留画面](previews/aurora-cover-refresh/garage-car-hover-0.png) · [探险家停留画面](previews/aurora-cover-refresh/garage-car-hover-1.png)。停止旧游戏窗口后重新 F5 即可看到更新。

复现实际画面：

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/capture_aurora_garage.tscn -- --test-mode --hover-review --output=res://docs/previews/aurora-cover-refresh
```
