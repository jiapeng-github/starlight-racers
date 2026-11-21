"""P2 offline workshop sample with the approved P1 car and a matched P0 camera.
Original scene geometry. Run with Blender -b -P tools/build_workshop_p2.py -- quick.
"""
import sys,math,json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_art_v04 import *
SRC=ROOT/'art/source/garage_v2/workshop';OUT=ROOT/'art/renders/garage_v2/workshop'
for p in [SRC,OUT]:p.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'art/source/garage_v2/comet/comet-p1-review-studio.blend'))
scene=bpy.context.scene
for obj in list(scene.objects):
    if obj.type in {'LIGHT','CAMERA'} or obj.name=='Studio floor':bpy.data.objects.remove(obj,do_unlink=True)
car_objects=list(scene.objects)
car_root=bpy.data.objects.new('Car placement',None);scene.collection.objects.link(car_root)
for obj in car_objects:
    if obj.parent is None:obj.parent=car_root
car_root.scale=(1.16,)*3;car_root.location=xyz((0,.174,0))
def material(name,hex,metal=0,rough=.5,emission=0):
    mat=bpy.data.materials.new(name);mat.use_nodes=True;nodes=mat.node_tree.nodes;nodes.clear()
    bsdf=nodes.new('ShaderNodeBsdfPrincipled');bsdf.name='Principled BSDF'
    output=nodes.new('ShaderNodeOutputMaterial');mat.node_tree.links.new(bsdf.outputs['BSDF'],output.inputs['Surface'])
    bsdf.inputs['Base Color'].default_value=color(hex);bsdf.inputs['Metallic'].default_value=metal;bsdf.inputs['Roughness'].default_value=rough
    bsdf.inputs['Coat Weight'].default_value=.22 if metal>.1 else .05
    if emission:bsdf.inputs['Emission Color'].default_value=color(hex);bsdf.inputs['Emission Strength'].default_value=emission
    mat.diffuse_color=color(hex);return mat
ivory=material('P2 warm lime plaster','ecddc3',0,.72)
cream=material('P2 porcelain trim','fff0d6',.08,.36)
teal=material('P2 deep teal enamel','216a78',.25,.29)
gold=material('P2 satin brass','dcac55',.7,.3)
wood=material('P2 warm oak','b78353',0,.43)
dark=material('P2 navy recess','142e40',.1,.60)
leaf=material('P2 green leaves','557e50',0,.65)
rubber=material('P2 spare rubber','293039',0,.82)
cloudmat=material('P2 clouds','f8f5ed',0,1)
cloudmat.node_tree.nodes['Principled BSDF'].inputs['Subsurface Weight'].default_value=.15
lightmat=material('P2 warm strip diffuser','ffdfa0',0,.28,3)
stone=material('P2 marble floor','e3d8c5',.05,.30)
# Gentle stone variation, deliberately quieter than the vehicle paint.
nodes=stone.node_tree.nodes;links=stone.node_tree.links;bsdf=nodes['Principled BSDF']
noise=nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=3.0;noise.inputs['Detail'].default_value=3
ramp=nodes.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].position=.25;ramp.color_ramp.elements[0].color=color('c8bba5');ramp.color_ramp.elements[1].position=.75;ramp.color_ramp.elements[1].color=color('f3ead9')
links.new(noise.outputs['Fac'],ramp.inputs['Fac']);links.new(ramp.outputs['Color'],bsdf.inputs['Base Color'])
bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.08;bump.inputs['Distance'].default_value=.018;links.new(noise.outputs['Fac'],bump.inputs['Height']);links.new(bump.outputs['Normal'],bsdf.inputs['Normal'])
# Environment is aligned to the camera; positive local X is the left of the composition.
env_start=set(scene.objects)
box('Room subfloor',(0,-.82,1),(36,.20,32),ivory)
for x in range(-16,18,2):
    for z in range(-9,16,2):box('Marble tile',(x,-.707,z),(1.985,.028,1.985),stone,.012)
