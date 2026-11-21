# 本地性能采样

v0.4.0-dev1 新增，仅在 Godot 编辑器/调试构建中显示。默认关闭，不上传数据。

## 使用

1. 车库向下滚动，勾选「开发测试：记录本地性能报告」，选择地图、车辆、画质和辅助模式后开始。
2. 连续驾驶，按设备验收要求运行 20 分钟；需要更长测试时可持续重试。
3. 暂停菜单可点「保存性能报告」。完赛、返回车库、再次挑战和正常退出也保存，每一场单独一个文件。
4. 文件位于 `user://perf_reports/race-*.json`。控制台 `PERF REPORT:` 会打印实际绝对路径。强制终止或系统杀进程不能保证执行退出回调，长测时应手动保存快照。

桌面可以在启动参数末尾添加 `-- --profile` 默认开启采样。自动化使用 `--test-mode` 时写入工程 `.godot/perf_reports/`，不修改玩家资料。

Android 调试包可在授权设备上用 `adb shell run-as com.family.starlightracers ls -R files` 查找报告，再按实际路径用 `adb exec-out run-as com.family.starlightracers cat <报告相对路径>` 导出。iOS 由 Xcode 下载应用容器读取；本轮尚无签名真机，容器获取未实测。

## 指标含义

- `metadata` 包含构建版本、引擎、设备型号/系统、GPU、渲染器、画质、3D 比例、帧率上限、视口/安全区、地图/车辆修订、辅助/教学状态和同步加载耗时。不采集设备唯一 ID。
- 从单调时钟测量两次 `_process` 的间隔，包括调度等待，**不是 GPU 渲染耗时**。每个阶段单独统计，跨阶段间隔不计入驾驶。
- `countdown` 为发车倒计时；前 5 秒实际驾驶为 `warmup`；之后为 `driving`；暂停及恢复倒计时为 `paused`；结算为 `finished`。预热期间暂停不累积预热驾驶时长。
- `frames`、平均值、最小/最大值及超过 33.34 ms / 50 ms 的数量使用原始间隔。P50/P95/P99 来自固定容量直方图，上取整到 0.25 ms；≥2000 ms 的极慢帧显式记录溢出，相应分位数返回 `null`，不截断伪装正常。
- 内存是约每秒采样的 Godot 静态分配高水位，**不是系统常驻内存或显存**；温度和系统内存没有采集时为 `null`。
- `benchmark_eligible=false` 表示 headless、固定模拟帧率或测试夹具，不能用于设备达标判断。即使为 `true`，仍须满足固定路线、设备/画质记录和 20 分钟持续运行条件，不能仅据此宣称达标。
- 报告按场次累计；一次短场次不能证明 20 分钟稳定性。记录完整连续测试时段的多个场次与设备观察。

## 开发验证

```bash
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot python3 tools/check.py
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tests/profile_smoke.tscn -- --test-mode
```

第二条使用实际桌面渲染和真实时钟，验证预热/驾驶/暂停分段；它是短时开发验证，不作为性能成绩。

## Android 辅助工具（未进行真机验收）

```bash
python3 tools/mobile_test.py devices
python3 tools/mobile_test.py inspect
python3 tools/mobile_test.py install
python3 tools/mobile_test.py launch
python3 tools/mobile_test.py collect --output builds/device-reports/session-01
python3 tools/mobile_test.py summarize builds/device-reports/session-01/race-*.json
```

多设备时在子命令前添加 `--serial <设备序列号>`。安装保留存档；采集只读取本应用性能报告，已有文件不覆盖。汇总逐场输出，不平均多个 P95；短场、桌面、测试夹具或溢出采样均不判为达标。即使单场帧时间符合预算，温升、触控、路线覆盖和儿童试玩仍需人工核对。
