"""Original, reproducible Blender source for Starlight Racers. Run with Blender -b -P.
Coordinates passed to helpers use game axes: X right, Y up, -Z forward.
No third-party model or texture dependencies. Production GLBs never overwrite v0.3.
"""
import bpy, bmesh, math, json, sys, struct, zlib
from pathlib import Path
from mathutils import Vector
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
TAU=math.tau
ASSET='comet'
if '--' in sys.argv:
    ASSET=sys.argv[sys.argv.index('--')+1]

def xyz(p): return (p[0],-p[2],p[1])
def linear(c): return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
def color(h): return tuple(linear(int(h[i:i+2],16)/255) for i in (0,2,4))+(1,)
def png(path, data):
    data=np.asarray(data,dtype=np.uint8); h,w,c=data.shape
    def chunk(t,b): return struct.pack('>I',len(b))+t+b+struct.pack('>I',zlib.crc32(t+b)&0xffffffff)
    raw=b''.join(b'\0'+row.tobytes() for row in data)
    Path(path).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>2I5B',w,h,8,2 if c==3 else 6,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b''))

def material(name, hex, metal=0, rough=.5, emission=0):
    mat=bpy.data.materials.new(name); mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=color(hex)
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Roughness'].default_value=rough
    shader.inputs['Coat Weight'].default_value=.35 if metal>.1 else .05
    shader.inputs['Coat Roughness'].default_value=.18
    if emission:
        shader.inputs['Emission Color'].default_value=color(hex)
        shader.inputs['Emission Strength'].default_value=emission
    mat.diffuse_color=color(hex)
    return mat

def attach(obj,mat):
    if mat: obj.data.materials.append(mat)
    return obj

def mesh(name,verts,faces,mat,uvs=None,smooth=True):
    data=bpy.data.meshes.new(name); data.from_pydata([xyz(v) for v in verts],[],faces); data.update()
    obj=bpy.data.objects.new(name,data); bpy.context.collection.objects.link(obj)
    attach(obj,mat)
    bm=bmesh.new(); bm.from_mesh(data); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(data); bm.free()
    if uvs:
        layer=data.uv_layers.new(name='UVMap')
        for poly in data.polygons:
            for loop in poly.loop_indices: layer.data[loop].uv=uvs[data.loops[loop].vertex_index]
    for poly in data.polygons: poly.use_smooth=smooth
    return obj

def active(obj):
    bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active=obj

def apply(obj):
    active(obj); bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    for modifier in list(obj.modifiers): bpy.ops.object.modifier_apply(modifier=modifier.name)

def box(name,at,size,mat,bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=xyz(at)); obj=bpy.context.object; obj.name=name
    obj.scale=(size[0],size[2],size[1]); apply(obj)
    if bevel:
        mod=obj.modifiers.new('Soft manufactured edges','BEVEL'); mod.width=bevel; mod.segments=3
        mod=obj.modifiers.new('Weighted corner normals','WEIGHTED_NORMAL'); mod.keep_sharp=True
        apply(obj)
    return attach(obj,mat)

def ellipsoid(name,at,size,mat,segments=24,rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,radius=1,location=xyz(at)); obj=bpy.context.object;obj.name=name
    obj.scale=(size[0]/2,size[2]/2,size[1]/2);apply(obj)
    for p in obj.data.polygons:p.use_smooth=True
    return attach(obj,mat)

def cylinder(name,at,radius,depth,mat,axis=(0,1,0),vertices=32,top=None):
    if top is None: bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=depth,location=xyz(at))
    else: bpy.ops.mesh.primitive_cone_add(vertices=vertices,radius1=radius,radius2=top,depth=depth,location=xyz(at))
    obj=bpy.context.object;obj.name=name
    obj.rotation_mode='QUATERNION';obj.rotation_quaternion=Vector(xyz(axis)).to_track_quat('Z','Y')
    for p in obj.data.polygons:p.use_smooth=len(p.vertices)==4
    return attach(obj,mat)

