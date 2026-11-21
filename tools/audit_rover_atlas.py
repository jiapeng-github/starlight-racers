"""Verify runtime packing preserves topology, transforms and the fixed-camera appearance."""
from pathlib import Path
import hashlib, json
import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT/'art/source/garage_v2/rover_a'
OUT = ROOT/'docs/previews/garage-v2/p5'

def geometry(path):
    bpy.ops.wm.open_mainfile(filepath=str(path))
    result = {}
    for obj in bpy.context.scene.objects:
        data = {'parent':obj.parent.name if obj.parent else None,
                'matrix':[list(row) for row in obj.matrix_local]}
        if obj.type == 'MESH':
            vertices = np.empty(len(obj.data.vertices)*3,dtype=np.float32)
            obj.data.vertices.foreach_get('co',vertices)
            loops = np.empty(len(obj.data.loops),dtype=np.int32)
            obj.data.loops.foreach_get('vertex_index',loops)
            data['geometry_sha256'] = hashlib.sha256(vertices.tobytes()+loops.tobytes()).hexdigest()
        result[obj.name] = data
    return result

before = geometry(SRC/'rover-a-runtime.blend')
baseline = ROOT/'builds/rover-a-before-atlas.glb'
bpy.ops.export_scene.gltf(filepath=str(baseline),export_format='GLB',export_apply=True,export_yup=True)
after = geometry(SRC/'rover-a-optimized.blend')
assert before == after, 'Geometry or wheel hierarchy changed during atlas packing'
images = []
for angle in [0,180]:
    arrays=[]
    for path in [OUT/'before'/f'godot-{angle}.png',OUT.parent/'rover-a'/f'godot-{angle}.png']:
        image = bpy.data.images.load(str(path),check_existing=False)
        arrays.append(np.array(image.pixels[:],dtype=np.float32).reshape(-1,4)[:,:3])
    delta = np.abs(arrays[0]-arrays[1])*255
    images.append({'angle':angle,'mean_absolute_rgb_255':float(delta.mean()),
                   'percent_pixels_any_channel_over_16':float(np.mean(delta.max(axis=1)>16)*100)})
    assert delta.mean() < 5, 'Atlas changed fixed-camera colors substantially; inspect captures'
report = {'geometry_and_transforms_identical':True,'node_count':len(before),'images':images,
          'before_glb_bytes':baseline.stat().st_size,'after_glb_bytes':(ROOT/'assets/garage_v2/rover-a.glb').stat().st_size,
          'scope':'Exact source geometry/transform comparison; screenshot metric covers entire fixed-camera image and is not a concept-fidelity score.'}
(OUT/'atlas-audit.json').write_text(json.dumps(report,indent=2))
print('P5_ATLAS_AUDIT',json.dumps(report))
