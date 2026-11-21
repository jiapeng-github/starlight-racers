"""Original A-direction Explorer model, authored parts + game hierarchy + matched views.
Blender -b --python tools/build_rover_a.py [-- quick]
"""
import sys, math, json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_art_v04 import *
SRC=ROOT/'art/source/garage_v2/rover_a';OUT=ROOT/'assets/garage_v2';REND=ROOT/'art/renders/garage_v2/rover_a'
for p in [SRC,OUT,REND]:p.mkdir(parents=True,exist_ok=True)
reset()
def mat(name,h,metal=0,rough=.4,emission=0):
 m=bpy.data.materials.new(name);m.use_nodes=True;n=m.node_tree.nodes;n.clear();b=n.new('ShaderNodeBsdfPrincipled');b.name='Principled BSDF';o=n.new('ShaderNodeOutputMaterial');m.node_tree.links.new(b.outputs['BSDF'],o.inputs['Surface'])
 b.inputs['Base Color'].default_value=color(h);b.inputs['Metallic'].default_value=metal;b.inputs['Roughness'].default_value=rough;b.inputs['Coat Weight'].default_value=.35 if metal else .08
 if emission:b.inputs['Emission Color'].default_value=color(h);b.inputs['Emission Strength'].default_value=emission
 m.diffuse_color=color(h);return m
orange=mat('Rover A orange enamel','f38a22',.25,.28);teal=mat('Rover A deep teal enamel','244e58',.22,.32);cream=mat('Rover A ivory','f8dfac',.15,.35)
rubber=mat('Rover A rubber','1d252a',0,.82);dark=mat('Rover A recess','10232b',.06,.52);gold=mat('Rover A brass','e9b45d',.65,.3)
metal=mat('Rover A alloy','b9cbd0',.7,.28);lamp=mat('Rover A lamp','fff2d3',.08,.25,.5);red=mat('Rover A tail lens','f34926',.1,.26,.25)
glass=mat('Tinted glazing Rover A','456373',.06,.16);glass.node_tree.nodes['Principled BSDF'].inputs['Transmission Weight'].default_value=.85
seatmat=mat('Rover A saddle seats','a86431',0,.7);olive=mat('Rover A canvas roll','737244',0,.86);leather=mat('Rover A straps','6f4228',0,.68)
def signpow(x,p):return math.copysign(abs(x)**p,x)
def coach(name,profiles,material,power=.60):
 rows=smooth_profile(profiles,5);vv=[];ff=[];uv=[];N=64
 for z,w,h,r in rows:
  for j in range(N+1):
   a=TAU*j/N;x=signpow(math.cos(a),power)*w;y=h+signpow(math.sin(a),power)*r
   vv.append((x,y,z));uv.append((x/2.4+.5,(y+.3)/1.5))
 for i in range(len(rows)-1):
  for j in range(N):k=i*(N+1)+j;ff.append((k,k+1,k+N+2,k+N+1))
 ff.extend([tuple(range(N-1,-1,-1)),tuple((len(rows)-1)*(N+1)+j for j in range(N))])
 return mesh(name,vv,ff,material,uv)
def stripe_material(name,base,roof=False):
 texdir=OUT/'textures';texdir.mkdir(exist_ok=True)
 arr=np.zeros((256,1024,3),np.uint8);arr[:]=base
 for width,rgb in [(.17,(226,177,93)),(.151,(255,229,182))]:
  for x in range(1024):
   if abs((x+.5)/1024-.5)*2.4<width:arr[(0 if roof else 156):,x]=rgb
 path=texdir/('rover-a-roof.png' if roof else 'rover-a-body.png');png(path,arr[::-1])
 m=mat(name,'ffffff',.25,.28);n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(str(path));m.node_tree.links.new(n.outputs['Color'],m.node_tree.nodes['Principled BSDF'].inputs['Base Color']);return m