def tube(name,points,radius,mat,closed=False,sides=8):
    # Curve bevel follows arbitrary game-space paths and supplies usable UVs on conversion.
    data=bpy.data.curves.new(name,'CURVE'); data.dimensions='3D'; data.resolution_u=2
    data.bevel_depth=radius;data.bevel_resolution=max(0,sides//4-1);data.resolution_u=1
    spline=data.splines.new('POLY');spline.points.add(len(points)-1)
    for point,p in zip(spline.points,points):point.co=(*xyz(p),1)
    spline.use_cyclic_u=closed
    obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj);attach(obj,mat)
    active(obj);bpy.ops.object.convert(target='MESH');return bpy.context.object

def ring(name,at,radius,thickness,mat,axis='z',segments=40):
    pts=[]
    for i in range(segments):
        a=TAU*i/segments
        delta=(math.cos(a)*radius,math.sin(a)*radius,0) if axis=='z' else ((0,math.cos(a)*radius,math.sin(a)*radius) if axis=='x' else (math.cos(a)*radius,0,math.sin(a)*radius))
        pts.append(tuple(at[j]+delta[j] for j in range(3)))
    return tube(name,pts,thickness,mat,True)

def join(objects,name):
    objects=[o for o in objects if o.type=='MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0];bpy.ops.object.join();obj=bpy.context.object;obj.name=name
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    # Establish origin at game origin, preserving world geometry.
    bpy.context.scene.cursor.location=(0,0,0);bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    return obj

def unwrap(obj):
    if obj.data.uv_layers: return
    active(obj);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.025)
    bpy.ops.object.mode_set(mode='OBJECT')

def smooth_profile(profiles,substeps=5):
    result=[]
    for i in range(len(profiles)-1):
        p0=profiles[max(i-1,0)];p1=profiles[i];p2=profiles[i+1];p3=profiles[min(i+2,len(profiles)-1)]
        for j in range(substeps):
            t=j/substeps
            result.append([.5*((2*p1[k])+(-p0[k]+p2[k])*t+(2*p0[k]-5*p1[k]+4*p2[k]-p3[k])*t*t+(-p0[k]+3*p1[k]-3*p2[k]+p3[k])*t*t*t) for k in range(4)])
    result.append(profiles[-1]);return result

def loft(name,profiles,mat,segments=48,steps=5):
    rows=smooth_profile(profiles,steps); verts=[];uv=[];faces=[]
    for z,w,h,r in rows:
        for j in range(segments+1):
            a=TAU*j/segments
            verts.append((math.cos(a)*w,h+math.sin(a)*r,z));uv.append((j/segments,(z+1.7)/3.4))
    stride=segments+1
    for i in range(len(rows)-1):
        for j in range(segments):
            a=i*stride+j;faces.append((a,a+1,a+stride+1,a+stride))
    faces.extend([tuple(range(segments-1,-1,-1)),tuple((len(rows)-1)*stride+j for j in range(segments))])
    return mesh(name,verts,faces,mat,uv)

def reset():
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)


