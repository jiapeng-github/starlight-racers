# 车库场景与界面精修

## 2026-10-24：正式车库布局优化

根据最新试玩截图，移除会遮住比赛模式的原生地图下拉菜单。点击整张赛道卡片打开独立选图面板；两张地图都有预览、名称和选中状态，选择后立即返回。关闭、Escape 和 Android 返回键取消选择；弹层阻挡底层操作，键盘方向焦点留在弹层内。

右侧按车型标题、五项属性、赛道、比赛模式、辅助驾驶、出发按钮排列，增加地图画面高度和区域间距。车型卡片按实际文字宽度计算字号，4:3 平板保留完整名称；车库标识增加右侧留白。手机保留独立属性入口和至少 44 像素的主要操作目标。

展示相机固定位置，缓存每辆车完整旋转范围，防止转到侧面后缩放窗口改变展示比例或让车体越过边界。正式比赛中的相机、车辆尺寸和驾驶参数保持原有行为。

以下为 Godot 正式入口的实际运行截图，背景和云端赛道缩略图使用已制作的插画资产，车辆、展台和交互控件实时运行：

![正式车库 1280×720](previews/garage-redesign/comet-layout-1280x720.png)

[探险家 4:3 平板](previews/garage-redesign/rover-layout-1280x960.png) · [手机安全区](previews/garage-redesign/rover-layout-667x375.png) · [独立选图面板](previews/garage-redesign/map-picker-667x375.png)

验证覆盖 1280×720、1280×960、1600×1200、1600×720、844×390、667×375 两车型；手机模拟左 36、右 24 像素安全区。完整回归 4,610 项、27 项模型审计通过；随后补充独立于存档的辅助驾驶切换断言，最终图形界面车库验收 1,744 项通过、0 失败。检查控件边界、名称、96 组旋转角度、旋转后缩放复位、选图取消与遮挡、键盘焦点、返回键、选车、真实入赛地图和返回保留选择。日志为 `builds/garage-layout-regression.log` 和 `builds/garage-layout-capture.log`；移动真机验证仍按此前约定暂缓，本轮未生成新安装包。

停止旧运行窗口，Godot 按 **F5** 查看。重现截图：

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 tests/test_garage_redesign.tscn -- --test-mode --capture
```

主要文件：`src/app.gd`、`src/ui/garage_layout.gd`、`src/ui/garage_map_dialog.gd`、`src/ui/workshop_preview.gd`、`tests/test_garage_redesign.gd`。

## 2026-10-13：上一轮布局记录

2026-10-13。根据用户提供的运行截图，调整正式车库的视觉层级、展示构图、展台材质和自适应布局。Godot 打开 `project.godot` 后按 F5 即可看到；仍为 dev7 工作版，本轮没有生成安装包。

## Godot 实际画面

![优化后的正式车库](previews/garage-v2/layout-polish/1280x720.png)

[优化前同尺寸](previews/garage-v2/layout-polish/before/1280x720.png) · [4:3 平板](previews/garage-v2/layout-polish/1280x960.png) · [大平板](previews/garage-v2/layout-polish/1600x1200.png) · [宽屏](previews/garage-v2/layout-polish/1600x720.png)

[手机](previews/garage-v2/layout-polish/844x390.png) · [窄屏手机](previews/garage-v2/layout-polish/667x375.png) · [探险家](previews/garage-v2/layout-polish/rover-1280x720.png) · [探险家手机](previews/garage-v2/layout-polish/rover-667x375.png)

以上为引擎实际截图，不是概念图或离线合成图。

## 本轮调整

- 缩小顶部车库标识，将左转、右转、复位与自动展示移入下方选车区，给车顶和窗景留出空间。
- 默认保持正面四分之三视角；用户打开自动展示后才旋转。拖动、左右旋转、复位和切车功能保留。
- 车型名称与说明放入浅色底板，去掉粗重描边；选车卡片采用浅青色选中底和青色边框，避免大面积实心青色抢占主体。
- 地图图片与下拉选择合并为圆角卡片，模式选择改为轻量分段按钮。出发按钮独立固定，常用尺寸下无需滚动；仍保留滚动容器作为特殊尺寸下的回退。
- 平板限制出发面板的最大高度，避免过大的空白；手机隐藏地图图片和次要说明，保留至少 44 像素高的主要触控按钮。
- 车辆和展台按左侧可用区域居中，4:3 平板适当缩小展示规模，减少展台被右侧面板遮挡。
- 增加柔和补光，展台改为象牙色石材、低对比纹理和弱环境反射，保留轮胎接触阴影。车模几何与驾驶参数未改变。
- 车型缩略图按本轮灯光重新生成。

## 验证

完整回归 **717 项通过**：核心 553、友谊赛 19、车库 30、集成 85、驾驶 30；另 **9 项资产审计通过**。包括真实鼠标拖动、第二指不接管、失焦清理、切车、复位、启动比赛和返回保留选择。

两款车型覆盖 1600×1200、1280×960、1280×720、1600×720、844×390、667×375。手机模拟左 36、右 24 像素安全区；检查关键控件边界、名称与旋转操作不相交、出发内容不需要纵向滚动，并保留设置和入赛返回截图。[布局检查记录](previews/garage-v2/layout-polish/audit.json)。

日志：`builds/garage-polish-regression.log`、`builds/garage-polish-capture.log`、`builds/garage-polish-thumbnails.log`。本轮为桌面尺寸模拟，未增加移动真机性能结论；地图场景和车型本身的进一步美术精修不在本轮完成范围内。

## 主要文件

- [garage_layout.gd](../src/ui/garage_layout.gd)：安全区、画幅、面板和选车区布局。
- [app.gd](../src/app.gd)：地图组合卡、选车交互、默认静止视角。
- [garage_style.gd](../src/ui/garage_style.gd)：颜色、边框、阴影与选中状态。
- [workshop_preview.gd](../src/ui/workshop_preview.gd)：展示构图和补光。
- [workshop_podium.gdshader](../assets/shaders/workshop_podium.gdshader)：实时展台石材。
- [rounded_preview.gdshader](../assets/shaders/rounded_preview.gdshader)：地图图片圆角。

复现截图：

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . tests/capture_garage_p4.tscn -- --test-mode --capture-out=docs/previews/garage-v2/layout-polish
```

下一步仍可进入 P6 安装包与 iOS 导出准备；当前这轮界面调整已进入正式 F5 入口。
