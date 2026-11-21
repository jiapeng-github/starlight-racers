"""Make .blend deliveries self-contained; geometry/export files are not changed."""
import bpy
from pathlib import Path
root=Path(__file__).resolve().parents[1]
for file in sorted((root/'art/source').rglob('*.blend')):
    bpy.ops.wm.open_mainfile(filepath=str(file))
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(file))
    print('PACKED SOURCE',file.name)