def car():
    reset()
    folder=ROOT/'assets/textures/comet';folder.mkdir(parents=True,exist_ok=True)
    # Cylindrical UV: U around the body, V along its length. Original deterministic paint.
    n=1024;u=np.arange(n)[None,:]/n;v=np.arange(n)[:,None]/n
    rng=np.random.default_rng(407)
    base=np.zeros((n,n,3));base[:]=(20,91,174)
    base+=rng.normal(0,1.15,(n,n,1))
    base+=np.cos((u-.25)*TAU)[...,None]*np.array([3,8,12])
    distance=np.abs(u-.25)
    base[:,(distance[0]<.032)]=(64,198,200)
    base[:,(distance[0]<.023)]=(11,36,58)
    base[:,(distance[0]<.017)]=(248,166,52)
    png(folder/'comet_paint_basecolor.png',np.clip(base,0,255))
    orm=np.empty((n,n,3),dtype=np.uint8);orm[:,:,0]=255;orm[:,:,1]=64;orm[:,:,2]=100
    orm[:,distance[0]<.017,1]=76;orm[:,distance[0]<.017,2]=60
    png(folder/'comet_paint_orm.png',orm)
    blue=material('mat_comet_painted_body','165eaf',.38,.25)
    nodes=blue.node_tree.nodes;links=blue.node_tree.links;bsdf=nodes.get('Principled BSDF')
    tex=nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(folder/'comet_paint_basecolor.png'));links.new(tex.outputs['Color'],bsdf.inputs['Base Color'])
    orm_tex=nodes.new('ShaderNodeTexImage');orm_tex.image=bpy.data.images.load(str(folder/'comet_paint_orm.png'));orm_tex.image.colorspace_settings.name='Non-Color'
    sep=nodes.new('ShaderNodeSeparateColor');links.new(orm_tex.outputs['Color'],sep.inputs['Color']);links.new(sep.outputs['Green'],bsdf.inputs['Roughness']);links.new(sep.outputs['Blue'],bsdf.inputs['Metallic'])
    aqua=material('mat_comet_turquoise','36b9bc',.3,.29)
    orange=material('mat_comet_champagne','f7ad45',.45,.27)
    rubber=material('mat_comet_rubber','182128',0,.88)
    glass=material('mat_comet_glass','41677e',.15,.18)
    dark=material('mat_comet_graphite','112631',.35,.34)
    silver=material('mat_comet_alloy','bfdae0',.72,.24)
    red=material('mat_comet_tail_lens','ff4f30',.05,.27,.35)
    lamp=material('mat_comet_head_lens','e3f6f2',.1,.2,.3)
    body_profiles=[(-1.62,.50,-.01,.14),(-1.48,.78,.045,.23),(-1.04,.92,.10,.28),(-.48,.86,.11,.28),(.25,.87,.1,.29),(.96,.99,.13,.32),(1.38,.91,.08,.27),(1.56,.72,.035,.20)]
    body=loft('Body',body_profiles,blue)
    body_rows=smooth_profile(body_profiles,12)
    def body_x(y,z):
        row=min(body_rows,key=lambda r:abs(r[0]-z)); _,w,h,r=row
        return w*math.sqrt(max(.02,1-((y-h)/r)**2))+.008
    canopy_profiles=[(-.78,.47,.37,.035),(-.51,.54,.52,.16),(-.12,.57,.60,.27),(.35,.56,.58,.28),(.72,.48,.47,.17),(.9,.36,.405,.015)]
    loft('Canopy',canopy_profiles,glass,40,5)
    # Subtle cross frames divide windshield, side glazing and rear window.
    for z_target in [-.43,.48]:
        z,w,h,r=min(smooth_profile(canopy_profiles,12),key=lambda p:abs(p[0]-z_target))
        tube('WindowFrame',[(math.cos(math.pi*i/32)*w*1.012,h+math.sin(math.pi*i/32)*r+.006,z) for i in range(33)],.012,aqua)
    # Roof spine, sculpted rear shoulders and compact integrated ducktail.
    loft('RoofSpine',[(-.30,.15,.805,.025),(-.08,.17,.87,.025),(.36,.16,.865,.025),(.64,.13,.73,.025)],blue,20,4)
    loft('RearLip',[(1.20,.81,.39,.02),(1.37,.88,.405,.035),(1.47,.82,.39,.025)],aqua,24,3)
    for side in [-1,1]:
        # Curved bright trim follows canopy; intentionally opaque glass for mobile cost.
        tube('CanopySeal',[(side*w*.91,h+math.sqrt(1-.91**2)*r+.008,z) for z,w,h,r in smooth_profile(canopy_profiles,7)],.014,dark)
        tube('RoofRail',[(side*w*.78,h+math.sqrt(1-.78**2)*r+.01,z) for z,w,h,r in smooth_profile(canopy_profiles,7)],.018,aqua)
        # Curved shoulder panels and open semicircular wheel arches.
        for z in [-.98,.98]:
            verts=[];uv=[];faces=[]
            for i in range(33):
                a=-.13+(math.pi+.26)*i/32
                for j,(x,r) in enumerate([(.78,.43),(.93,.45),(1.055,.43),(1.065,.398)]):
                    verts.append((side*x,-.025+math.sin(a)*r,z+math.cos(a)*r));uv.append((i/32,j/3))
            for i in range(32):
                for j in range(3):k=i*4+j;faces.append((k,k+1,k+5,k+4))
            mesh('Fender',verts,faces,aqua,uv)
        # Slim door crease/handle and small side inlet.
        tube('DoorSeam',[(side*body_x(y,z),y,z) for y,z in [(.24,-.52),(.14,-.48),(-.035,-.22),(-.025,.32),(.13,.44),(.24,.4)]],.005,dark)
        box('DoorHandle',(side*body_x(.22,.22),.22,.22),(.022,.022,.10),silver,.01)
        ellipsoid('SideIntake',(side*.87,.10,.42),(.04,.14,.35),dark,20,10)
        ellipsoid('Mirror',(side*.89,.48,-.44),(.25,.13,.29),aqua,20,10)
        box('MirrorStem',(side*.77,.40,-.42),(.16,.025,.025),dark,.01)
        # Front inset lamps: black housing, metallic rim and milky glass lens.
        ellipsoid('HeadHousing',(side*.60,.20,-1.38),(.43,.25,.22),dark,24,12)
        ellipsoid('HeadLamp',(side*.60,.22,-1.475),(.32,.16,.08),lamp,24,10)
        tube('HeadBrow',[(side*.42,.30,-1.45),(side*.59,.34,-1.43),(side*.78,.30,-1.40)],.014,orange)
        # Recessed rear lamps use concentric lens rings instead of raised coloured blobs.
        cylinder('TailCavity',(side*.60,.24,1.565),.185,.07,dark,(0,0,1),40)
        ring('TailBezel',(side*.60,.24,1.608),.152,.018,orange)
        ring('TailLED',(side*.60,.24,1.625),.119,.023,red)
        cylinder('TailInner',(side*.60,.24,1.619),.09,.015,dark,(0,0,1),32)
        # Deep exhaust bores: dark inset plus actual open rim.
        cylinder('ExhaustBore',(side*.32,-.08,1.59),.116,.035,rubber,(0,0,1),32)
        ring('ExhaustRim',(side*.32,-.08,1.635),.116,.018,silver)
        ring('ExhaustInnerRim',(side*.32,-.08,1.62),.085,.009,dark)
    box('FrontSplitter',(0,-.17,-1.43),(1.5,.10,.32),dark,.04)
    box('FrontIntake',(0,.015,-1.64),(.65,.13,.065),dark,.045)
    for x in [-.22,-.11,0,.11,.22]:box('IntakeFin',(x,.015,-1.681),(.012,.105,.012),silver,.003)
    box('RearDiffuser',(0,-.13,1.39),(1.33,.20,.35),dark,.065)
    tube('RearAccent',[(-.77,-.10,1.46),(-.58,.06,1.56),(0,.065,1.61),(.58,.06,1.56),(.77,-.10,1.46)],.025,orange)
    for x in [-.53,-.17,.17,.53]:box('DiffuserFin',(x,-.22,1.46),(.018,.16,.25),dark,.007)
    static=list(bpy.context.scene.objects)
    for obj in static:
        if obj.type=='MESH':unwrap(obj)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'art/source/comet/comet-body-editable.blend'))
    body=join(static,'Body')
    # Wheels are individually joined, pivoted at the wheel centre and parented to named axles.
    for side in [-1,1]:
        for z in [-.98,.98]:
            before=set(bpy.context.scene.objects)
            for a,r,w in [(0,.365,.26)]:
                cylinder('Tire',(side*.93,-.025,z),r,w,rubber,(1,0,0),40)
            ring('Sidewall',(side*1.065,-.025,z),.30,.023,rubber,'x')
            cylinder('WheelInset',(side*1.068,-.025,z),.247,.018,dark,(1,0,0),32)
            ring('AlloyRim',(side*1.080,-.025,z),.225,.018,silver,'x')
            for i in range(5):
                a=TAU*i/5
                p0=(side*1.093,-.025+math.cos(a)*.064,z+math.sin(a)*.064)
                p1=(side*1.093,-.025+math.cos(a+.13)*.208,z+math.sin(a+.13)*.208)
                tube('Spoke',[p0,p1],.026,silver)
            cylinder('Hub',(side*1.10,-.025,z),.071,.016,orange,(1,0,0),24)
            # Subtle tread strips break the cylinder silhouette without texture transparency.
            for i in range(28):
                a=TAU*i/28
                pts=[(side*.82,-.025+math.cos(a)*.366,z+math.sin(a)*.366),(side*.93,-.025+math.cos(a+.055)*.367,z+math.sin(a+.055)*.367),(side*1.035,-.025+math.cos(a)*.366,z+math.sin(a)*.366)]
                tube('Tread',pts,.007,dark,sides=4)
            parts=list(set(bpy.context.scene.objects)-before)
            for obj in parts:unwrap(obj)
            wheel=join(parts,'Wheel')
            pivot=Vector(xyz((side*.93,-.025,z)))
            for vert in wheel.data.vertices:vert.co-=pivot
            wheel.location=pivot
            axle=bpy.data.objects.new(('Front' if z<0 else 'Rear')+('Left' if side<0 else 'Right'),None);bpy.context.collection.objects.link(axle);axle.location=pivot
            wheel.parent=axle;wheel.location=(0,0,0)
    flame_mat=material('mat_comet_boost','5cdce7',0,.3,1)
    for side in [-1,1]:
        flame=ellipsoid('ExhaustLeft' if side<0 else 'ExhaustRight',(side*.32,-.08,1.91),(.15,.15,.56),flame_mat,16,8)
        unwrap(flame)
    socket=bpy.data.objects.new('BoostSocket',None);bpy.context.collection.objects.link(socket);socket.location=xyz((0,0,1.65))
    save_export('comet',ROOT/'assets/models/comet_v04.glb')