# True open arched windows, with fitted masonry above each arch.
for x in [-9.3,-5.1,-.9,3.3,7.5,11.7]:
    box('Window parapet',(x,-.04,4.8),(4.2,1.3,.34),ivory,.04)
    for sign in [-1,1]:
        box('Window stone pier',(x+sign*2.0,2.0,4.8),(.32,4.1,.5),cream,.05)
        box('Pier teal inset',(x+sign*2.02,1.7,4.49),(.10,2.9,.06),teal,.015)
    for radius,thickness,mat in [(1.94,.14,cream),(1.75,.028,gold)]:
        tube('Arched window surround',[(x+math.cos(math.pi*i/64)*radius,2.05+math.sin(math.pi*i/64)*radius,4.72) for i in range(65)],thickness,mat,sides=12)
    for i in range(32):
        a=math.pi*i/32;b=math.pi*(i+1)/32
        xa=x+math.cos(a)*1.94;xb=x+math.cos(b)*1.94
        mesh('Arch masonry',[(xa,2.05+math.sin(a)*1.94,4.87),(xb,2.05+math.sin(b)*1.94,4.87),(xb,7,4.87),(xa,7,4.87)],[(0,1,2,3)],ivory,smooth=False)
    box('Window sill',(x,.62,4.6),(3.8,.15,.66),cream,.055)
    box('Brass window upright',(x,2.2,4.77),(.045,3.1,.06),gold,.015)
    box('Brass window transom',(x,2.04,4.77),(3.72,.045,.06),gold,.015)
# Workshop furniture on left; small repeated details provide readable scale.
for x in [3.3,4.7,6.1]:
    box('Cabinet shell',(x,-.10,3.8),(1.32,1.1,.78),teal,.045)
    box('Workbench oak top',(x,.49,3.8),(1.42,.10,.87),wood,.035)
    for y in [-.44,-.15,.14]:
        box('Drawer face',(x,y,3.385),(1.17,.235,.035),teal,.022)
        box('Drawer inset',(x,y,3.356),(1.03,.17,.015),dark,.012)
        box('Drawer brass pull',(x,y+.015,3.32),(.30,.025,.035),gold,.008)
    for dx in [-.51,.51]:cylinder('Cabinet foot',(x+dx,-.68,3.6),.055,.1,dark)
# Pegboard, tool shapes, blueprint and books.
box('Toolboard frame',(5.1,1.58,4.5),(2.65,1.5,.09),wood,.04)
box('Toolboard enamel',(5.1,1.58,4.43),(2.48,1.33,.04),dark,.025)
for i in range(8):
    for j in range(4):cylinder('Pegboard pin',(4.06+i*.30,1.12+j*.29,4.40),.016,.025,gold,(0,0,1),12)
for i in range(5):
    x=4.2+i*.42
    tube('Hanging wrench',[(x,1.77,4.33),(x,1.19,4.33)],.026,cream,sides=8)
    ring('Wrench ring',(x,1.84,4.33),.065,.018,gold,'z',20)
for i in range(5):box('Workshop notebook',(3.5+i*.11,.69,3.83),(.08,.35,.25),[cream,teal,gold][i%3],.012)
# Trophy cup and handles.
for x in [4.3,5.8]:
    cylinder('Trophy plinth',(x,.6,3.78),.16,.10,dark,vertices=32)
    cylinder('Trophy stem',(x,.79,3.78),.045,.28,gold,vertices=24)
    cylinder('Trophy cup',(x,1.02,3.78),.065,.28,gold,top=.18,vertices=32)
    for sign in [-1,1]:tube('Cup handle',[(x+sign*.12,1.10,3.78),(x+sign*.25,1.13,3.78),(x+sign*.25,.91,3.78),(x+sign*.10,.87,3.78)],.02,gold,sides=8)
# Decorative star pennants.
for x in [-2.99,5.4]:
    box('Banner cloth',(x,2.96,4.39),(.48,1.26,.03),teal,.015)
    vv=[]
    for i in range(10):
        a=TAU*i/10;r=.19 if i%2==0 else .083
        vv.append((x+math.sin(a)*r,3.03+math.cos(a)*r,4.36))
    mesh('Banner star',vv,[tuple(range(10))],gold,smooth=False)
# Plants and spare tires, kept behind the hero silhouette.
for x,z in [(7,3.4),(-4.5,4.1)]:
    cylinder('Plant pot',(x,-.36,z),.25,.62,teal,top=.33,vertices=32)
    for i in range(11):
        a=i*2.4
        stem=(x+math.sin(a)*.32,.20+(i%4)*.12,z+math.cos(a)*.24)
        ob=ellipsoid('Plant leaf',stem,(.17,.95,.075),leaf,20,12)
        ob.rotation_euler=(.32*math.sin(a),.4*math.cos(a),a)