body=coach('Continuous rounded coachwork',[(-1.92,.60,.30,.29),(-1.78,.87,.34,.38),(-1.40,.98,.36,.46),(-.80,1,.35,.46),(-.25,.98,.33,.43),(.65,1,.35,.45),(1.25,1.01,.36,.46),(1.64,.91,.34,.41),(1.78,.68,.33,.31)],stripe_material('Rover A body paint UV',(236,103,16)))
# Actual wheel cavities, not black circles pasted on the body.
for z in [-1.12,1.08]:
 cut=cylinder('Wheelwell cutting volume',(0,.10,z),.615,3.4,None,(1,0,0),64)
 active(body);mod=body.modifiers.new('Wheel well','BOOLEAN');mod.operation='DIFFERENCE';mod.object=cut;apply(body);bpy.data.objects.remove(cut,do_unlink=True)
# Upper cabin: square-shouldered continuous canopy, split into roof and glazing.
profiles=[(-.91,.60,.78,.025),(-.78,.73,.79,.22),(-.42,.77,.8,.72),(-.16,.76,.8,.84),(.58,.76,.8,.86),(1.02,.72,.79,.79),(1.32,.65,.78,.36),(1.43,.48,.77,.025)]
rows=smooth_profile(profiles,7);N=48;vv=[];uv=[];roof_faces=[];glass_faces=[]
for z,w,h,r in rows:
 for j in range(N+1):
  a=math.pi*j/N;x=signpow(math.cos(a),.65)*w;y=h+math.sin(a)**.45*r
  vv.append((x,y,z));uv.append((x/2.4+.5,(z+.91)/2.34))
for i in range(len(rows)-1):
 for j in range(N):
  a=math.pi*(j+.5)/N;z=rows[i][0];k=i*(N+1)+j;face=(k,k+1,k+N+2,k+N+1)
  (roof_faces if (z>-.35 and z<1.15 and .65<a<2.49) or z>1.36 else glass_faces).append(face)
roof=mesh('Painted roof',vv,roof_faces,stripe_material('Rover A roof paint UV',(36,78,88),True),uv)
canopy=mesh('Glazing',vv,glass_faces,glass,uv)
coach('Cabin shoulder transition',[(-.91,.59,.735,.07),(-.72,.81,.735,.09),(-.18,.85,.735,.09),(.72,.85,.735,.09),(1.23,.78,.735,.08),(1.43,.48,.735,.05)],orange,.58)
for a in [.02,.65,2.49,math.pi-.02]:
 tube('Cabin seals',[(signpow(math.cos(a),.65)*w,h+math.sin(a)**.45*r+.009,z) for z,w,h,r in rows],.022,teal,sides=8)
for target in [-.35,.40,1.17]:
 row=min(rows,key=lambda p:abs(p[0]-target));z,w,h,r=row
 tube('Roof pillar',[(signpow(math.cos(math.pi*j/32),.65)*w,h+math.sin(math.pi*j/32)**.45*r+.016,z) for j in range(33)],.042 if target!=.40 else .052,teal,sides=8)
# Cockpit, dashboard, steering wheel visible through actual glazing.
box('Cabin floor',(0,.52,.25),(1.55,.09,1.7),dark,.04)
box('Dashboard',(0,.86,-.55),(1.38,.23,.26),dark,.09)
for side in [-1,1]:
 box('Seat cushion',(side*.37,.74,.32),(.49,.18,.55),seatmat,.075)
 seat=box('Seat back',(side*.37,1.04,.60),(.49,.64,.16),seatmat,.075);seat.rotation_euler.x=-.13
 box('Head restraint',(side*.37,1.39,.65),(.30,.19,.13),dark,.06)
