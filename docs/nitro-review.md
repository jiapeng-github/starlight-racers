# 两车氮气效果优化

2026-10-18。已接入正式比赛；重新 F5 启动，点击闪电按钮或按空格体验。沿用高画质、60 帧上限及此前校准的驾驶相机。

## 实际动态效果

- [蓝色彗星：8 秒实际驾驶短片](previews/nitro/comet.mp4)
- [橙色探险家：8 秒实际驾驶短片](previews/nitro/rover.mp4)

两段视频均由 Godot 真实物理驾驶画面直接编码，无后期合成。1280×720、20 FPS、无声音；游戏按 60 Hz 物理运行，每 3 帧截取一次。测试转向沿赛道行驶，在第 2.5 秒发送一次正常加速请求，完整展示启动、持续喷射、结束与冷却，两车均零救援。原始帧索引见 [capture.json](previews/nitro/capture.json)，帧数、分辨率与解码验证见 [video-audit.json](previews/nitro/video-audit.json)。

![彗星实际氮气喷射](previews/nitro/comet-210.png)

![探险家实际氮气喷射](previews/nitro/rover-210.png)

## 实现

- 固定亮块替换为双层锥形喷流：蓝青外焰、浅色核心、柔和喷口光晕与少量尾流光点。
- 彗星使用较细的蓝色尾焰；探险家使用更宽的青色喷流，并补充两个实体金属喷口圈。挂点来自各车的原始排气口与 BoostSocket。
- 约 0.1 秒渐入、轻微长度脉动、约 0.2 秒淡出，视觉时钟跟随赛车物理暂停。每车固定复用 12 个光点实例，反复使用不新增节点。
- 喷射期间闪电按钮与速度表显示青色，结束后才显示灰色冷却倒计时，避免刚启动就被误认为进入不可用状态。
- 调整透明混合与核心绘制顺序，避免明亮路面上整团过曝；缩短尾焰，保留屏幕底部空间。

加速倍率、持续时间、冷却时间、驾驶音效和相机参数保持原值。本轮优化的是视觉与状态反馈。

## 验证

- **1,919 项检查、27 个模型审计通过**。新增 30 项氮气检查覆盖两车渐入/淡出、暂停恢复、冷却拒绝重复触发、救援、停止及反复使用无残留。
- 车库、比赛、相机整圈构图、触控、双圈驾驶和 HUD 回归通过。日志：`builds/nitro-regression.log`。
- 两段 MP4 均重新解码，验证各 160 帧、1280×720，检查首、中、尾画面。
- 手机横屏 844×390 加模拟安全区： [彗星](previews/nitro/phone/comet-210.png)、[探险家](previews/nitro/phone/rover-210.png)。两车车身、尾焰和操作键可见；这是桌面尺寸模拟，移动真机帧率与温升仍待验证。

## 文件

- [尾焰组件](../src/vehicle/nitro_jet.gd)、[两车控制器](../src/vehicle/comet_controller.gd)、[尾焰材质](../assets/shaders/nitro_jet.gdshader)、[光晕材质](../assets/shaders/nitro_glow.gdshader)
- [氮气回归](../tests/test_nitro.gd)、[实际驾驶捕获](../tests/capture_nitro.gd)、[视频编码和解码检查](../tools/encode_nitro_review.py)

```bash
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 res://tests/capture_nitro.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 res://tests/capture_nitro.tscn -- --test-mode --phone
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/encode_nitro_review.py
```
