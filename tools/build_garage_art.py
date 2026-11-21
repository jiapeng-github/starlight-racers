"""Editable, original Blender assets for the cloud workshop and Rover."""
import sys, math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_art_v04 import *

OUT=ROOT/'assets/models/garage'; OUT.mkdir(parents=True,exist_ok=True)
SRC=ROOT/'art/source/garage'; SRC.mkdir(parents=True,exist_ok=True)
def export(name, merge=True):
    for obj in bpy.context.scene.objects:
        if obj.type=='MESH': unwrap(obj)
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(name+'-editable.blend')))
    if merge:
        groups={}
        for obj in list(bpy.context.scene.objects):
            if obj.type=='MESH': groups.setdefault(obj.data.materials[0].name,[]).append(obj)
        for key,objects in groups.items():join(objects,key)
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(name+'.blend')))
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_yup=True,export_apply=True)
    stats=[]
    for o in bpy.context.scene.objects:
        if o.type=='MESH':
            o.data.calc_loop_triangles();stats.append({'name':o.name,'triangles':len(o.data.loop_triangles),'uv':len(o.data.uv_layers)})
    (SRC/(name+'-manifest.json')).write_text(json.dumps({'source':'Original procedural Blender modeling, no third-party art','meshes':stats,'triangles':sum(x['triangles'] for x in stats)},indent=2))
    print('GARAGE ART',name,sum(x['triangles'] for x in stats))

def workshop():
    reset()
    ivory=material('Warm ivory plaster','ead9ba',0,.8);trim=material('Cream architectural trim','fff0d1',.05,.48)
    teal=material('Teal enamel','207887',.25,.3); gold=material('Warm brushed brass','d5a048',.65,.28)
    dark=material('Recessed navy','183d4c',.05,.7);stone=material('Floor sandstone','bda78c',.1,.5)
    wood=material('Honey wood','af7a48',0,.7);leaf=material('Plant leaves','548964',0,.85)
    rubber=material('Stacked tire rubber','26333a',0,.85);creamlight=material('Platform strip light','ffdc84',0,.4,.65)
    # Real open arched windows. No opaque wall behind their openings.
    box('Floor',(0,-.89,1),(36,.24,30),stone,.06)
    for x in range(-12,15,2):
        for z in range(-7,10,2):
            mat=trim if (x+z)%4==1 else ivory
            box('Stone floor tile',(x,-.756,z),(1.985,.022,1.985),mat,.018)
    for x in [-10,-4,2,8]:
        box('Window base',(x,.05,6),(5.8,1.6,.45),ivory,.08)
        for side in [-1,1]:
            box('Window column',(x+side*2.7,2.15,6),(.4,3.0,.52),trim,.08)
            box('Teal pilaster',(x+side*2.88,2.1,5.96),(.12,3.0,.66),teal,.02)
        for radius,mat,r in [(2.7,trim,.16),(2.45,gold,.035)]:
            tube('Arch window frame',[(x+math.cos(math.pi*i/48)*radius,3.45+math.sin(math.pi*i/48)*radius,6) for i in range(49)],r,mat)
        # Block the spandrel above the curved opening using fitted quads.
        for i in range(24):
            a=math.pi*i/24;b=math.pi*(i+1)/24
            xa=x+math.cos(a)*2.7;xb=x+math.cos(b)*2.7
            mesh('Arch spandrel',[(xa,3.45+math.sin(a)*2.7,6.08),(xb,3.45+math.sin(b)*2.7,6.08),(xb,9,6.08),(xa,9,6.08)],[(0,1,2,3)],ivory,smooth=False)
        box('Window sill',(x,.85,5.8),(5.8,.22,.9),trim,.06)
        box('Window center mullion',(x,3.25,6),(.075,4.8,.1),gold,.015)
        box('Window cross mullion',(x,3.4,6),(5.2,.085,.1),gold,.015)
    # Left workshop wall and cabinets are deliberately behind the hero car.
    box('Side wall',(-13,3.8,1.0),(.35,9,12),ivory,.1)
    for x in [-5.0,-3.0,-1.0]:
        box('Workbench cabinet',(x,.0,4.35),(1.85,1.4,1.25),teal,.10)
        box('Wood worktop',(x,.78,4.3),(1.95,.16,1.45),wood,.04)
        for y in [-.35,.1,.5]:
            box('Drawer',(x,y,3.68),(1.6,.30,.06),dark,.03)
            box('Brass drawer handle',(x,y,3.6),(.50,.055,.07),gold,.02)
    for x,z in [(-5.3,4.3),(6.0,4.0)]:
        for level in range(3):
            cylinder('Spare tire',(x,-.48+level*.36,z),.52,.32,rubber,vertices=32)
            ring('Tire edge',(x,-.31+level*.36,z),.40,.06,dark,axis='y')
    for x in [-4.7,-2.4]:
        cylinder('Trophy foot',(x,.91,4.25),.20,.09,gold)
        cylinder('Trophy stem',(x,1.16,4.25),.07,.44,gold)
        cylinder('Trophy cup',(x,1.52,4.25),.12,.4,gold,top=.3)
        for sign in [-1,1]:
            tube('Trophy handle',[(x+sign*.20,1.62,4.25),(x+sign*.40,1.65,4.25),(x+sign*.40,1.3,4.25),(x+sign*.15,1.3,4.25)],.04,gold)
    for x,z in [(-3.7,5),(9.4,4.7),(-11,2.8)]:
        cylinder('Plant pot',(x,-.15,z),.40,.95,teal,top=.53)
        for i in range(9):
            a=i*2.4
            obj=ellipsoid('Broad leaf',(x+math.sin(a)*.38,.78+i*.07,z+math.cos(a)*.3),(.32,1.5,.20),leaf,16,8)
            obj.rotation_euler=(.3*math.sin(a),.3*math.cos(a),a)
    # Display plinth: tiered ivory shell, gold trim, enamel band and inset lights.
    cylinder('Podium lower',(0,-.67,0),3.15,.18,gold,vertices=96)
    cylinder('Podium enamel band',(0,-.55,0),3.08,.16,teal,vertices=96)
    cylinder('Podium upper',(0,-.44,0),3.0,.12,trim,vertices=96)
    cylinder('Podium inset stone',(0,-.373,0),2.72,.018,ivory,vertices=96)
    for radius,mat in [(2.78,gold),(2.9,teal)]:ring('Concentric trim',(0,-.359,0),radius,.018,mat,axis='y',segments=96)
    for i in range(16):
        a=TAU*i/16
        obj=box('Podium light',(math.sin(a)*3.09,-.53,math.cos(a)*3.09),(.38,.07,.035),creamlight,.015)
        obj.rotation_euler.z=-a
    export('workshop_v1')