for x in [2.7,-3.7]:
    for j in range(3):
        cylinder('Spare tire',(x,-.57+j*.24,3.1),.37,.21,rubber,vertices=48)
        ring('Tire sidewall',(x,-.45+j*.24,3.1),.28,.018,dark,'y',48)
# Clouds and distant observatory are actual scene geometry.
sky_back=material('P2 blue horizon','7dc9ec',0,1,0.65)
box('Distant blue sky',(0,20,70),(180,100,.1),sky_back)
for i in range(18):
    x=-17+(i%9)*4.4;z=14+(i//9)*9
    for j in range(5):
        ellipsoid('Cloud cluster',(x+(j-2)*.85,-.50+(i%3)*.26+math.sin(j*1.7)*.22,z+math.cos(j*1.8)*.5),(2.8,1.65+(j%2)*.25,2.6),cloudmat,24,16)
for i in range(9):
    x=-28+i*7.0
    for j in range(3):
        ellipsoid('High distant cloud',(x+j*1.7,7+(i%3)*1.1+j*.45,43+(i%2)*5),(5.8-j,2.1,2.8),cloudmat,24,16)
before=set(scene.objects)
bpy.ops.import_scene.gltf(filepath=str(ROOT/'assets/models/cloud_carnival/observatory_v04.glb'))
imported=set(scene.objects)-before
landmark=bpy.data.objects.new('Distant observatory',None);scene.collection.objects.link(landmark)
for ob in imported:
    if ob.parent is None:ob.parent=landmark
landmark.scale=(.14,)*3;landmark.location=xyz((-1.3,.6,19))
# A decorative bridge deck among the cloud banks.
for x in range(-12,10,2):
    box('Distant bridge',(x,.55,13),(2.0,.16,1.1),cream,.045)
    for z in [12.47,13.53]:
        cylinder('Bridge post',(x,.87,z),.04,.52,gold,vertices=12)
for z in [12.47,13.53]:tube('Bridge rail',[(-12,1.10,z),(8,1.10,z)],.035,teal,sides=8)
env_objects=set(scene.objects)-env_start
env_root=bpy.data.objects.new('Workshop alignment',None);scene.collection.objects.link(env_root)
for obj in env_objects:
    if obj.parent is None:obj.parent=env_root
env_root.rotation_euler.z=-math.atan2(4,7)
# Fixed platform exactly shares the P0 top height; its surface is dynamic in P3.
plinth_start=set(scene.objects)
for r,y,h,mat in [(2.85,-.64,.12,gold),(2.81,-.54,.12,teal),(2.73,-.44,.14,cream),(2.61,-.365,.010,stone)]:
    cylinder('Display platform',(0,y,0),r,h,mat,vertices=128)
for radius,mat in [(2.62,gold),(2.70,teal)]:ring('Platform rim',(0,-.354,0),radius,.013,mat,'y',128)
for i in range(20):
    a=TAU*i/20
    ob=box('Platform light strip',(math.sin(a)*2.817,-.54,math.cos(a)*2.817),(.25,.035,.015),lightmat,.012);ob.rotation_euler.z=-a
plinth_objects=set(scene.objects)-plinth_start
# Unified lighting; parameters are also exported for the P3 matching process.
lighting=[]
def area(name,pos,power,size,col,target=(0,.3,0)):
    data=bpy.data.lights.new(name,'AREA');data.energy=power;data.shape='DISK';data.size=size;data.color=col
    ob=bpy.data.objects.new(name,data);scene.collection.objects.link(ob);ob.location=xyz(pos)
    ob.rotation_euler=(Vector(xyz(target))-ob.location).to_track_quat('-Z','Y').to_euler()
    lighting.append({'name':name,'game_position':pos,'power_watts':power,'size_m':size,'color_linear':col,'target':target})
area('Warm window key',(-3,6,2),800,4,(1,.86,.68))
area('Cool front fill',(4,4,-4),500,5,(.72,.86,1))
area('Studio soft reflection',(-3,3,-5),350,3,(1,.95,.85))
world=bpy.data.worlds.new('P2 cloud daylight');world.use_nodes=True
nodes=world.node_tree.nodes;nodes.clear();sky=nodes.new('ShaderNodeTexSky');sky.sky_type='NISHITA';sky.sun_elevation=.55;sky.sun_rotation=2.4;sky.sun_intensity=.55
bg=nodes.new('ShaderNodeBackground');bg.inputs['Strength'].default_value=.10
out=nodes.new('ShaderNodeOutputWorld');world.node_tree.links.new(sky.outputs['Color'],bg.inputs['Color']);world.node_tree.links.new(bg.outputs['Background'],out.inputs['Surface']);scene.world=world
scene.render.engine='CYCLES';scene.cycles.samples=24 if 'quick' in sys.argv else 64;scene.cycles.use_denoising=True
scene.view_settings.view_transform='AgX';scene.view_settings.exposure=0.0
camdata=bpy.data.cameras.new('Matched P0 camera');cam=bpy.data.objects.new('Matched P0 camera',camdata);scene.collection.objects.link(cam);scene.camera=cam
camdata.type='PERSP';camdata.sensor_fit='VERTICAL';camdata.sensor_height=24;camdata.lens=24/(2*math.tan(math.radians(43)/2))
def camera_for(w,h):
    scene.render.resolution_x=w;scene.render.resolution_y=h;scene.render.resolution_percentage=100
    base=Vector(xyz((4,2.9,-7)));target=Vector(xyz((0,.30,0)))
    cam.location=base;cam.rotation_euler=(target-base).to_track_quat('-Z','Y').to_euler()
    offset=2*8.36*math.tan(math.radians(43)/2)*(w/h)*.145
    cam.location=base+cam.rotation_euler.to_matrix()@Vector((offset,0,0))
    return offset
camera_for(1600,1200)
scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_mode='RGBA'
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'workshop-p2-master.blend'))
(SRC/'lighting-camera.json').write_text(json.dumps({'lights':lighting,'camera_base_game':[4,2.9,-7],'target_game':[0,.3,0],'vertical_fov':43,'h_offset_rule':'2*8.36*tan(radians(43)/2)*aspect*.145','car_scale':1.16,'car_y':.174,'plinth_top_y':-.36,'view_transform':'AgX','exposure':0.0,'background_rule':'Car and platform hidden for all rays. Clean floor background contains neither car nor platform shadows/reflections. P3 must add live car/platform and floor contact shadow.', 'panorama_game_position':[0,.65,0], 'panorama_blender_rotation':[1.5707963268,0,0]},indent=2))
# Quick pass only delivers a visual proof for iteration.
if 'quick' in sys.argv:
    camera_for(1000,750);scene.render.filepath=str(OUT/'draft.png');bpy.ops.render.render(write_still=True)
