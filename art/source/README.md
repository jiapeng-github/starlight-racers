# 星途赛车 v0.4 原创美术源文件

本目录保留 Blender 可编辑资产，不参与 Godot 自动导入或移动端打包。

- `comet/comet.blend`：完整赛车、车轮枢轴与尾焰；贴图已打包。
- `comet/comet-body-editable.blend`：车壳细节合并前文件；后续四轮装配见完整赛车文件。
- `comet/comet-body-uv.svg`：从实际车身 UV 导出的布局图。
- `cloud_carnival/*-editable.blend`：天文台、浮岛、桥拱未按材质合并的可编辑部件。
- `cloud_carnival/*.blend`：导出用合并版本；`cloud.blend` 为云团。
- `*-manifest.json`：原创来源、模型统计和制作版本。

生成器为 `tools/build_art_v04.py`。手工修改前另存版本，避免重建覆盖。已有 `.blend1` 为本次生成/打包产生的 Blender 备份。完整说明见 `docs/design/art-production-v04.md`。

## 车库与探险家

`garage/` 包含 `workshop_v1-editable.blend` 分件展厅、合并导出版本及 `rover_v1.blend`。运行 `tools/build_garage_art.py` 可重建；无外部贴图依赖。

## 车库重制源文件

`garage_v2/comet/` 保存已确认方向的 P1 赛车源与离线展示场景，`garage_v2/workshop/` 保存 P2 工坊母版及光照/相机参数。分别用 `tools/build_comet_p1.py` 和 `tools/build_workshop_p2.py` 重建；生成器会覆盖对应输出，手工修改前另存版本。参见 `docs/garage-p1-review.md` 与 `docs/garage-p2-review.md`。

## 云端嘉年华第二轮精修

`cloud_refined/` 保存 18 件场景资产的分件 `.blend` 和 `manifest.json`，正式运行模型在 `assets/models/cloud_refined/`。主生成器为 `tools/build_cloud_refined.py`，建筑与自然模块分别为 `tools/cloud_refine_architecture.py` 和 `tools/cloud_refine_nature.py`。

源文件保存于合并与顶点 AO 烘焙之前，包含已打包的色彩图集；运行生成器才会重新烘焙最终 GLB 的顶点明暗。重新生成会覆盖对应输出，请先另存手工修改版本。原 C0–C5 的 `cloud_polish/` 源文件保留。实际画面与统计见 `docs/cloud-refined-review.md`。
