"""Export the authored body UV topology as an inspectable SVG, without raster editing."""
import bpy
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'art/source/comet/comet-body-editable.blend'))
obj=bpy.data.objects['Body'];uv=obj.data.uv_layers.active.data
paths=[]
for face in obj.data.polygons:
    points=['%.2f,%.2f'%(32+uv[i].uv.x*960,32+(1-uv[i].uv.y)*960) for i in face.loop_indices]
    paths.append('<polygon points="'+' '.join(points)+'"/>')
svg='<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1060" viewBox="0 0 1024 1060"><rect width="1024" height="1060" fill="#122333"/><rect x="32" y="32" width="960" height="960" fill="#1f4056"/><g fill="none" stroke="#72c5d2" stroke-width="0.6">'+''.join(paths)+'</g><text x="32" y="1034" font-family="sans-serif" font-size="22" fill="#eaf5ff">COMET BODY UV · U circumference / V length</text></svg>'
(ROOT/'art/source/comet/comet-body-uv.svg').write_text(svg)
print('UV LAYOUT EXPORTED:',len(paths),'polygons')