def save_export(name,path):
    folder=ROOT/'art/source'/('comet' if name=='comet' else 'cloud_carnival');folder.mkdir(parents=True,exist_ok=True)
    for obj in bpy.context.scene.objects:
        if obj.type=='MESH':unwrap(obj)
    bpy.context.scene.unit_settings.system='METRIC';bpy.context.scene.unit_settings.scale_length=1
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/(name+'.blend')))
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,export_apply=True,export_texcoords=True,export_normals=True,export_materials='EXPORT',export_extras=True)
    stats=[]
    for o in bpy.context.scene.objects:
        if o.type=='MESH':
            o.data.calc_loop_triangles();stats.append({'name':o.name,'triangles':len(o.data.loop_triangles),'uv_layers':len(o.data.uv_layers),'materials':len(o.data.materials)})
    report={'asset':name,'blender':bpy.app.version_string,'source':'Original deterministic geometry and procedural textures; no third-party assets','game_axes':'-Z forward, +Y up, metres','meshes':stats,'triangles':sum(o['triangles'] for o in stats)}
    (folder/(name+'-manifest.json')).write_text(json.dumps(report,indent=2))
    print('ART EXPORTED',name,report['triangles'])



def environment():
    reset()
    folder=ROOT/'assets/textures/cloud_carnival';folder.mkdir(parents=True,exist_ok=True)
    n=1024;y,x=np.mgrid[0:n,0:n]/n
    row=np.floor(y*4);tx=(x*4+row%2*.5)%1;ty=(y*4)%1
    grout=(np.minimum(tx,1-tx)<.010)|(np.minimum(ty,1-ty)<.010)
    bevel=np.minimum.reduce([tx,1-tx,ty,1-ty])
    tile=(np.floor(x*4+row%2*.5)+row*7)%13
    rng=np.random.default_rng(404)
    shade=(tile-6)*.65+np.minimum(bevel/.05,1)*4+rng.normal(0,.6,(n,n))
    base=np.stack([218+shade,200+shade,167+shade],axis=-1)
    base[grout]=(183,168,143)
    png(folder/'limestone_basecolor.png',np.clip(base,0,255))
    rough=np.full((n,n,3),220);rough[grout]=244
    png(folder/'limestone_roughness.png',rough)
    cream=material('mat_cloud_limestone','e8d8bd',0,.78)
    edge=material('mat_cloud_ivory','fcf1d9',0,.55)
    gold=material('mat_cloud_brass','dca445',.55,.30)
    teal=material('mat_cloud_oxidized_copper','267f8c',.25,.40)
    glass=material('mat_cloud_dome_glass','42869a',.35,.22)
    dark=material('mat_cloud_window_recess','173f51',.1,.6)
    leaf=material('mat_cloud_foliage','44775e',0,.9)
    moss=material('mat_cloud_moss','85a578',0,.95)
    flower=material('mat_cloud_petals','eeb59b',0,.7)
    # Stepped stone podium, sixteen radial pilasters and a glass hemispherical dome.
    for y,r,h,mat in [(.35,12,.7,cream),(.8,11.4,.2,gold),(1.2,10.8,.6,edge),(7.3,9.7,12,cream),(13.4,10.1,.45,gold),(13.8,10.5,.35,edge),(14.2,9.8,.4,teal)]:
        cylinder('Foundation',(0,y,0),r,h,mat,vertices=64)
    for i in range(16):
        a=TAU*i/16
        radial=Vector((math.sin(a),0,math.cos(a)))
        # Blue inset windows with a stone arch over each; repeated reusable architectural rhythm.
        for level in [4.5,9.9]:
            c=radial*9.72+Vector((0,level,0))
            win=box('Recess',c,(1.35,2.5,.10),dark,.12);win.rotation_euler[2]=-a
            pane=box('Window',radial*9.79+Vector((0,level+.05,0)),(.96,2.2,.10),glass,.13);pane.rotation_euler[2]=-a
            tangent=Vector((math.cos(a),0,-math.sin(a)))
            arch=[]
            for j in range(17):
                t=math.pi*j/16
                p=radial*9.86+tangent*(math.cos(t)*.78)+Vector((0,level+.92+math.sin(t)*.75,0));arch.append(p)
            tube('WindowArch',arch,.11,edge)
            tube('Mullion',[radial*9.89+Vector((0,level-.85,0)),radial*9.89+Vector((0,level+1.35,0))],.035,gold,sides=4)
        c=Vector((math.sin(a+.15)*9.81,7.2,math.cos(a+.15)*9.81))
        cylinder('Pilaster',c,.23,11.6,edge,vertices=12)
    for y in [1.7,7.4,13.1]:
        ring('Cornice',(0,y,0),9.82,.16,edge,'y',64)
    # Dome is a proper lathed mesh; its ribs are independent slender brass tubes.
    verts=[];uv=[];faces=[]
    for i in range(13):
        t=(math.pi/2)*i/12
        for j in range(65):
            a=TAU*j/64
            verts.append((9.25*math.cos(t)*math.sin(a),14.4+7.7*math.sin(t),9.25*math.cos(t)*math.cos(a)));uv.append((j/64,i/12))
    for i in range(12):
        for j in range(64):k=i*65+j;faces.append((k,k+1,k+66,k+65))
    mesh('GlassDome',verts,faces,glass,uv)
    for i in range(12):
        a=TAU*i/12
        pts=[]
        for j in range(25):
            t=math.pi/2*j/24;pts.append((9.3*math.cos(t)*math.sin(a),14.45+7.72*math.sin(t),9.3*math.cos(t)*math.cos(a)))
        tube('DomeRib',pts,.11,gold)
    for t in [.35,.72,1.12]:ring('DomeLatitude',(0,14.45+7.72*math.sin(t),0),9.3*math.cos(t),.07,gold,'y',64)
    cylinder('Lantern',(0,22.2,0),.68,1.0,edge,vertices=24)
    cylinder('Finial',(0,23.3,0),.55,1.6,gold,vertices=24,top=0)
    # Welcoming entrance with layered arch facing the approach (+Z).
    box('EntryRecess',(0,3.3,9.72),(3.8,4.0,.16),dark,.2)
    for x in [-2.3,2.3]:
        cylinder('EntryColumn',(x,3.5,10.2),.30,4.3,edge,vertices=16)
        cylinder('EntryCapital',(x,5.65,10.2),.43,.3,gold,vertices=16)
    for r in [2.22,2.56]:tube('EntryArch',[(math.cos(math.pi*i/32)*r,5.6+math.sin(math.pi*i/32)*r,10.2) for i in range(33)],.16,edge)
    box('EntryDoor',(0,3.1,9.87),(2.8,3.5,.13),teal,.1)
    tube('DoorSeam',[(0,1.4,9.96),(0,4.8,9.96)],.035,gold)
    for z in [10.7,11.3,11.9]:box('EntrySteps',(0,.65-(z-10.7)*.2,z),(5.4,.4,.7),cream,.07)
    # Armillary sphere makes the silhouette uniquely astronomical.
    at=Vector((12,15.5,-1))
    cylinder('ArmillaryPedestal',(12,6.2,-1),1.45,12,edge,vertices=24)
    cylinder('ArmillaryCollar',(12,12.4,-1),1.8,.4,gold,vertices=32)
    for axis,r in [('x',3.45),('y',3.8),('z',3.45)]:ring('ArmillaryOrbit',at,r,.10,gold,axis,64)
    ellipsoid('ArmillarySun',at,(1.65,1.65,1.65),gold)
    tube('ArmillaryAxis',[(9,11.8,-1),(15,19.2,-1)],.10,gold)
    for i in range(12):
        a=TAU*i/12;ellipsoid('OrbitTick',at+Vector((math.cos(a)*3.8,0,math.sin(a)*3.8)),(.22,.22,.22),edge,12,6)
    # Terrace ornamentation with tall cypress silhouettes, not spherical lollipops.
    for i in range(8):
        a=TAU*i/8+.2;c=Vector((math.sin(a)*13.8,0,math.cos(a)*13.8))
        cylinder('Planter',c+Vector((0,.75,0)),1.25,1.5,cream,vertices=24,top=1.0)
        cylinder('PlanterLip',c+Vector((0,1.5,0)),1.35,.2,gold,vertices=24)
        cylinder('CypressTrunk',c+Vector((0,2,0)),.17,2,gold,vertices=10)
        for j,(y,r) in enumerate([(3.1,1.1),(4.3,.87),(5.25,.55)]):
            ellipsoid('Cypress',c+Vector((0,y,0)),(r*2,2.8,r*1.6),leaf,16,10)
        for k in range(5):
            b=TAU*k/5;ellipsoid('TerraceFlower',c+Vector((math.sin(b),1.65,math.cos(b)))*1,(.32,.25,.32),flower,12,6)
    # Group static pieces by material. Keep named dome and overall hierarchy editable in .blend.
    export_scene_merged('observatory',ROOT/'assets/models/cloud_carnival/observatory_v04.glb')
    reset()
    # Stratified tapered floating island; seeded variation is radial and continuous at seam.
    mats=[material('mat_island_sandstone','a19c91',0,.95),material('mat_island_shadow_rock','6d8490',0,1),material('mat_island_light_rock','c6bba6',0,.9)]
    grass=material('mat_island_turf','739c78',0,.96)
    n=48;levels=[(0,18),(-1.1,19),(-4,17.8),(-8,15),(-13,12),(-19,8),(-25,3.8),(-29,.7)]
    verts=[];uv=[];faces=[]
    for k,(y,r) in enumerate(levels):
        for j in range(n+1):
            a=TAU*j/n;noise=1+.07*math.sin(7*a+.7*k)+.05*math.cos(11*a-.9*k)
            verts.append((math.sin(a)*r*noise,y+.5*math.sin(9*a+k),math.cos(a)*r*noise*.9));uv.append((j/n,k/(len(levels)-1)))
    for k in range(len(levels)-1):
        for j in range(n):
            a=k*(n+1)+j
            faces.extend([(a,a+1,a+n+2),(a,a+n+2,a+n+1)])
    rock=mesh('IslandRock',verts,faces,mats[0],uv,False)
    for m in mats[1:]:rock.data.materials.append(m)
    for i,p in enumerate(rock.data.polygons):p.material_index=(i//9)%3
    cylinder('Turf',(0,.07,0),17.8,.55,grass,vertices=48)
    for i in range(12):
        a=TAU*i/12
        ellipsoid('MossShelf',(math.sin(a)*17,-.8,math.cos(a)*15.3),(4,.65,3),grass,16,8)
    export_scene_merged('floating_island',ROOT/'assets/models/cloud_carnival/floating_island_v04.glb')


def export_scene_merged(name,path):
    # Preserve unmerged editable objects in a source .blend; GLB groups by material to reduce draw calls.
    folder=ROOT/'art/source/cloud_carnival';folder.mkdir(parents=True,exist_ok=True)
    for o in bpy.context.scene.objects:
        if o.type=='MESH':unwrap(o)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/(name+'-editable.blend')))
    groups={}
    for o in list(bpy.context.scene.objects):
        if o.type=='MESH':groups.setdefault(o.data.materials[0].name,[]).append(o)
    for key,objects in groups.items():join(objects,key)
    save_export(name,path)

