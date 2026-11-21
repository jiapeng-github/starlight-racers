# 游戏开始界面

交付日期：2026-11-01。

正常启动先显示「星途赛车」开始页，点击金色「开始游戏」按钮后淡入原有车库；电脑也可按 Enter 或空格进入。比赛结束后的返回路径仍直接进入车库。

## 视觉与交互

- 两辆主角赛车、云端长桥与远处雪山组成专用背景插画；标题、星形标志和按钮是独立 Godot UI，可按设备尺寸调整。
- 宽屏采用左侧标题和按钮，4:3 平板将按钮居中置于底部，保留两辆赛车的展示空间。
- 右上角声音按钮控制现有全局静音，设置写入本地存档；开始页沿用车库配乐，进入车库时连续播放。
- 开始按钮有重复点击保护，过渡期间显示「车库准备中…」；加载完成后释放整个开始页。竖屏显示横置提示。
- 遵循设备安全区；声音按钮不小于 48 个逻辑像素，开始按钮不小于 56 个逻辑像素高。无鼠标悬浮提示。

开始页使用 2D 插画，车库保留现有实时 3D 车型展示。插画不作为赛道实时渲染效果的验收截图。

## 运行与代码

1. 用 Godot 打开 `project.godot`。
2. 停止旧运行窗口，按 **F5**，点击「开始游戏」。
3. 在车库选车、选赛道和比赛方式，点击「出发！」。

项目默认入口已改为 [`scenes/main.tscn`](../scenes/main.tscn)，由 [`src/game_entry.gd`](../src/game_entry.gd) 管理开始页到车库的过渡；界面实现为 [`src/ui/start_screen.gd`](../src/ui/start_screen.gd)。直接 F6 运行旧的 `scenes/app.tscn` 仍会进入车库，用于开发调试。

## 检查与实际画面

开始页专项在 headless 和 macOS 原生图形窗口中均通过 **111 项检查**：启动入口、点击和键盘进入、重复点击、静音、存档保留、开始页释放、车库出发及比赛返回。

全量 `tools/check.py` 通过 **12,029 项功能检查、48 项资源审计**，无错误或警告。原始日志位于 `builds/start-screen/full-check.log`；原生专项日志位于 `builds/start-screen/native.log`。

布局覆盖 1280×720、1280×960、1600×1200、1600×720、844×390、667×375 和 390×844；手机横屏另模拟侧边 44 像素、底部 21 像素安全区。覆盖控件边界、文字完整性、按钮尺寸和遮挡。

这些是桌面模拟尺寸与 macOS 原生渲染验证；本轮未连接 Android / iOS 真机。截图由实际 Godot 界面生成，采集工具在窗口被遮挡时显式请求绘制，避免保存旧帧。

![16:9 开始页](previews/start-screen/start-1280x720.png)

![4:3 平板布局](previews/start-screen/start-1280x960.png)

![手机横屏安全区布局](previews/start-screen/start-844x390.png)

复现专项：

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 res://tests/test_start_screen.tscn -- --test-mode
```

加入 `--capture` 并移除 `--headless`、`--fixed-fps 60` 可重建上述截图。专项使用独立测试存档，已纳入 `tools/check.py`。

## 图像制作记录

- 生成方式：内置 `image_gen`；未使用 API / CLI 备用方案。
- 游戏使用的原图：[`assets/ui/title_screen/adventure-panorama-v1.png`](../assets/ui/title_screen/adventure-panorama-v1.png)。
- 完整提示词：[`docs/previews/start-screen/art-prompt.txt`](previews/start-screen/art-prompt.txt)。
- 图像不含标题或按钮文字，导入后使用原生控件叠加，便于后续修改文案和适配尺寸。
