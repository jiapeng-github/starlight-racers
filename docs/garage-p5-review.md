# P5 车型资源优化与画质验证

2026-10-13（本轮于 10 月 12 日开始）。已完成探险家 A 的材质图集整理、车库均衡档修正、两车资源采样与连续切车检查。仍使用 0.4.0-dev7 工作版；Godot 按 F5 即可体验。本轮未生成新安装包，移动真机性能仍未验收。

## 保留造型并减少绘制批次

| 探险家资源 | 优化前 | 优化后 |
|---|---:|---:|
| 三角形 | 64,896 | 64,896 |
| 网格表面 | 34 | 14 |
| GLB 材质 | 15 | 3 |
| GLB 字节 | 3,097,500 | 2,441,952 |

表面数减少 58.8%，GLB 缩小约 21.2%。模型几何没有抽面：13 个节点的父子关系、变换、网格顶点和拓扑通过精确比较。材质整理为车漆图集、细节 PBR 图集、独立透明玻璃；保留独立车轮、灯具、车顶附件和备胎。

图集包含 1024×1024 车漆和四张 128×128 细节通道图。按 RGBA8 加完整 mipmap 估算约 5.67 MiB，高于原来两张简单车漆贴图约 2.67 MiB 的同口径估算。这次优化用少量贴图内存换取更少材质表面，不把它称为全面减少显存。PNG 磁盘大小不能代表 GPU 纹理内存；实际压缩、渲染目标和驱动分配另计。

当前探险家预算门槛为 70,000 三角形、14 个网格表面、3 MiB GLB；资产审计会阻止超出。贴图 RGBA8+mipmap 暂定 6 MiB 预算，当前估算在预算内。它们是桌面阶段的资源上限，移动实测后可调整。

![优化后 Godot 实际画面](previews/garage-v2/rover-a/godot-0.png)

[优化前同机位](previews/garage-v2/p5/before/godot-0.png) · [优化后背面](previews/garage-v2/rover-a/godot-180.png) · [实际旋转视频](previews/garage-v2/rover-a/godot-turntable.mp4)

固定相机前、后两张完整画面平均 RGB 绝对差约 0.21 / 255、0.22 / 255；背景占比较大，此指标仅辅助发现材质转换错误，不代表概念图还原度或所有局部细节完全一致。[几何与图像核对数据](previews/garage-v2/p5/atlas-audit.json)。

## 三档画质与桌面采样

均衡档此前在车库中开启了 4 倍 MSAA 与实时阴影，与项目画质配置不一致。现在省电档关闭 MSAA 和实时阴影；均衡档采用 2 倍 MSAA、关闭实时阴影；高档采用 4 倍 MSAA、开启实时阴影。三档均保留软接触阴影与车漆效果。

在 Apple M5、macOS、Godot 4.6.3 Compatibility、1280×960 窗口采样：

| 车型 | 画质 | 车库 3D 视口绘制调用 | 全进程纹理计数 MiB |
|---|---|---:|---:|
| 蓝色彗星 | 省电 | 37 | 48.47 |
| 蓝色彗星 | 均衡 | 37 | 64.20 |
| 蓝色彗星 | 高 | 115 | 81.38 |
| 橙色探险家 | 省电 | 23 | 50.05 |
| 橙色探险家 | 均衡 | 23 | 65.78 |
| 橙色探险家 | 高 | 63 | 82.96 |

同一优化后探险家模型，在均衡档修正前后，视口绘制调用从 63 降至 23，全进程纹理计数从约 79.33 MiB 降至 65.78 MiB。绘制调用包含引擎视口统计的额外绘制工作，与模型表面数不同。全进程纹理计数包含背景、环境、渲染目标等，不能当作单车显存。

[最终采样数据](previews/garage-v2/p5/profile.json) 同时记录热资源选车耗时和显式绘制调用的 CPU 耗时。这些数据受采集、驱动同步及桌面调度影响，不是 GPU 帧时间、冷启动加载时间或移动帧率承诺。尚未测量安装包首启峰值、持续发热及低端设备表现。

[探险家省电档](previews/garage-v2/p5/rover-battery.png) · [均衡档](previews/garage-v2/p5/rover-balanced.png) · [高档](previews/garage-v2/p5/rover-high.png)

## 验证与采集边界

连续换车 20 次后，旧车辆节点全部释放；全进程纹理计数在两车各自稳定值之间交替，没有随轮次累积。正式 UI 的六种尺寸、安全区和探险家入赛返回由独立的 P4 检查覆盖。两车缩略图已按优化后模型重新生成。

早期把车库采样与完整比赛场景创建放在同一采集进程中，退出时出现两条各 349,524 字节的 GL 纹理释放错误。增加等待没有消除；随后隔离运行车库采样和正式 UI 入赛返回，两者均无退出错误。此结果定位了复合采集路径的边界，未证明其底层原因已修复；原始诊断保留在 `builds/p5-profile.log`，不将早期结果计为无错误通过。最终检查使用独立进程，避免相互污染资源计数。

最终日志：`builds/p5-regression-final.log`、`builds/p5-profile-final.log`、`builds/p5-ui.log`、`builds/p5-atlas-audit.log`、`builds/p5-thumbnails.log`。完整回归 **716 项通过**（核心 553、友谊赛 19、车库 29、集成 85、驾驶 30）；**9 项资产审计通过**，包括两款正式车库模型及历史/场景资产。

[正式车库截图](previews/garage-v2/p4/rover-return.png) · [正式入赛截图](previews/garage-v2/p4/rover-race.png)

## 制作与复现

- [可编辑建模母版](../art/source/garage_v2/rover_a/rover-a-master.blend) 保持独立部件和原始材质。
- [未打图集运行源文件](../art/source/garage_v2/rover_a/rover-a-runtime.blend) 用于重新整理材质。
- [优化后运行源文件](../art/source/garage_v2/rover_a/rover-a-optimized.blend) 与正式 GLB 对应。
- [图集构建脚本](../tools/optimize_rover_a.py)、[优化资源清单](../art/source/garage_v2/rover_a/optimization.json)、[几何与画面对比脚本](../tools/audit_rover_atlas.py)。完整建模脚本结尾已自动执行图集整理，避免重建后退回旧材质版本。

```sh
/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/optimize_rover_a.py
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py
/Applications/Godot.app/Contents/MacOS/Godot --path . tests/profile_garage_p5.tscn -- --test-mode
/Applications/Godot.app/Contents/MacOS/Godot --path . tests/capture_garage_p4.tscn -- --test-mode
```

下一步进入 P6 打包准备：生成包含新车模与图集的 Android 测试包、更新版本和交付截图、检查 iOS 导出产物。按用户此前要求，移动设备连接不作为继续开发的条件；签名安装和真机性能单独保留。概念图比例、后灯及保险杠的进一步美术打磨仍可继续。
