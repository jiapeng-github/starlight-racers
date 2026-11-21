"""P1 Comet authoring master. Original geometry, separate from all legacy generators.
Run Blender -b --python tools/build_comet_p1.py; optional -- quick for preview renders.
"""
import sys, math, json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_art_v04 import *
SRC=ROOT/'art/source/garage_v2/comet'; REND=ROOT/'art/renders/garage_v2/comet'
OUT=ROOT/'assets/garage_v2'
for p in (SRC,REND,OUT):p.mkdir(parents=True,exist_ok=True)
reset()
def material(name, hex, metal=0, rough=.5, emission=0):
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    nodes=mat.node_tree.nodes;nodes.clear()
    shader=nodes.new('ShaderNodeBsdfPrincipled');shader.name='Principled BSDF'
    output=nodes.new('ShaderNodeOutputMaterial')
    mat.node_tree.links.new(shader.outputs['BSDF'],output.inputs['Surface'])
    shader.inputs['Base Color'].default_value=color(hex)
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Roughness'].default_value=rough
    shader.inputs['Coat Weight'].default_value=.4 if metal>.1 else .05
    shader.inputs['Coat Roughness'].default_value=.2
    if emission:
        shader.inputs['Emission Color'].default_value=color(hex)
        shader.inputs['Emission Strength'].default_value=emission
    mat.diffuse_color=color(hex)
    return mat
blue=material('01 Deep cobalt pearl','0864c9',.32,.27)
aqua=material('02 Turquoise enamel','29c8d1',.30,.22)
gold=material('03 Warm gold accent','ffd26b',.65,.27)
black=material('04 Rubber','171c24',0,.74)
navy=material('05 Interior charcoal','101e2d',.08,.49)
alloy=material('06 Satin aluminium','d1e1ee',.78,.24)
glass=material('07 Tinted glazing','65899e',0,.12)
glass.node_tree.nodes['Principled BSDF'].inputs['Transmission Weight'].default_value=.90
glass.node_tree.nodes['Principled BSDF'].inputs['IOR'].default_value=1.45
white=material('08 Headlight diffuser','e7fcff',.15,.19,.22)
red=material('09 Tail lens','ec534a',.12,.24,.12)
# Broad connected hull; a full volume with a broad hood and rounded shoulders.
profiles=[(-1.92,.18,.30,.12),(-1.82,.57,.33,.25),(-1.53,.87,.36,.33),(-1.04,.94,.35,.38),(-.40,.85,.33,.37),(.30,.87,.34,.38),(.98,1.00,.36,.39),(1.46,.93,.34,.32),(1.73,.70,.31,.25),(1.83,.35,.30,.15)]
body=loft('Coachwork continuous hull',profiles,blue,64,8)
# UV paint replaces overlapping ribbon geometry: no self-shadowing thin layers.
rows=smooth_profile(profiles,8)
TEX=OUT/'textures';TEX.mkdir(exist_ok=True)
def painted_material(name, roof=False):
    n=1024; h=256
    u=(np.arange(n)[None,:]+.5)/n
    v=(np.arange(h)[:,None]+.5)/h
    z=v*1.89-.76 if roof else v*3.75-1.92
    table=smooth_profile(cp,7) if roof else rows
    widths=np.interp(z[:,0],[r[0] for r in table],[r[1] for r in table])[:,None]
    distance=np.broadcast_to(np.abs((u-.5)*2.2),(h,n))
    top=np.ones((h,n),dtype=bool) if roof else np.broadcast_to(v>.5,(h,n)).copy()
    if roof:top &= np.broadcast_to((z>-.12)&(z<.78),(h,n))
    base=np.zeros((h,n,3),dtype=np.uint8);base[:]=(8,100,201)
    orm=np.zeros((h,n,3),dtype=np.uint8);orm[:]=(255,69,82)
    for width,rgb,rough,metal in [(.17,(41,200,209),56,77),(.132,(16,30,45),80,30),(.108,(255,210,107),69,166)]:
        mask=(distance<width)&top;base[mask]=rgb;orm[mask]=(255,rough,metal)
    stem='roof' if roof else 'body'
    png(TEX/(stem+'-paint.png'),base[::-1]);png(TEX/(stem+'-orm.png'),orm[::-1])
    mat=material(name,'ffffff',.32,.27)
    bsdf=mat.node_tree.nodes['Principled BSDF'];nodes=mat.node_tree.nodes;links=mat.node_tree.links
    tex=nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(TEX/(stem+'-paint.png')))
    links.new(tex.outputs['Color'],bsdf.inputs['Base Color'])
    ormtex=nodes.new('ShaderNodeTexImage');ormtex.image=bpy.data.images.load(str(TEX/(stem+'-orm.png')));ormtex.image.colorspace_settings.name='Non-Color'
    sep=nodes.new('ShaderNodeSeparateColor');links.new(ormtex.outputs['Color'],sep.inputs['Color'])
    links.new(sep.outputs['Green'],bsdf.inputs['Roughness']);links.new(sep.outputs['Blue'],bsdf.inputs['Metallic'])
    return mat
