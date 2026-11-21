# 正式驾驶相机修复与两车型构图

2026-10-15。已接入正常比赛；停止旧运行窗口，重新按 F5 启动即可体验。保持默认「均衡」画质与车辆原有模型、碰撞尺寸和驾驶参数。

## 修复内容

1. **消除无遮挡时的持续靠近。** 旧避障逻辑在球形扫描没有命中物体时也缩短 1.5% 的镜头臂，叠加每帧平滑后使动态距离小于静态截图距离。现在无遮挡直接返回完整目标位置，仅真实碰撞时保留 5 厘米安全余量。
2. **按车型设置构图。** 两车共享 56° 垂直视野角、16° 基本俯视角、4.5 米前视距离及跟随响应；蓝色彗星跟随距离 7 米、观察高度 0.8 米，橙色探险家分别为 8.2 米和 1 米。跟随距离指水平方向，实际相机到车辆原点的空间距离还包括高度。参数在比赛初始化时应用，不随车速缩放；转弯平滑与必要避障仍保留。
3. **隔离历史脚本。** 完整导入回归发现 `art/archive/cloud-c0-c5/cloud_scenery.gd` 与生产脚本重复声明 `CloudScenery`，类缓存曾指向历史脚本。已通过 `art/archive/.gdignore` 排除备份目录，并验证注册路径回到 `res://src/world/cloud_scenery.gd`。新增三个画质下的生产脚本路径检查，防止重新导入后又加载旧布景。

第三项是本轮验证额外查出的画面不一致来源：之前仅从相机与画质解释差异并不完整。原历史文件保留，但不再参与工程导入。

## 默认画质下的实际驾驶截图

所有新图均为 Godot Compatibility「均衡」：85% 3D 渲染比例、2× MSAA、关闭实时阴影。每个赛段从指定位置开始，通过测试转向输入驱动真实赛车物理 **156 帧 / 2.6 秒**后截取；相机持续运行，没有冻结相机或手工摆拍。此测试转向不属于产品自动驾驶功能。

![橙色探险家，启航段实际驾驶](previews/driving-camera/after/rover-1280x720-00.png)

![蓝色彗星，天文台段实际驾驶](previews/driving-camera/after/comet-1280x720-42.png)

| 车型/画幅 | 修复前 | 修复后 |
|---|---|---|
| 探险家，1280×720，启航段 | [前](previews/driving-camera/before/rover-1280x720-00.png) | [后](previews/driving-camera/after/rover-1280x720-00.png) |
| 彗星，1280×720，启航段 | [前](previews/driving-camera/before/comet-1280x720-00.png) | [后](previews/driving-camera/after/comet-1280x720-00.png) |
| 探险家，1280×960，花园段 | [前](previews/driving-camera/before/rover-1280x960-66.png) | [后](previews/driving-camera/after/rover-1280x960-66.png) |
| 彗星，1280×960，花园段 | [前](previews/driving-camera/before/comet-1280x960-66.png) | [后](previews/driving-camera/after/comet-1280x960-66.png) |
| 探险家，844×390，风车段 | [前](previews/driving-camera/before/rover-844x390-79.png) | [后](previews/driving-camera/after/rover-844x390-79.png) |
| 彗星，844×390，风车段 | [前](previews/driving-camera/before/comet-844x390-79.png) | [后](previews/driving-camera/after/comet-844x390-79.png) |

前后各 24 张：两辆车 × 三画幅 × 启航/天文台/花园/风车四赛段。手机图含模拟安全区。前后截图使用相同驾驶流程；最终图还包含历史脚本隔离修复，因此不作为纯相机或色彩的单变量对照。原始记录：[修复前](previews/driving-camera/before/capture.json)、[修复后](previews/driving-camera/after/capture.json)。最终记录包含实际场景脚本路径。

## 整圈与稳定性验证

- **2,042 项检查、27 个模型审计通过**。核心 553、友谊赛 19、车库 30、集成 93、驾驶 31、相机构图 8、扩建路线 163、云端场景 238、HUD 907。
- 两辆车各完成一圈真实物理驾驶，零救援。每 15 个物理帧投影一次可见模型网格包围盒，检查整车在画面内及前方留白，共 492 次采样。
- 彗星保守包围框底部最靠近屏幕底边时仍留 **6.0%** 高度；探险家仍留 **7.5%**。这些是网格包围盒角点的保守投影，不是逐像素轮廓或实际车身面积。
- 两车分别经过 20 秒无遮挡平移相机更新，与 snap 后偏移的误差小于 2 毫米。物理障碍前的相机收缩、清除障碍后的完整距离恢复检查通过。
- 原有两车/辅助驾驶/加速配置的双圈回归保持通过；三种画幅截图未发现主车裁切或操作控件遮挡主车。

[整圈构图数据](previews/driving-camera/framing-metrics.json)。完整日志：`builds/driving-camera-regression.log`；截图日志：`builds/driving-camera-after.log`。

## 文件与复查

- [相机实现](../src/vehicle/chase_camera.gd)、[车型参数定义](../src/content/vehicle_definition.gd)、[比赛接入](../src/race/race_session.gd)
- [彗星参数](../content/vehicles/comet.tres)、[探险家参数](../content/vehicles/rover.tres)
- [整圈构图测试](../tests/test_camera_framing.gd)、[实际驾驶截图](../tests/capture_driving_camera.gd)

```bash
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py
/Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 res://tests/capture_driving_camera.tscn -- --test-mode
```

本轮未修改用户保存的画质设置，也未重新调色。均衡档仍没有实时阴影，不能把此前高画质展示图当作默认画质保证。伙伴贴近镜头时姓名标牌偏大是独立的界面问题，尚未在本轮调整。移动真机性能与握持体验继续待测，本轮没有导出新安装包。