ring('Steering wheel',(-.36,1.0,-.36),.16,.023,dark,'z',32)
# Continuous sculpted cladding surrounds each actual wheel opening.
for side in [-1,1]:
 for zc in [-1.12,1.08]:
  vv=[];uv=[];ff=[];cross=[(.91,.64),(.99,.69),(1.12,.72),(1.20,.70),(1.22,.62),(1.17,.60),(1.04,.62)]
  for i in range(41):
   a=-.25+(math.pi+.5)*i/40
   for j,(x,r) in enumerate(cross):vv.append((side*x,.10+math.sin(a)*r,zc+math.cos(a)*r));uv.append((i/40,j/6))
  C=len(cross)
  for i in range(40):
   for j in range(C):k=i*C+j;n=i*C+(j+1)%C;ff.append((k,n,n+C,k+C))
  ff.extend([tuple(range(C-1,-1,-1)),tuple(40*C+j for j in range(C))]);mesh('Rolled teal arch',vv,ff,teal,uv)
 box('Ivory side skid',(side*1.015,-.06,.04),(.13,.20,.96),cream,.07)
 tube('Door shut line',[(side*1.004,.66,-.45),(side*1.01,.19,-.35),(side*1.015,.13,.46),(side*1.015,.66,.67)],.005,dark)
 box('Door handle',(side*1.016,.64,.42),(.045,.045,.20),gold,.017)
 tube('Mirror stalk',[(side*.76,.94,-.58),(side*.97,.99,-.62)],.028,teal)
 ellipsoid('Orange mirror',(side*1.05,1,-.64),(.30,.19,.27),orange,28,14)
 ellipsoid('Mirror insert',(side*1.055,1,-.51),(.23,.12,.02),metal,24,12)
 # Flush rounded-square lamps follow the actual front body instead of attached boxes.
 def front_z(x,y):
  hit,point,normal,face=body.ray_cast(Vector(xyz((x,y,-3))),Vector((0,-1,0)))
  if not hit:raise ValueError('Headlamp outside body')
  return Vector((point.x,point.z,-point.y)),Vector((normal.x,normal.z,-normal.y))
 def lamp_patch(name,rx,ry,offset,material):
  point,normal=front_z(side*.65,.54);v=[tuple(point+normal*offset)];f=[];tex=[(.5,.5)];N=64;R=10
  for row in range(1,R+1):
   rr=row/R
   for j in range(N):
    a=TAU*j/N;x=side*.65+rx*signpow(math.cos(a),.58)*rr;y=.54+ry*signpow(math.sin(a),.58)*rr
    point,normal=front_z(x,y);v.append(tuple(point+normal*(offset+.004*(1-rr*rr))));tex.append((.5+.5*rr*math.cos(a),.5+.5*rr*math.sin(a)))
  for j in range(N):f.append((0,1+j,1+(j+1)%N))
  for row in range(R-1):
   for j in range(N):k=1+row*N+j;n=1+row*N+(j+1)%N;f.append((k,n,n+N,k+N))
  mesh(name,v,f,material,tex)
 lamp_patch('Integrated headlamp pocket',.225,.16,.018,teal)
 lamp_patch('Rounded headlamp LED',.196,.132,.028,lamp)
 lamp_patch('Smoked inset lens',.153,.092,.038,dark)
 lamp_patch('Projector lens',.061,.045,.043,glass)
 box('Rear lamp housing',(side*.72,.64,1.703),(.31,.42,.12),teal,.095)
 box('Rear LED perimeter',(side*.72,.64,1.77),(.25,.34,.025),red,.08)
 box('Rear lamp inset',(side*.72,.64,1.789),(.17,.25,.018),dark,.05)
box('Front grille',(0,.35,-1.918),(.86,.22,.08),dark,.075)
for row in range(3):
 for col in range(10):
  x=-.35+col*.077+(row%2)*.02
  ring('Grille perforation',(x,.30+row*.05,-1.969),.025,.005,teal,'z',6)
box('Front cladding',(0,.02,-1.80),(1.86,.29,.29),teal,.11)
box('Front ivory skid',(0,-.07,-1.97),(1.23,.28,.13),cream,.085)
for x in [-.35,0,.35]:box('Skid embossed rib',(x,-.09,-2.04),(.12,.11,.025),gold,.025)
box('Rear lower bumper',(0,.025,1.68),(1.8,.27,.28),teal,.10)
box('Rear ivory skid',(0,-.075,1.83),(1.16,.18,.08),cream,.07)
# Four roof basket supports, rounded rail and canvas roll with leather straps.
for x in [-.57,.57]:
 for z in [-.08,.79]:box('Roof rack foot',(x,1.72,z),(.12,.10,.16),teal,.035)