body.data.materials.clear();body.data.materials.append(painted_material('11 Body paint UV'))
for poly in body.data.polygons:
    for loop in poly.loop_indices:
        vertex=body.data.vertices[body.data.loops[loop].vertex_index].co
        z=-vertex.y
        center=np.interp(z,[r[0] for r in rows],[r[2] for r in rows])
        body.data.uv_layers.active.data[loop].uv=(.5+vertex.x/2.2,.5+vertex.z-center)
# Rounded canopy: roofs and individual windows are separated but follow the same surface.
cp=[(-.76,.38,.56,.04),(-.58,.56,.56,.28),(-.27,.68,.56,.63),(.12,.71,.56,.79),(.55,.67,.56,.73),(.93,.54,.56,.43),(1.13,.34,.56,.08)]
crows=smooth_profile(cp,7)
verts=[];uv=[];faces=[]
N=48
for z,w,h,r in crows:
    for j in range(N+1):
        a=math.pi*j/N
        verts.append((math.cos(a)*w,h+math.sin(a)*r,z));uv.append((j/N,(z+.76)/1.89))
for i in range(len(crows)-1):
    for j in range(N):
        k=i*(N+1)+j;faces.append((k,k+1,k+N+2,k+N+1))
glass_faces=[];roof_faces=[]
for index,face in enumerate(faces):
    idx=index//N;j=index%N;z=crows[idx][0];a=math.pi*(j+.5)/N
    (roof_faces if ((z>-.18 and z<.85 and .91<a<2.23) or z>1.045) else glass_faces).append(face)
roof_uv=[(.5+p[0]/2.2,t[1]) for p,t in zip(verts,uv)]
roof=mesh('Cabin painted roof',verts,roof_faces,painted_material('12 Roof paint UV',True),roof_uv)
canopy=mesh('Glazing',verts,glass_faces,glass,uv)
solid=canopy.modifiers.new('Offline glass thickness','SOLIDIFY');solid.thickness=.014
solid=roof.modifiers.new('Roof thickness','SOLIDIFY');solid.thickness=.016
# Rails follow the exact mathematical surface, with smooth close-fitting rubber seals.
for a in [.035,.91,2.23,math.pi-.035]:
    pts=[(math.cos(a)*w,h+math.sin(a)*r+.009,z) for z,w,h,r in crows]
    tube('Window perimeter seal',pts,.014,navy,sides=8)
    if .1<a<3: tube('Roof rail enamel',[(x,y+.014,z) for x,y,z in pts],.013,aqua,sides=8)
for z0 in [-.18,.84]:
    z,w,h,r=min(crows,key=lambda row:abs(row[0]-z0))
    tube('Window hoop pillar',[(math.cos(math.pi*i/48)*w,h+math.sin(math.pi*i/48)*r+.015,z) for i in range(49)],.024,blue,sides=12)
# Interior silhouette behind transparent glass.
for side in [-1,1]:
    box('Seat cushion',(side*.29,.57,.30),(.43,.16,.53),navy,.08)
    seat=box('Seat back',(side*.29,.80,.60),(.43,.48,.17),navy,.08)
    ellipsoid('Seat headrest',(side*.29,1.03,.61),(.29,.20,.15),navy,24,12)
box('Dashboard',(0,.79,-.38),(1.03,.16,.29),navy,.07)
ring('Steering wheel',(-.29,.94,-.31),.14,.021,navy,'z',32)
def hull_x(y,z):
    _,w,h,r=min(rows,key=lambda row:abs(row[0]-z))
    return w*math.sqrt(max(.02,1-((y-h)/r)**2))+.008

