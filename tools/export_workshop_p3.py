"""Export only the fixed P2 podium and bounded HDR lighting for realtime review."""
from pathlib import Path
import bpy, numpy as np, json, shutil
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/garage_v2/workshop'; OUT.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'art/source/garage_v2/workshop/workshop-p2-master.blend'))
bpy.ops.object.select_all(action='DESELECT')
selected=[]
for ob in bpy.context.scene.objects:
    if ob.name.startswith(('Display platform','Platform rim','Platform light strip')):
        ob.select_set(True);selected.append(ob.name)
# The procedural marble cannot survive GLTF; use a quiet ivory top for this runtime sample.
mat=bpy.data.materials.get('P2 marble floor')
if mat:
    bsdf=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    for socket in ['Base Color','Normal']:
        for link in list(bsdf.inputs[socket].links):mat.node_tree.links.remove(link)
    bsdf.inputs['Base Color'].default_value=(.76,.71,.62,1)
# Apply bevels before joining; preserve each material while reducing node overhead.
for ob in list(bpy.context.selected_objects):
    bpy.context.view_layer.objects.active=ob
    for mod in list(ob.modifiers):bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
bpy.ops.object.join()
bpy.context.object.name='PlatformP3'
bpy.ops.export_scene.gltf(filepath=str(OUT/'platform-p3.glb'),export_format='GLB',use_selection=True,export_apply=True,export_yup=True)
source=ROOT/'art/renders/garage_v2/workshop'
for dim in ['1600x1200','1600x900','1600x720']:
    shutil.copy2(source/f'{dim}-background.png',OUT/f'{dim}-background.png')
im=bpy.data.images.load(str(source/'workshop-lighting.exr'),check_existing=False)
pixels=np.array(im.pixels[:],dtype=np.float32).reshape(-1,4)
maximum=float(pixels[:,:3].max())
# Suppress the tiny sun disk from Nishita: direct illumination comes from runtime lights.
# Preserve hue by scaling RGB together, keeping a scene-linear HDR reference.
peak=pixels[:,:3].max(axis=1)
pixels[:,:3]*=np.minimum(1,8/np.maximum(peak,1e-8))[:,None]
im.pixels.foreach_set(pixels.ravel());im.file_format='OPEN_EXR';im.filepath_raw=str(OUT/'workshop-reflection.exr');im.save()
(OUT/'export-report.json').write_text(json.dumps({'platform_objects':selected,'hdr_source_peak':maximum,'hdr_peak_limit':8,'marble':'constant ivory runtime approximation','source':'P2 workshop master; original project assets'},indent=2))
print('P3_EXPORT_COMPLETE')