for y in [1.78,1.92]:tube('Roof basket rim',[(-.65,y,-.12),(.65,y,-.12),(.68,y,-.04),(.68,y,.94),(.60,y,1.02),(-.60,y,1.02),(-.68,y,.94),(-.68,y,-.04)],.025,teal,True,8)
for x in [-.5,-.25,0,.25,.5]:tube('Basket slat',[(x,1.79,-.1),(x,1.79,1)],.018,teal)
for side in [-1,1]:
 cylinder('Roof lamp shell',(side*.47,1.88,-.26),.155,.12,teal,(0,0,1),40)
 cylinder('Roof lamp diffuser',(side*.47,1.88,-.328),.12,.025,lamp,(0,0,1),40)
 ring('Roof lamp trim',(side*.47,1.88,-.345),.128,.013,gold,'z',40)
roll=cylinder('Canvas sleeping roll',(0,1.99,.58),.19,1.04,olive,(1,0,0),48)
for x in [-.34,.34]:ring('Luggage leather strap',(x,1.99,.58),.195,.024,leather,'x',48)
for r in [.065,.115,.16]:ring('Rolled canvas seam',(.525,1.99,.58),r,.009,leather,'x',40)
# Star emblem oriented onto the nose.
def star(name,center,axis='z',radius=.13):
 vv=[]
 for depth in [0,.035]:
  for i in range(10):
   a=TAU*i/10;r=radius if i%2==0 else radius*.46;u=math.sin(a)*r;v=math.cos(a)*r
   d=(u,v,depth) if axis=='z' else (depth,v,u)
   vv.append(tuple(center[k]+d[k] for k in range(3)))
 ff=[tuple(range(9,-1,-1)),tuple(range(10,20))]+[(i,(i+1)%10,(i+1)%10+10,i+10) for i in range(10)]
 ob=mesh(name,vv,ff,gold,smooth=False);m=ob.modifiers.new('Star bevel','BEVEL');m.width=.009;m.segments=2;apply(ob)
star('Nose star',(0,.64,-1.904),radius=.105)
# Tire builder returns a detailed but bounded set of geometry, reused by the spare.
def wheel_parts(center,spare=False):
 before=set(bpy.context.scene.objects);cx,cy,cz=center
 profile=[(-.19,.31),(-.215,.42),(-.17,.51),(-.10,.535),(.10,.535),(.17,.51),(.215,.42),(.19,.31)]
 vv=[];uv=[];ff=[];C=len(profile)
 for i in range(65):
  a=TAU*i/64
  for j,(dx,r) in enumerate(profile):vv.append((cx+dx,cy+math.sin(a)*r,cz+math.cos(a)*r));uv.append((i/64,j/7))
 for i in range(64):
  for j in range(C):k=i*C+j;n=i*C+(j+1)%C;ff.append((k,n,n+C,k+C))
 mesh('Rounded all terrain carcass',vv,ff,rubber,uv)
 side=1 if cx>=0 else -1
 cylinder('Inset rim',(cx+side*.206,cy,cz),.34,.035,teal,(1,0,0),48)
 ring('Alloy rim edge',(cx+side*.231,cy,cz),.318,.022,metal,'x',48)
 for i in range(5):
  a=TAU*i/5
  tube('Five forged spokes',[(cx+side*.24,cy+math.cos(a)*.08,cz+math.sin(a)*.08),(cx+side*.24,cy+math.cos(a+.13)*.28,cz+math.sin(a+.13)*.28)],.042,teal,sides=8)
 star('Star wheel hub',(cx+side*.251,cy,cz),'x',.15)
 for i in range(24):
  for row in [-1,1]:
   a=TAU*(i+(.25 if row>0 else 0))/24
   ob=box('Raised tread block',(cx+row*.105,cy+math.sin(a)*.526,cz+math.cos(a)*.526),(.18,.038,.12),rubber)
   mod=ob.modifiers.new('Tread edge','BEVEL');mod.width=.012;mod.segments=1;apply(ob)
   ob.rotation_euler.x=math.pi/2-a
 return list(set(bpy.context.scene.objects)-before)
spare=join(wheel_parts((0,0,0),True),'Rear spare wheel')
spare.rotation_euler.z=-math.pi/2;spare.location=xyz((0,.99,1.83));spare.scale=(.86,)*3;apply(spare)
static=list(bpy.context.scene.objects);wheel_groups=[]
for side in [-1,1]:
 for z in [-1.12,1.08]:wheel_groups.append((side,z,wheel_parts((side*1.04,.10,z))))