def front_surface(x,y):
    # First intersection of a front-to-back ray with the continuous coachwork.
    previous=rows[0][0]
    for z,w,h,r in rows:
        if (x/w)**2+((y-h)/r)**2 <= 1:
            lo=previous;hi=z
            for _ in range(10):
                mid=(lo+hi)/2
                wm=np.interp(mid,[p[0] for p in rows],[p[1] for p in rows])
                hm=np.interp(mid,[p[0] for p in rows],[p[2] for p in rows])
                rm=np.interp(mid,[p[0] for p in rows],[p[3] for p in rows])
                if (x/wm)**2+((y-hm)/rm)**2 <= 1:hi=mid
                else:lo=mid
            if hi > -1.05: raise ValueError("Lamp exceeds front coachwork surface")
            return hi
        previous=z
    raise ValueError("Lamp has no coachwork intersection")

def conforming_lamp(name,cx,rx,ry,offset,mat):
    vv=[(cx,.42,front_surface(cx,.42)-offset-.012)];ff=[];uv=[(.5,.5)]
    sectors=48;rings=8
    for ring_index in range(1,rings+1):
        radius=ring_index/rings
        for j in range(sectors):
            a=TAU*j/sectors;x=cx+rx*radius*math.cos(a);y=.42+ry*radius*math.sin(a)
            vv.append((x,y,front_surface(x,y)-offset-.012*(1-radius*radius)))
            uv.append((.5+.5*radius*math.cos(a),.5+.5*radius*math.sin(a)))
    for j in range(sectors):ff.append((0,1+(j+1)%sectors,1+j))
    for i in range(rings-1):
        for j in range(sectors):
            a=1+i*sectors+j;b=1+i*sectors+(j+1)%sectors
            ff.append((a,b,b+sectors,a+sectors))
    return mesh(name,vv,ff,mat,uv)

# Wheel arch surfaces: closed cross sections, rolled lips, connected shoulders.
for side in [-1,1]:
    for zc in [-1.05,1.08]:
        verts=[];faces=[];uv=[]
        cross=[(.77,.565),(.88,.63),(1.05,.665),(1.23,.635),(1.29,.57),(1.27,.54),(1.20,.548),(1.03,.585),(.85,.56)]
        for i in range(57):
            a=-.24+(math.pi+.48)*i/56
            for j,(x,r) in enumerate(cross):
                verts.append((side*x,.055+math.sin(a)*r,zc+math.cos(a)*r));uv.append((i/56,j/(len(cross)-1)))
        C=len(cross)
        for i in range(56):
            for j in range(C):
                k=i*C+j;n=i*C+(j+1)%C;faces.append((k,n,n+C,k+C))
        faces.extend([tuple(range(C-1,-1,-1)),tuple(56*C+j for j in range(C))])
        mesh('Sculpted wheel arch',verts,faces,aqua,uv)
    # Mirrors and small body details.
    tube('Mirror stem',[(side*.64,.86,-.38),(side*.85,.84,-.40),(side*.94,.91,-.44)],.032,navy,sides=12)
    ellipsoid('Mirror shell',(side*.99,.94,-.44),(.30,.16,.25),aqua,32,16)
    ellipsoid('Mirror glass',(side*1.00,.94,-.32),(.22,.105,.014),alloy,24,12)
    tube('Door shut line',[(side*hull_x(y,z),y,z) for y,z in [(.59,-.45),(.48,-.46),(.22,-.25),(.22,.49),(.46,.67),(.60,.64)]],.004,navy)
    box('Door handle',(side*hull_x(.53,.29),.53,.29),(.032,.035,.16),gold,.016)
    # Headlights angled within the rounded front cheeks.
    conforming_lamp('Lamp recessed shell',side*.64,.225,.108,.012,navy)
    conforming_lamp('Lamp polished bezel',side*.64,.199,.090,.023,gold)
    conforming_lamp('Lamp glass',side*.64,.173,.071,.035,white)
    cylinder('Rear lamp socket',(side*.64,.49,1.68),.16,.09,navy,(0,0,1),48)
    ring('Rear lamp chrome',(side*.64,.49,1.732),.132,.018,gold,'z',48)
    ring('Rear LED ring',(side*.64,.49,1.75),.098,.023,red,'z',48)
    cylinder('Exhaust cavity',(side*.38,.03,1.78),.10,.06,navy,(0,0,1),40)
    ring('Exhaust metal rim',(side*.38,.03,1.815),.101,.019,alloy,'z',40)