def clouds():
    reset()
    white=material('mat_cloud_soft_cream','e8edf0',0,1)
    rng=np.random.default_rng(40)
    for i in range(12):
        x=(i%4-1.5)*10;y=math.sin(i*2.3)*2;z=(i//4-1)*8
        ellipsoid('Puff',(x,y,z),(19+rng.uniform(0,5),10+rng.uniform(0,6),17+rng.uniform(0,6)),white,20,12)
    obj=join(list(bpy.context.scene.objects),'Cloud')
    mod=obj.modifiers.new('Union of soft lobes','REMESH');mod.mode='VOXEL';mod.voxel_size=1.15;mod.use_smooth_shade=True;apply(obj)
    mod=obj.modifiers.new('Soften cloud outline','SMOOTH');mod.factor=1.2;mod.iterations=4;apply(obj)
    mod=obj.modifiers.new('Distant cloud budget','DECIMATE');mod.ratio=.35;apply(obj)
    unwrap(obj)
    save_export('cloud',ROOT/'assets/models/cloud_carnival/cloud_v04.glb')

def bridge():
    reset()
    stone=material('mat_bridge_ivory','ead9bb',0,.8)
    trim=material('mat_bridge_ochre','d5bb8e',0,.8)
    verts=[];uv=[];faces=[]
    n=32
    for i in range(n+1):
        a=math.pi*i/n
        z=math.cos(a)*8;bottom=-10+math.sin(a)*8
        for x,y in [(-.6,-.85),(.6,-.85),(.6,bottom),(-.6,bottom)]:
            verts.append((x,y,z));uv.append((i/n,(y+10)/10))
    for i in range(n):
        for j in range(4):k=i*4+j;faces.append((k,i*4+(j+1)%4,(i+1)*4+(j+1)%4,k+4))
    faces.extend([(3,2,1,0),(n*4,n*4+1,n*4+2,n*4+3)])
    mesh('ArchSpandrel',verts,faces,stone,uv)
    for side in [-1,1]:
        tube('ArchRim',[(side*.66,-10+math.sin(math.pi*i/32)*8,math.cos(math.pi*i/32)*8) for i in range(33)],.13,trim)
    for z in [-8,8]:
        box('Pier',(0,-10,z),(1.6,18,1.7),stone,.12)
        box('PierCapital',(0,-1.1,z),(2.1,.6,2.2),trim,.08)
    export_scene_merged('bridge_arch',ROOT/'assets/models/cloud_carnival/bridge_arch_v04.glb')

if __name__ == '__main__':
    if ASSET=='comet':car()
    elif ASSET=='environment':environment()
    elif ASSET=='cloud':clouds()
    elif ASSET=='bridge':bridge()
    else:raise ValueError('Expected comet, environment, cloud or bridge')