for o in bpy.context.scene.objects:
 if o.type=='MESH':unwrap(o);o.data.uv_layers.active.name='UVMap'
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'rover-a-master.blend'))
join([o for o in static if o!=canopy],'Body')
for side,z,parts in wheel_groups:
 w=join(parts,'WheelMesh');pivot=Vector(xyz((side*1.04,.10,z)))
 for v in w.data.vertices:v.co-=pivot
 axle=bpy.data.objects.new(('Front' if z<0 else 'Rear')+('Left' if side<0 else 'Right'),None);bpy.context.collection.objects.link(axle);axle.location=pivot;w.parent=axle;w.location=(0,0,0)
for side in [-1,1]:
 flame=ellipsoid('ExhaustLeft' if side<0 else 'ExhaustRight',(side*.35,0,1.92),(.14,.14,.35),lamp,12,8);unwrap(flame);flame.hide_render=True
socket=bpy.data.objects.new('BoostSocket',None);bpy.context.collection.objects.link(socket);socket.location=xyz((0,0,1.83))
bsdf=glass.node_tree.nodes['Principled BSDF'];bsdf.inputs['Transmission Weight'].default_value=0;bsdf.inputs['Alpha'].default_value=.65
bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'rover-a-runtime.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'rover-a.glb'),export_format='GLB',export_apply=True,export_yup=True)
stats=[]
for o in bpy.context.scene.objects:
 if o.type=='MESH':o.data.calc_loop_triangles();stats.append({'name':o.name,'triangles':len(o.data.loop_triangles),'uv':len(o.data.uv_layers)})
assert all(x['uv'] for x in stats)
(SRC/'manifest.json').write_text(json.dumps({'direction':'A rally explorer selected by user 2026-10-12','source':'Original authored geometry, generated concept used as visual reference','triangles':sum(x['triangles'] for x in stats),'meshes':stats,'wheel_radius':.545,'wheel_bottom':-.445},indent=2))
bsdf.inputs['Alpha'].default_value=1;bsdf.inputs['Transmission Weight'].default_value=.85
solid=canopy.modifiers.new('Offline glazing thickness','SOLIDIFY');solid.thickness=.012
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=24 if 'quick' in sys.argv else 48;scene.cycles.use_denoising=True
scene.render.resolution_x=1200;scene.render.resolution_y=900;scene.render.resolution_percentage=100;scene.view_settings.view_transform='AgX';scene.world.color=(.18,.18,.18)
box('Studio floor',(0,-.451,0),(200,.012,200),mat('Studio ivory','e8dfce',0,.75))
for name,pos,power,size,col in [('Warm key',(2,5,-3),950,4,(1,.88,.72)),('Cool fill',(-4,3,-1),650,3.5,(.7,.85,1)),('Roof rim',(1,4,4),1100,3,(1,.94,.82))]:
 d=bpy.data.lights.new(name,'AREA');d.energy=power;d.shape='DISK';d.size=size;d.color=col;o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=xyz(pos);o.rotation_euler=(Vector(xyz((0,.7,0)))-o.location).to_track_quat('-Z','Y').to_euler()
d=bpy.data.cameras.new('Review camera');cam=bpy.data.objects.new('Review camera',d);scene.collection.objects.link(cam);scene.camera=cam;d.type='ORTHO';d.ortho_scale=5.8
views={'front-quarter':(4,2.8,-6),'side':(7,2,0),'rear-quarter':(4,2.8,6),'front':(0,2,-7)}
for name,pos in views.items():
 cam.location=xyz(pos);cam.rotation_euler=(Vector(xyz((0,.75,0)))-cam.location).to_track_quat('-Z','Y').to_euler();scene.render.filepath=str(REND/(name+'.png'));bpy.ops.render.render(write_still=True)
 if 'quick' in sys.argv:break
bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'rover-a-review.blend'))
print('ROVER_A_COMPLETE',sum(x['triangles'] for x in stats))
from optimize_rover_a import optimize
optimize()