box('Lower front grille',(0,.23,-1.928),(.85,.18,.085),navy,.07)
for x in [-.30,-.20,-.10,0,.10,.20,.30]:box('Grille vertical fin',(x,.23,-1.976),(.018,.116,.015),alloy,.009)
loft('Front lower lip',[(-1.82,.51,.04,.035),(-1.69,.85,.025,.05),(-1.49,.96,.026,.05)],navy,40,4)
loft('Rear ducktail',[(1.27,.82,.65,.035),(1.46,.92,.66,.055),(1.61,.84,.62,.036)],aqua,48,4)
box('Rear lower valance',(0,.015,1.62),(1.42,.19,.31),navy,.07)
static=list(bpy.context.scene.objects)
# Four separately pivoted wheels, with a shaped tire profile rather than a flat cylinder.
wheel_groups=[]
for side in [-1,1]:
    for zc in [-1.05,1.08]:
        before=set(bpy.context.scene.objects)
        profile=[(-.16,.34),(-.18,.40),(-.145,.49),(-.09,.515),(.09,.515),(.145,.49),(.18,.40),(.16,.34)]
        verts=[];faces=[];uv=[];C=len(profile)
        for i in range(81):
            a=TAU*i/80
            for j,(d,r) in enumerate(profile):
                verts.append((side*(1.07+d),.055+math.sin(a)*r,zc+math.cos(a)*r));uv.append((i/80,j/(C-1)))
        for i in range(80):
            for j in range(C):k=i*C+j;n=i*C+(j+1)%C;faces.append((k,n,n+C,k+C))
        mesh('Rounded tire carcass',verts,faces,black,uv)
        cylinder('Wheel barrel',(side*1.245,.055,zc),.345,.035,navy,(1,0,0),64)
        ring('Rim polished lip',(side*1.269,.055,zc),.328,.023,alloy,'x',64)
        ring('Sidewall fine bead',(side*1.246,.055,zc),.433,.008,black,'x',64)
        for i in range(5):
            a=TAU*i/5
            tube('Forged spoke',[(side*1.27,.055+math.cos(a)*.075,zc+math.sin(a)*.075),(side*1.273,.055+math.cos(a+.12)*.28,zc+math.sin(a+.12)*.28)],.043,alloy,sides=12)
        # Extruded star hub.
        vv=[]
        for dx in [1.28,1.32]:
            for i in range(10):
                a=TAU*i/10;r=.16 if i%2==0 else .075
                vv.append((side*dx,.055+math.cos(a)*r,zc+math.sin(a)*r))
        ff=[tuple(range(9,-1,-1)),tuple(range(10,20))]+[(i,(i+1)%10,(i+1)%10+10,i+10) for i in range(10)]
        star=mesh('Star hub',vv,ff,gold,smooth=False)
        mod=star.modifiers.new('Star edge bevel','BEVEL');mod.width=.01;mod.segments=3;apply(star)
        for i in range(44):
            a=TAU*i/44
            pts=[(side*(1.07+d),.055+math.sin(a+offset)*r,zc+math.cos(a+offset)*r) for d,r,offset in [(-.12,.503,0),(0,.519,.035),(.12,.503,.07)]]
            tube('Tread siping',pts,.006,navy,sides=4)
        parts=list(set(bpy.context.scene.objects)-before)
        wheel_groups.append((side,zc,parts))
# Preserve original named parts and live modifiers in the authoring file.
for obj in list(bpy.context.scene.objects):
    if obj.type=='MESH':
        unwrap(obj)
        obj.data.uv_layers.active.name='UVMap'
bpy.context.scene.unit_settings.system='METRIC'
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'comet-p1-master.blend'))
# Export game hierarchy separately; never modify the existing production vehicle definition.
for obj in static:
    if obj == canopy:
        obj.modifiers.clear()
    elif obj.type=='MESH': apply(obj)
