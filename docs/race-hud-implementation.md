# 赛车操控界面实现

2026-10-14。已将确认的奶油白、湖蓝与金黄概念图实现为 Godot 实时界面。打开工程按 **F5 → 选择地图和赛车 → 出发** 即可使用。当前工作版仍为 0.4.0-dev7，本轮没有重新导出安装包。

## 实际画面

![1280×720 实际操控界面](previews/race-hud-v1/1280x720.png)

排名、圈数和计时合并为左上信息卡；赛段名称位于顶部中央；小地图与圆形暂停键位于右上。左下左右方向键按住后变为湖蓝色，右下金黄色加速键在冷却时变为灰金色并显示剩余秒数，救援键独立放在加速键左侧。自由试驾隐藏比赛名次，使用自由驾驶符号。

背景和车模沿用实际游戏资源。边缘、渐变、阴影由轻量 CanvasItem 着色器绘制，图标使用原创 SVG，文本、图标和按钮均为独立组件；没有将概念图铺在界面上。截图中的车辆位置、速度 86 km/h 和时间 42.8 秒是固定视觉检查条件，正常比赛中显示实时数据。

[4:3 平板](previews/race-hud-v1/1280x960.png) · [大平板](previews/race-hud-v1/1600x1200.png) · [宽屏](previews/race-hud-v1/1600x720.png) · [手机](previews/race-hud-v1/844x390.png) · [小手机](previews/race-hud-v1/667x375.png) · [冷却状态](previews/race-hud-v1/cooldown.png) · [手机教学](previews/race-hud-v1/phone-tutorial.png)

## 操作与适配

- 保留同时转向与加速、多指追踪、取消触摸、拖出释放，以及键盘 A/D、方向键、空格、R、Esc。
- 触控响应区域使用按钮最终全局矩形；窗口或安全区重新布局时清除未释放输入。奶油色和湖蓝色按压状态同步响应触摸与键盘。
- 手机和平板使用同一套响应式布局，支持原有 0.85～1.3 倍按钮大小设置。主触控区至少 64 逻辑像素，暂停和救援至少 60 逻辑像素。
- 小手机信息卡采用整行地图名称，并为速度、赛段和教学提示保留最小高度。中央保持赛车和道路可见。
- 修复小地图缩放后路线未重新投影的问题，地图尺寸变化时重新计算路线与标记位置。
- 倒计时、教学、跳过教学、卡住提示及冷却倒计时继续使用原有游戏状态。

## 验证与维护

已有比赛、驾驶、车库与核心 **888 项检查**通过，新增 HUD **907 项检查**通过，另有 **9 项资产审计**通过。HUD 验证覆盖六种尺寸、三档按钮大小、手机模拟安全区、控件边界与间距、小地图重投影、多指转向加速、取消事件、GUI 暂停和救援点击、冷却、自由试驾与教学。

日志：`builds/hud-regression.log`（全量检查）、`builds/hud-final-test.log`（最终 HUD 检查）、`builds/hud-capture.log`（实际绘制与交互）。这些是桌面引擎与模拟尺寸检查，手机和平板的真实握持、触摸体验及帧率尚未验收。

主要实现：`src/ui/race_hud.gd`、`src/ui/race_hud_surface.gd`、`assets/shaders/race_hud_surface.gdshader`、`src/platform/device_layout.gd`、`src/ui/route_minimap.gd`。图标位于 `assets/ui/race/`。

完整回归：`GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py`。

重新生成界面截图：Godot 命令行运行 `tests/test_race_hud.tscn -- --test-mode --capture`。脚本包含交互和布局断言，失败时返回非零退出码；未提供 `--capture` 时只运行检查。


## HUD 文字精简与数字排版（2026-10-14）

按用户反馈去掉常驻「方向」「加速」「回到赛道」及地图/比赛名称，操作图标保留；闪电居中，冷却时显示剩余秒数。教学提示同步改为指向闪电和回转箭头。

速度取消前导零，使用更大的等宽数字并为 km/h 单位留独立间距；排名和计时采用等宽数字，信息卡缩短高度。顶部定位图标与赛段名称重新居中，手机端保留最小文字高度及安全区。

最新实际截图：[横屏](previews/race-hud-v2/1280x720.png)、[4:3 平板](previews/race-hud-v2/1280x960.png)、[大平板](previews/race-hud-v2/1600x1200.png)、[宽屏](previews/race-hud-v2/1600x720.png)、[手机](previews/race-hud-v2/844x390.png)、[小手机](previews/race-hud-v2/667x375.png)、[冷却](previews/race-hud-v2/cooldown.png)。旧版截图保留作历史对照。

本轮运行现有 HUD 的 907 项检查，覆盖六种尺寸、三档按钮大小、模拟安全区和操作交互；日志 `builds/hud-cleanup-test.log`。未重新导出安装包，未进行移动真机验证。
