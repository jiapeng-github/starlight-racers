"""Extend architecture in editable 3D source and render clean P3 plates."""
from pathlib import Path
import bpy, math, json
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'art/source/garage_v2/workshop/workshop-p2-master.blend'))
s=bpy.context.scene
prefixes=('Window parapet','Window stone pier','Pier teal inset','Arched window surround','Arch masonry','Window sill','Brass window upright','Brass window transom')
def local_center_x(ob):
 corners=[ob.matrix_basis @ Vector(c) for c in ob.bound_box]
 return (min(v.x for v in corners)+max(v.x for v in corners))*.5
module=[o for o in s.objects if o.name.startswith(prefixes) and -11.5<local_center_x(o)<-7.1]
assert len(module)>30,len(module)
for shift in [-4.2,-8.4]:
 for ob in module:
  new=ob.copy();new.data=ob.data.copy();s.collection.objects.link(new);new.location.x+=shift;new.name='P3 extension '+ob.name
# Preserve the complete review source; render only the clean architecture layer.
source=ROOT/'art/source/garage_v2/workshop/workshop-p3-refined.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(source))
car=bpy.data.objects['Car placement']
for ob in s.objects:
 ancestor=ob
 while ancestor.parent:ancestor=ancestor.parent
 if ancestor==car or ob.name.startswith(('Display platform','Platform rim','Platform light strip')):ob.hide_render=True
s.cycles.samples=48;s.cycles.use_denoising=True
s.render.image_settings.file_format='PNG';s.render.image_settings.color_mode='RGBA'
s.render.resolution_percentage=100
cam=s.camera
for w,h in [(1600,1200),(1600,900),(1600,720)]:
 s.render.resolution_x=w;s.render.resolution_y=h
 base=Vector((4,7,2.9));target=Vector((0,0,.3))
 cam.location=base;cam.rotation_euler=(target-base).to_track_quat('-Z','Y').to_euler()
 offset=2*8.36*math.tan(math.radians(43)/2)*(w/h)*.145
 cam.location=base+cam.rotation_euler.to_matrix()@Vector((offset,0,0))
 s.render.filepath=str(ROOT/f'assets/garage_v2/workshop/{w}x{h}-background.png')
 bpy.ops.render.render(write_still=True)
print('P3_BACKGROUND_REFINED',len(module)*2)