join([obj for obj in static if obj != canopy],'Body')
for side,zc,parts in wheel_groups:
    wheel=join(parts,'WheelMesh'); pivot=Vector(xyz((side*1.07,.055,zc)))
    for v in wheel.data.vertices:v.co-=pivot
    axle=bpy.data.objects.new(('Front' if zc<0 else 'Rear')+('Left' if side<0 else 'Right'),None)
    bpy.context.collection.objects.link(axle);axle.location=pivot
    wheel.parent=axle;wheel.location=(0,0,0)
boost=material('10 Boost emission','55e5ff',0,.3,1)
for side in [-1,1]:
    flame=ellipsoid('ExhaustLeft' if side<0 else 'ExhaustRight',(side*.38,.03,1.94),(.14,.14,.34),boost,16,8)
    unwrap(flame);flame.hide_render=True
socket=bpy.data.objects.new('BoostSocket',None);bpy.context.collection.objects.link(socket);socket.location=xyz((0,.03,1.82))
bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'comet-p1-runtime.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'comet-p1.glb'),export_format='GLB',export_apply=True,export_yup=True)
stats=[]
for o in bpy.context.scene.objects:
    if o.type=='MESH':
        o.data.calc_loop_triangles();stats.append({'name':o.name,'triangles':len(o.data.loop_triangles),'uv_layers':len(o.data.uv_layers)})
assert all(x['uv_layers'] > 0 for x in stats), 'Missing UV map'
assert all(math.isfinite(v) for obj in bpy.context.scene.objects if obj.type=='MESH' for vert in obj.data.vertices for v in vert.co), 'Nonfinite geometry'
(SRC/'manifest.json').write_text(json.dumps({'phase':'P1 candidate, not approved production asset','source':'Original geometry; no external assets','blender':bpy.app.version_string,'triangles':sum(x['triangles'] for x in stats),'meshes':stats},indent=2))
# Offline glass thickness is restored only for the Cycles proof.
solid=canopy.modifiers.new('Offline glass thickness','SOLIDIFY');solid.thickness=.014
# Offline studio proof: same outer surfaces, real lighting, no AI-generated views.
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=32 if 'quick' in sys.argv else 64
scene.cycles.use_denoising=True
scene.render.resolution_x=1200;scene.render.resolution_y=900;scene.render.resolution_percentage=100
scene.world.color=(.18,.18,.18)
scene.view_settings.view_transform='AgX'
mat=material('Studio warm floor','e8e2d6',0,.72)
box('Studio floor',(0,-.48,0),(200,.02,200),mat)
def area(name,pos,power,size,col,target=(0,.5,0)):
    data=bpy.data.lights.new(name,'AREA');data.energy=power;data.shape='DISK';data.size=size;data.color=col
    obj=bpy.data.objects.new(name,data);scene.collection.objects.link(obj);obj.location=xyz(pos)
    obj.rotation_euler=(Vector(xyz(target))-obj.location).to_track_quat('-Z','Y').to_euler()
area('Large warm key',(2,5,-3),900,4.0,(1,.88,.72))
area('Cool window fill',(-4,3,-1),650,3.5,(.65,.82,1))
area('Roof rim',(1,4,4),1100,3,(1,.93,.80))
area('Front softbox',(0,2,-5),180,2,(1,1,1))
data=bpy.data.cameras.new('Review camera');cam=bpy.data.objects.new('Review camera',data);scene.collection.objects.link(cam);scene.camera=cam
cam.data.type='ORTHO';cam.data.ortho_scale=5.65
views={'front-quarter':(4,2.7,-6),'side':(7,1.9,0),'rear-quarter':(4,2.6,6),'front':(0,2,-7)}
clay=material('Clay inspection','b6c4cc',.0,.48)
for mode in ['clay','paint']:
    scene.view_layers[0].material_override=clay if mode=='clay' else None
    for name,pos in views.items():
        cam.location=xyz(pos);cam.rotation_euler=(Vector(xyz((0,.45,0)))-cam.location).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=str(REND/f'{mode}-{name}.png');bpy.ops.render.render(write_still=True)
scene.view_layers[0].material_override=None
bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'comet-p1-review-studio.blend'))
print('COMET_P1_COMPLETE',sum(x['triangles'] for x in stats))