def rover():
    reset()
    orange=material('Rover amber paint','ed8f27',.35,.24); cream=material('Rover ivory stripe','ffdeb0',.25,.3)
    teal=material('Rover teal details','277e89',.3,.3);dark=material('Rover frame','243946',.35,.45)
    glass=material('Rover blue glass','294f65',.25,.16); rubber=material('Rover tires','17232d',0,.9)
    gold=material('Rover rims','e5ac54',.65,.3); lamp=material('Rover lamps','fff1c8',.1,.3,.4)
    red=material('Rover tail lamps','e85c39',.1,.25,.2)
    loft('Hood and body',[(-1.65,.57,.13,.15),(-1.35,.86,.22,.30),(-.8,.90,.25,.33),(.2,.9,.28,.36),(1.0,.87,.23,.30),(1.5,.68,.17,.23)],orange,32,3)
    loft('Cabin glass',[(-.6,.57,.65,.04),(-.28,.64,.78,.4),(.53,.64,.81,.4),(.95,.56,.66,.10)],glass,32,3)
    box('Roof',(0,1.14,.27),(1.4,.17,1.35),orange,.16)
    box('Hood stripe',(0,.57,-1.05),(.22,.022,.8),cream,.01)
    for side in [-1,1]:
        tube('Cabin roll bar',[(side*.73,.52,-.52),(side*.73,1.22,-.34),(side*.73,1.24,.77),(side*.73,.45,1.12)],.065,dark)
        for z in [-1.0,1.02]:
            tube('Wheel arch',[(side*1.01,.02+math.sin(math.pi*i/20)*.63,z+math.cos(math.pi*i/20)*.63) for i in range(21)],.095,orange)
        box('Side step',(side*.98,-.10,.1),(.22,.14,1.0),dark,.045)
        ellipsoid('Mirror',(side*.97,.74,-.39),(.32,.20,.22),teal)
        ellipsoid('Headlight',(side*.58,.35,-1.60),(.38,.24,.11),lamp)
        box('Tail light',(side*.57,.3,1.49),(.26,.18,.055),red,.055)
        cylinder('Roof lamp',(side*.40,1.43,-.12),.145,.13,dark,(0,0,1))
        cylinder('Roof lens',(side*.40,1.43,-.20),.117,.02,lamp,(0,0,1))
    box('Grille',(0,.12,-1.65),(.79,.25,.1),dark,.07)
    for x in [-.26,-.13,0,.13,.26]:box('Grille fin',(x,.12,-1.72),(.045,.18,.04),gold,.01)
    tube('Bull bar',[(-.87,-.07,-1.58),(-.85,.05,-1.83),(.85,.05,-1.83),(.87,-.07,-1.58)],.075,dark)
    body=join(list(bpy.context.scene.objects),'Body');unwrap(body)
    for side in [-1,1]:
        for z in [-1,1.02]:
            before=set(bpy.context.scene.objects)
            cylinder('All terrain tire',(side*1.02,.02,z),.46,.38,rubber,(1,0,0),40)
            cylinder('Hub',(side*1.225,.02,z),.29,.045,gold,(1,0,0),32)
            cylinder('Hub recess',(side*1.255,.02,z),.22,.02,dark,(1,0,0),32)
            for i in range(6):
                a=TAU*i/6
                tube('Spoke',[(side*1.275,.02+math.sin(a)*.07,z+math.cos(a)*.07),(side*1.275,.02+math.sin(a)*.255,z+math.cos(a)*.255)],.033,gold)
            for i in range(24):
                a=TAU*i/24
                obj=box('Tread',(side*1.02,.02+math.sin(a)*.45,z+math.cos(a)*.45),(.39,.1,.15),rubber,.025)
                obj.rotation_euler.x=-a
            parts=list(set(bpy.context.scene.objects)-before)
            for obj in parts:unwrap(obj)
            wheel=join(parts,'Wheel');position=Vector(xyz((side*1.02,.02,z)))
            for vertex in wheel.data.vertices:vertex.co-=position
            wheel.location=position
            axle=bpy.data.objects.new(('Front' if z<0 else 'Rear')+('Left' if side<0 else 'Right'),None)
            bpy.context.collection.objects.link(axle);axle.location=position
            wheel.parent=axle;wheel.location=(0,0,0)
    for side in [-1,1]:ellipsoid('ExhaustLeft' if side<0 else 'ExhaustRight',(side*.4,0,1.8),(.16,.16,.55),teal)
    socket=bpy.data.objects.new('BoostSocket',None);bpy.context.collection.objects.link(socket);socket.location=xyz((0,0,1.6))
    export('rover_v1',False)

workshop();rover()