else:
    for w,h in [(1600,1200),(1600,900),(1600,720)]:
        camera_for(w,h)
        for ob in car_objects:ob.hide_render=ob.name.startswith('Exhaust')
        for ob in plinth_objects:
            ob.hide_render=False;ob.visible_camera=True
        scene.render.filepath=str(OUT/f'{w}x{h}-reference.png');bpy.ops.render.render(write_still=True)
        for ob in car_objects:ob.hide_render=True
        for ob in plinth_objects:ob.hide_render=True
        scene.render.filepath=str(OUT/f'{w}x{h}-background.png');bpy.ops.render.render(write_still=True)
    for ob in car_objects:ob.hide_render=ob.name.startswith('Exhaust')
    for ob in plinth_objects:
        ob.hide_render=False;ob.visible_camera=True
    camera_for(1600,1200)
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'workshop-p2-master.blend'))
    # Linear floating-point illumination reference, separate from display-referred PNGs.
    for ob in car_objects:ob.hide_render=True
    camdata.type='PANO';camdata.panorama_type='EQUIRECTANGULAR'
    cam.location=xyz((0,.65,0));cam.rotation_euler=(math.pi/2,0,0)
    scene.render.resolution_x=1024;scene.render.resolution_y=512
    scene.render.image_settings.file_format='OPEN_EXR';scene.render.image_settings.color_depth='32'
    scene.render.filepath=str(OUT/'workshop-lighting.exr');bpy.ops.render.render(write_still=True)
    print('P2_LIGHTING_REFERENCE_SAVED')
    camdata.type='PERSP';camera_for(1600,1200)
    scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_depth='8'
    for ob in car_objects:ob.hide_render=ob.name.startswith('Exhaust')
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'workshop-p2-master.blend'))
print('WORKSHOP_P2_COMPLETE')
