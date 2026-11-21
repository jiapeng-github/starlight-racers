"""Validate P2 image dimensions, HDR values, saved camera and car placement in Blender."""
import bpy,sys,json,math,hashlib
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'art/renders/garage_v2/workshop';errors=[];images=[]
for w,h in [(1600,1200),(1600,900),(1600,720)]:
    pair=[]
    for kind in ['reference','background']:
        path=OUT/f'{w}x{h}-{kind}.png'
        img=bpy.data.images.load(str(path));pixels=np.array(img.pixels[:],dtype=np.float32)
        if list(img.size)!=[w,h]:errors.append('Wrong dimensions: '+path.name)
        if not np.isfinite(pixels).all():errors.append('Nonfinite pixels: '+path.name)
        pair.append(pixels)
        images.append({'file':path.name,'size':list(img.size),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
    if np.array_equal(pair[0],pair[1]):errors.append('Background identical to reference')
hdr=bpy.data.images.load(str(OUT/'workshop-lighting.exr'));values=np.array(hdr.pixels[:],dtype=np.float32)
if list(hdr.size)!=[1024,512] or not np.isfinite(values).all():errors.append('Invalid environment reference')
result={'images':images,'environment':{'size':list(hdr.size),'min':float(values.min()),'max':float(values.max())},'errors':errors}
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'art/source/garage_v2/workshop/workshop-p2-master.blend'))
scene=bpy.context.scene;camera=scene.camera
result['camera']={'sensor_fit':camera.data.sensor_fit,'position_blender':list(camera.location),'fov_y_degrees':math.degrees(2*math.atan(camera.data.sensor_height/(2*camera.data.lens)))}
if abs(result['camera']['fov_y_degrees']-43)>.001:errors.append('Camera FOV mismatch')
car=bpy.data.objects['Car placement']
if abs(car.scale.x-1.16)>.0001 or abs(car.location.z-.174)>.0001:errors.append('Car placement mismatch')
if not all(not ob.hide_render for ob in scene.objects if ob.name.startswith('Display platform')):errors.append('Saved master has hidden platform')
result['scope']='Offline assets and saved source, not Godot fidelity or mobile performance'
p=ROOT/'docs/previews/garage-v2/p2/output-audit.json';p.write_text(json.dumps(result,indent=2)+'\n')
print('P2_AUDIT',json.dumps(result))
if errors:raise RuntimeError(str(errors))
