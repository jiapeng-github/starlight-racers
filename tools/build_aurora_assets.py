"""Original Aurora Snowland modular kit. Blender -b -P tools/build_aurora_assets.py.

All helper coordinates use Godot +Y up / -Z front. Eighteen editable sources,
single-surface atlas GLBs, explicit clearances, and a rendered contact sheet.
No external artwork or downloaded meshes are used.
"""
from pathlib import Path
import sys, math, json, random
import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).parent))
import build_art_v04 as h
bpy.context.preferences.filepaths.save_version=0

def material(name, hex_color, metal=0, rough=.5, emission=0):
    """Create explicit English node IDs regardless of saved Blender UI language."""
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    mat.node_tree.nodes.clear()
    shader=mat.node_tree.nodes.new('ShaderNodeBsdfPrincipled');shader.name='Principled BSDF'
    output=mat.node_tree.nodes.new('ShaderNodeOutputMaterial')
    mat.node_tree.links.new(shader.outputs['BSDF'],output.inputs['Surface'])
    shader.inputs['Base Color'].default_value=h.color(hex_color)
    shader.inputs['Metallic'].default_value=metal;shader.inputs['Roughness'].default_value=rough
    if emission:
        shader.inputs['Emission Color'].default_value=h.color(hex_color)
        shader.inputs['Emission Strength'].default_value=emission
    mat.diffuse_color=h.color(hex_color)
    return mat
h.material=material

OUT = ROOT / 'assets/models/aurora_snowland'
SRC = ROOT / 'art/source/aurora_snowland'
TEX = OUT / 'textures'
for folder in (OUT, SRC, TEX, SRC / 'renders'):
    folder.mkdir(parents=True, exist_ok=True)

PALETTE = ['f2f8ff','bedbe9','24626b','154550','c88d5d','654735','277f96','eecb82',
           'ffd691','6ba4ca','b0e4f2','526a86','918abd','9cece8','f5e6c9','203e53']
# Snow, ice, wood and metal keep visibly different roughness. All are opaque.
ROUGH = [.87,.90,.82,.88,.76,.85,.32,.32,.38,.28,.25,.82,.48,.35,.72,.78]
METAL = [0,0,0,0,0,0,.35,.65,0,.05,.05,0,.1,0,0,.12]
M = [h.material('AuroraPalette_%02d'%i, c, METAL[i], ROUGH[i], 1.3 if i in [8,13] else 0)
     for i,c in enumerate(PALETTE)]
albedo = np.zeros((1024,1024,3),dtype=np.uint8)
orm = np.zeros_like(albedo)
emission = np.zeros_like(albedo)
for i,c in enumerate(PALETTE):
    x,y=i%4*256,i//4*256
    rgb=np.array([int(c[j:j+2],16) for j in [0,2,4]])
    # Broad hand-painted tonal ramp, no noisy screen-space shimmer.
    ramp=np.linspace(.94,1.015,256)[:,None,None]
    albedo[y:y+256,x:x+256]=np.clip(rgb*ramp,0,255)
    orm[y:y+256,x:x+256]=[255,int(ROUGH[i]*255),int(METAL[i]*255)]
    if i in [8,13]: emission[y:y+256,x:x+256]=rgb
for filename, pixels in [('aurora-albedo.png',albedo),('aurora-orm.png',orm),('aurora-emission.png',emission)]:
    h.png(TEX / filename,pixels)
atlas=h.material('AuroraSharedAtlas','ffffff')
nodes=atlas.node_tree.nodes;links=atlas.node_tree.links;bs=nodes.get('Principled BSDF')
def texture(name,noncolor=False):
    node=nodes.new('ShaderNodeTexImage');node.image=bpy.data.images.load(str(TEX/name));node.image.pack()
    if noncolor:node.image.colorspace_settings.name='Non-Color'
    node.interpolation='Linear'
    return node
links.new(texture('aurora-albedo.png').outputs['Color'],bs.inputs['Base Color'])
sep=nodes.new('ShaderNodeSeparateColor');links.new(texture('aurora-orm.png',True).outputs['Color'],sep.inputs['Color'])
links.new(sep.outputs['Green'],bs.inputs['Roughness']);links.new(sep.outputs['Blue'],bs.inputs['Metallic'])
links.new(texture('aurora-emission.png').outputs['Color'],bs.inputs['Emission Color'])
bs.inputs['Emission Strength'].default_value=1.35
bs.inputs['Coat Weight'].default_value=.06

reports=[]
preview_meshes=[]
TREES_ONLY='--trees-only' in sys.argv

def box(name,at,size,m,bevel=.06):
    obj=h.box(name,at,size,M[m])
    if bevel:
        mod=obj.modifiers.new('Rounded handmade edge','BEVEL');mod.width=bevel;mod.segments=2
        mod=obj.modifiers.new('Weighted smooth corners','WEIGHTED_NORMAL');mod.keep_sharp=True
        h.apply(obj)
    return obj

def beam(name,a,b,r,m,sides=10):
    mid=tuple((a[i]+b[i])/2 for i in range(3));v=Vector(b)-Vector(a)
    return h.cylinder(name,mid,r,v.length,M[m],tuple(v.normalized()),sides)

def radial(name,at,profile,m,phase=0,lobes=7,sides=32):
    """Continuous rounded organic tier, with a scalloped undercut silhouette."""
    verts=[];faces=[]
    for row,(height,radius,wobble) in enumerate(profile):
        for j in range(sides):
            a=j*math.tau/sides
            r=radius*(1+.075*math.sin(a*lobes+phase)+.035*math.sin(a*3+.6))
            y=height+wobble*(.4+.6*math.sin(a*lobes+phase))
            verts.append((at[0]+math.cos(a)*r,at[1]+y,at[2]+math.sin(a)*r))
    for row in range(len(profile)-1):
        for j in range(sides):
            a=row*sides+j;b=row*sides+(j+1)%sides
            faces.append((a,b,b+sides,a+sides))
    faces += [tuple(range(sides-1,-1,-1)),tuple((len(profile)-1)*sides+j for j in range(sides))]
    return h.mesh(name,verts,faces,M[m],smooth=True)

def rock(name,at,size,m,seed=0,levels=5):
    rng=random.Random(seed);n=9;verts=[];faces=[]
    shape=[(0,.88),(.18,1),(.51,.87),(.80,.61),(1,.18)]
    for k,(height,radius) in enumerate(shape):
        for j in range(n):
            a=math.tau*j/n+.07*k
            r=radius*(.88+.18*rng.random())
            verts.append((at[0]+math.cos(a)*r*size[0]*.5,
                          at[1]+(height+(.035*rng.random() if k else 0))*size[1],
                          at[2]+math.sin(a)*r*size[2]*.5))
    for k in range(4):
        for j in range(n):
            a=k*n+j;b=k*n+(j+1)%n
            faces.append((a,b,b+n,a+n))
    faces += [tuple(range(n-1,-1,-1)),tuple(4*n+j for j in range(n))]
    return h.mesh(name,verts,faces,M[m],smooth=False)

def snow_drift(name,at,size,seed=0):
    rng=random.Random(seed)
    profile=[(0,.75,.0),(.13,1,.015),(.42,1.03,.035),(.76,.83,.035),(.94,.5,.018),(1,.025,0)]
    obj=radial(name,at,[(y*size[1],r*size[0]/2,w*size[1]) for y,r,w in profile],0,seed*.4,5,32)
    # radial is circular in XZ; this scale changes only the depth around its origin.
    for v in obj.data.vertices:v.co.y = -at[2]+(v.co.y+at[2])*size[2]/size[0]
    return obj

def star(name,at,radius,m,depth=.12):
    rim=[]
    for j in range(10):
        a=math.pi/2+j*math.pi/5;r=radius*(1 if j%2==0 else .45)
        rim.append((at[0]+math.cos(a)*r,at[1]+math.sin(a)*r))
    verts=[(x,y,at[2]+d) for d in [-depth/2,depth/2] for x,y in rim]
    faces=[tuple(range(9,-1,-1)),tuple(range(10,20))]
    faces += [(j,(j+1)%10,(j+1)%10+10,j+10) for j in range(10)]
    return h.mesh(name,verts,faces,M[m],smooth=False)

def export(name,design,clearance=None):
    if TREES_ONLY and not name.startswith('snow_pine_'):
        h.reset()
        return
    objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
    for obj in objects:
        h.apply(obj)
        for layer in list(obj.data.uv_layers):obj.data.uv_layers.remove(layer)
        obj.data.uv_layers.new(name='UVMap')
        lo=min(v.co.z for v in obj.data.vertices);hi=max(v.co.z for v in obj.data.vertices)
        for poly in obj.data.polygons:
            mat=obj.data.materials[poly.material_index]
            idx=int(mat.name.split('_')[1].split('.')[0])
            for li in poly.loop_indices:
                v=obj.data.vertices[obj.data.loops[li].vertex_index].co
                u=.28+.44*(.5+.5*math.sin(v.x*.31+v.y*.23))
                t=(v.z-lo)/max(.01,hi-lo)
                obj.data.uv_layers.active.data[li].uv=((idx%4+u)/4,(3-idx//4+.18+.64*t)/4)
        obj.data.materials.clear();obj.data.materials.append(atlas)
        for p in obj.data.polygons:p.material_index=0
    bpy.context.scene['asset_id']=name
    bpy.context.scene['design']=design
    bpy.context.scene['coordinates']='Blender Z-up source; export Godot Y-up, front -Z; origin ground centre'
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(name+'.blend')))
    obj=h.join(objects,name)
    obj.data.calc_loop_triangles()
    # One shared material slot and one mesh surface, friendly to MultiMesh.
    obj.data.materials.clear();obj.data.materials.append(atlas)
    for p in obj.data.polygons:p.material_index=0
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',use_selection=False,export_yup=True)
    coords=[(v.co.x,v.co.z,-v.co.y) for v in obj.data.vertices]
    lo=[round(min(c[i] for c in coords),3) for i in range(3)]
    hi=[round(max(c[i] for c in coords),3) for i in range(3)]
    report={'id':name,'triangles':len(obj.data.loop_triangles),'surfaces':1,'bytes':(OUT/(name+'.glb')).stat().st_size,
            'bounds_min':lo,'bounds_max':hi,'size':[round(hi[i]-lo[i],3) for i in range(3)],
            'front':'-Z','origin':'ground centre','design':design}
    if clearance:report['clearance']=clearance
    reports.append(report)
    mesh=obj.data.copy();mesh.use_fake_user=True;preview_meshes.append((name,mesh))
    print('AURORA_ASSET',json.dumps(report),flush=True)
    h.reset()

h.reset()
# Each evergreen consists of staggered radial branch clusters, not concentric
# white skirts. Snow covers the upper inner surfaces and leaves green tips,
# hanging lower boughs, branch gaps and selected bare clusters visible.
def pine_bough(name,base,radius,angle,colour,snow=True,seed=0):
    rng=random.Random(seed);side=Vector((math.cos(angle),0,-math.sin(angle)))
    outward=Vector((math.sin(angle),0,math.cos(angle)))
    # distance, height, half-width, half-height; organic tapered branch volume.
    rings=[(.08,.72,.17,.26),(.28,.62,.38,.35),(.51,.43,.44,.28),
           (.74,.22,.33,.20),(.91,.11,.17,.10),(1.02,.13,.015,.018)]
    def build(label,rows,mat,sides=12):
        verts=[];faces=[]
        for distance,height,width,vertical in rows:
            for q in range(sides):
                a=q*math.tau/sides
                p=Vector(base)+outward*(distance*radius)+side*(math.cos(a)*width*radius)
                p.y+=height*radius+math.sin(a)*vertical*radius
                verts.append(tuple(p))
        for row in range(len(rows)-1):
            for q in range(sides):
                k=row*sides+q;n=row*sides+(q+1)%sides
                faces.append((k,n,n+sides,k+sides))
        faces += [tuple(range(sides-1,-1,-1)),tuple((len(rows)-1)*sides+q for q in range(sides))]
        return h.mesh(label,verts,faces,M[mat],smooth=True)
    build(name+'_EvergreenBough',rings,colour)
    if snow:
        # A convex snow pillow follows only the upper branch surface. It stops
        # before the pointed green tip and shifts sideways between branches.
        rows=[]
        for idx,(distance,height,width,vertical) in enumerate(rings[:-1]):
            width*=.73+rng.uniform(-.06,.05)
            height+=vertical*.70+.055
            vertical=.07 if idx in [0,4] else .12
            if idx==0:width*=.55
            if idx==4:width*=.20;distance-=.03
            rows.append((distance,height,width,vertical))
        build(name+'_IndividualSnowPillow',rows,0)

for variant,(height,radius,tiers) in enumerate([(10.35,2.85,4),(13.0,2.7,5),(8.55,3.05,3)]):
    h.cylinder('BarkedTrunk',(0,height*.43,0),.31,height*.86,M[5],vertices=12,top=.10)
    radial('NarrowEvergreenCore',(0,.55,0),[(0,radius*.40,0),(height*.36,radius*.31,0),
            (height*.71,radius*.17,0),(height-.62,.025,0)],3,.3+variant,6,20)
    for j in range(tiers):
        base=1.05+j*(height-3.0)/tiers
        r=radius*(1-j/(tiers+.1)*.72)
        branches=6 if variant==1 else 5
        for k in range(branches):
            angle=k*math.tau/branches+j*.59+variant*.42
            uneven=.12*math.sin(k*2.7+j*1.3)
            origin=(.10*math.sin(j+variant),base+uneven,.10*math.cos(j*1.6))
            pine_bough('Tier%d_Branch%d'%(j,k),origin,r*(1+.05*math.sin(k*3+j)),angle,
                        2 if (j+k)%3 else 3,snow=(k+j+variant)%5!=2,seed=variant*100+j*10+k)
    # Slender high leader retains the unmistakable fir apex, only its tip snowed.
    radial('TopLeaderNeedles',(0,height-2.15,0),[(0,.64,0),(.5,.57,0),(1.40,.24,0),(2.08,.015,0)],2,variant,5,20)
    radial('TopLeaderSnow',(0,height-1.45,0),[(0,.24,.04),(.14,.41,.04),(.52,.32,.02),(1.20,.13,0),(1.50,.012,0)],0,variant+.4,5,20)
    snow_drift('TrunkSnowSkirt',(0,0,0),(1.9,.30,1.8),variant)
    export('snow_pine_%d'%variant,'Staggered radial evergreen boughs with individual offset snow pillows, exposed green tips and branch gaps; %d tiers'%tiers)

# Faceted blue ice, separate planes support glossy ice highlights.
for variant,dimensions in enumerate([(5.8,4.0,4.4),(7.6,7.8,5.4),(9.2,5.4,4.6)]):
    rock('GlacialCore',(0,0,0),dimensions,9,31+variant)
    for j in range(3):
        a=(j/3)*math.tau+.4;rr=dimensions[0]*.24
        size=(dimensions[0]*.30,dimensions[1]*(.58+j*.09),dimensions[2]*.38)
        rock('TranslucentLookingOpaqueFacet', (math.cos(a)*rr,0,math.sin(a)*dimensions[2]*.22),size,10 if j%2 else 9,66+j+variant)
    snow_drift('WindPackedSnowFoot',(0,0,.2),(dimensions[0]*1.03,.50,dimensions[2]*1.04),variant)
    snow_drift('SnowShelf',(-dimensions[0]*.10,dimensions[1]*.77,0),(dimensions[0]*.43,.34,dimensions[2]*.42),variant+2)
    export('ice_rock_%d'%variant,'Layered opaque glacial rock facets with thick snow shelves; no alpha sorting')

def window(center,width=1.65,height=1.85,side=False):
    # Front-facing and side-facing assemblies; mullions are true raised geometry.
    before=set(bpy.context.scene.objects)
    x,y,z=center
    box('WindowDarkReveal',(x,y,z),(width+.36,height+.36,.18),5,.06)
    box('HoneyGlass',(x,y,z-.14),(width,height,.08),8,.045)
    for dx in [-width/2-.07,width/2+.07]:box('WindowJamb',(x+dx,y,z-.22),(.14,height+.27,.20),14,.035)
    for dy in [-height/2-.07,height/2+.07]:box('WindowFrame',(x,y+dy,z-.22),(width+.27,.14,.20),14,.035)
    box('WindowMullion',(x,y,z-.23),(.09,height,.18),5,.02)
    box('WindowTransom',(x,y+.12,z-.23),(width,.09,.18),5,.02)
    snow_drift('SillSnow',(x,y-height/2-.15,z-.28),(width+.6,.22,.5),4)
    if side:
        # Rotate all parts about the assembly centre to face outward +X.
        from mathutils import Matrix
        pivot=Vector(h.xyz(center));rot=Matrix.Translation(pivot)@Matrix.Rotation(-math.pi/2,4,'Z')@Matrix.Translation(-pivot)
        for obj in set(bpy.context.scene.objects)-before:obj.matrix_world=rot@obj.matrix_world

def roof(name,width,depth,eave,rise,thick,m):
    # Cross-section follows the pitched roof and rounded chamfered drip edge.
    pts=[(-width/2,eave),(-width/2+.14,eave-.12),(0,eave+rise-thick),(width/2-.14,eave-.12),(width/2,eave),
         (width/2-.10,eave+thick),(0,eave+rise+thick),(-width/2+.10,eave+thick)]
    verts=[(x,y,z) for z in [-depth/2,depth/2] for x,y in pts];n=len(pts)
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,n*2))]+[(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)]
    obj=h.mesh(name,verts,faces,M[m],smooth=False)
    mod=obj.modifiers.new('Soft snow roof edge','BEVEL');mod.width=.13 if m==0 else .05;mod.segments=3
    mod=obj.modifiers.new('Roof corner normals','WEIGHTED_NORMAL');h.apply(obj)
    return obj

for variant in range(2):
    width=8.0 if variant==0 else 10.0;depth=7.0 if variant==0 else 8.4
    eave=5.25 if variant==0 else 6.1;rise=2.6 if variant==0 else 3.0
    box('StoneFoundation',(0,.32,0),(width+.5,.64,depth+.5),11,.18)
    box('HoneyTimberBody',(0,eave/2,0),(width,eave,depth),4,.12)
    # Gable infill, front and rear deep grain boards.
    for zz in [-depth/2,depth/2]:
        verts=[(-width/2,eave,zz),(width/2,eave,zz),(0,eave+rise,zz)]
        h.mesh('TimberGable',verts,[(0,1,2)],M[4],smooth=False)
    for y in np.arange(.70,eave,.62):
        box('FrontWeatherboard',(0,float(y),-depth/2-.025),(width,.045,.06),5,.008)
        box('SideWeatherboard',(width/2+.025,float(y),0),(.06,.045,depth),5,.008)
    for x in [-width/2+.15,width/2-.15]:
        for z in [-depth/2-.10,depth/2+.10]:box('CornerTimber',(x,eave/2,z),(.35,eave,.34),5,.06)
    roof('ExposedCopperRoof',width+1.25,depth+1.4,eave,rise,.20,6)
    roof('ThickRoundedRoofSnow',width+1.43,depth+1.55,eave+.30,rise,.36,0)
    # Front A-frame and a soft bank over each eave, avoiding planar snow texture.
    for s in [-1,1]:beam('GableFrame',(s*(width/2+.35),eave+.10,-depth/2-.76),(0,eave+rise+.12,-depth/2-.76),.14,14)
    beam('GableTie',(-width/2,eave-.12,-depth/2-.78),(width/2,eave-.12,-depth/2-.78),.11,5)
    for side in [-1,1]:
        for j in range(6):
            snow_drift('EaveSnowScallop',(side*(width/2+.56),eave+.17,-depth*.45+j*depth*.18),(.50,.30,1.4),j)
    box('DoorFrame',(0,1.6,-depth/2-.15),(1.8,3.2,.3),5,.10)
    box('Door',(0,1.5,-depth/2-.34),(1.48,2.9,.12),6,.06)
    box('DoorGlass',(0,2.15,-depth/2-.42),(1.0,.95,.06),8,.06)
    h.ellipsoid('BrassDoorKnob',(.49,1.26,-depth/2-.46),(.14,.14,.14),M[7],12,8)
    for x in [-width*.29,width*.29]:window((x,2.6,-depth/2-.09),1.65,1.85)
    for z in [-depth*.24,depth*.24]:window((width/2+.08,2.7,z),1.65,1.9,True)
    window((0,eave+.88,-depth/2-.09),1.3,1.25)
    box('PorchStep',(0,.19,-depth/2-.80),(3.3,.38,1.5),14,.12)
    # Individually capped stone chimney and softly rounded ground banks.
    box('Chimney',(width*.29,eave+rise-.12,depth*.16),(1.10,2.5,1.15),11,.09)
    box('ChimneyCrown',(width*.29,eave+rise+1.18,depth*.16),(1.38,.22,1.43),14,.08)
    snow_drift('ChimneySnow',(width*.29,eave+rise+1.25,depth*.16),(1.42,.30,1.48),3)
    for x in [-width*.42,width*.43]:snow_drift('WallSnowBank',(x,0,-depth*.40),(2.8,.54,1.8),variant+3)
    star('WarmGableStar',(0,eave+rise-.28,-depth/2-.88),.38,7,.10)
    if variant==1:
        # The larger chalet has a genuine welcoming porch and timber braces,
        # not merely a scaled copy of the smaller cabin.
        for x in [-1.9,1.9]:
            box('PorchTimberPost',(x,1.95,-depth/2-2.15),(.22,3.9,.22),5,.045)
            beam('PorchDiagonalBrace',(x,2.8,-depth/2-2.15),(x*.60,3.8,-depth/2-2.15),.10,14,8)
        porch=roof('PorchCopperCanopy',4.6,2.3,3.75,.6,.13,6)
        porch.location.y=depth/2+1.45
        porch=roof('PorchRoundedSnow',4.8,2.5,3.98,.6,.22,0)
        porch.location.y=depth/2+1.45
        box('PorchWideDeck',(0,.22,-depth/2-1.5),(4.4,.44,2.6),5,.12)
        for x in [-width/2+.4,width/2-.4]:
            beam('FrontDiagonalTimber',(x,3.8,-depth/2-.15),(x*.73,eave-.15,-depth/2-.15),.13,5,8)
        for row in range(2):
            for j in range(4-row):
                h.cylinder('StackedFirewood',(width*.40+.23*row,.24+row*.40,depth/2+.40+j*.38),.23,.9,M[5],(1,0,0),10)
    export('cabin_%d'%variant,'Timber cabin with built gable, copper eaves, thick scalloped snow, raised frames and emissive warm window panes')

def lantern(at,scale=1):
    x,y,z=at
    def p(a,b,c):return(x+a*scale,y+b*scale,z+c*scale)
    h.cylinder('LampFoot',p(0,.15,0),.48*scale,.3*scale,M[11],vertices=12)
    h.cylinder('FlutedLampPost',p(0,2.0,0),.14*scale,3.6*scale,M[6],vertices=12,top=.10*scale)
    for level in [.45,3.58]:h.ring('BrassPostBand',p(0,level,0),.16*scale,.035*scale,M[7],'y',16)
    box('LanternHoneyGlass',p(0,4.12,0),(.76*scale,1.10*scale,.76*scale),8,.07*scale)
    for xx in [-.43,.43]:
        for zz in [-.43,.43]:box('LanternFrame',p(xx,4.12,zz),(.075*scale,1.22*scale,.075*scale),6,.012*scale)
    for level in [3.53,4.72]:box('LanternBase',p(0,level,0),(1.05*scale,.16*scale,1.05*scale),6,.05*scale)
    radial('LanternSnowCap',p(0,4.8,0),[(0,.65*scale,0),(.18*scale,.69*scale,.025*scale),(.45*scale,.35*scale,0),(.52*scale,.02*scale,0)],0,0,4,24)
    h.ellipsoid('BrassLanternFinial',p(0,5.36,0),(.14*scale,.24*scale,.14*scale),M[7],12,8)
lantern((0,0,0));snow_drift('LampSnowFoot',(0,0,0),(1.6,.32,1.5),4)
export('snow_lantern','Opaque honey-glass lantern, gold rings, sculpted snow cap; emissive atlas, no dynamic light')

for name,w,hgt,d in [('snowbank_low',8,1.2,3),('snowbank_tall',10,2,3.5)]:
    snow_drift('WindSculptedBank',(0,0,0),(w,hgt,d),9)
    snow_drift('SnowBankShoulder',(-w*.27,0,d*.10),(w*.5,hgt*.77,d*.85),13)
    export(name,'Soft closed snow berm, asymmetric wind-sculpted shoulder; decorative only')

# A real open ice gateway. Inside surfaces never cross x=±11 below 12m;
# at the centre the elliptical barrel provides 18m clear height.
for side in [-1,1]:
    rock('IcePortalPier',(side*13.4,0,0),(4,12.4,5.0),9,4 if side<0 else 6)
    # Straight inner reveal enforces the intended broad rectangular clearance.
    box('IceInnerReveal',(side*12.1,6,0),(2.2,12,4.2),10,.10)
    snow_drift('IcePierSnowFoot',(side*13,0,0),(4.3,.9,5.2),8)
verts=[];faces=[];steps=28
for j in range(steps+1):
    a=math.pi*j/steps
    for zz in [-2.2,2.2]:
        for extra in [0,2.3]:verts.append((math.cos(a)*(11+extra),12+math.sin(a)*(6+extra),zz))
for j in range(steps):
    k=j*4;n=k+4
    faces += [(k,n,n+1,k+1),(k+2,k+3,n+3,n+2),(k,k+2,n+2,n),(k+1,n+1,n+3,k+3)]
faces += [(0,1,3,2),(steps*4,steps*4+2,steps*4+3,steps*4+1)]
h.mesh('OpenEllipticIceBarrel',verts,faces,M[10],smooth=False)
for zz in [-2.3,2.3]:
    h.tube('GlowingPortalEdge',[(math.cos(math.pi*j/28)*11.25,12+math.sin(math.pi*j/28)*6.22,zz) for j in range(29)],.10,M[13],False,8)
for j in range(7):
    a=math.pi*(j+.5)/7
    snow_drift('PortalCrownSnow',(math.cos(a)*12,12+math.sin(a)*8.3,-.2),(3.1,.65,4.7),j)
export('ice_arch','Open elliptical ice gateway; split-open roof and large camera-safe volume',
       {'inside_width_m':22,'vertical_side_clearance_m':12,'centre_clearance_m':18,'travel_axis':'Z','depth_m':4.6})

rock('IceCrystalPillar',(0,0,0),(3.5,11.8,3.4),9,19)
rock('CrystalShard',(1.3,0,.3),(1.5,6,1.6),10,17)
snow_drift('PillarSnowFoot',(0,0,0),(4.1,.85,3.7),6)
export('ice_pillar','Independent tall faceted ice-wall pillar, place outside track and camera corridor')

# Broad start/finish gate. No low crossbar in the camera or car envelope.
for s in [-1,1]:
    box('GateStoneFoot',(s*11.5,.5,0),(2.4,1,2.5),11,.20)
    beam('GateTimberPost',(s*11.5,.6,0),(s*11.5,12.6,0),.55,5,12)
    for level in [2.0,10.8]:h.ring('GatePostBand',(s*11.5,level,0),.58,.09,M[7],'y',16)
    snow_drift('GateFootSnow',(s*11.5,0,0),(3.2,.55,3),12)
    lantern((s*12.8,0,-.5),.85)
beam('HighGateBeam',(-12.2,12.2,0),(12.2,12.2,0),.47,5,12)
box('TurquoiseWelcomeShield',(0,12.2,-.12),(10.0,2.0,.55),6,.25)
for x in [-4,-2,0,2,4]:star('GateGoldStar',(x,12.25,-.44),.48 if x==0 else .30,7,.14)
snow_drift('GateSnowCap',(0,13.25,0),(11.2,.55,1.1),7)
for side in [-1,1]:
    for j in range(5):
        x=side*(6+j*.95)
        h.mesh('CheckeredPennant',[(x-.42,11.6,-.15),(x+.42,11.6,-.15),(x,10.88,-.15)],[(0,1,2)],M[0 if j%2 else 6],smooth=False)
export('start_gate','Timber and gold star festival gateway with snow cap and pennants',
       {'inside_width_m':21.9,'clear_height_m':10.88,'travel_axis':'Z'})

# Ridge landmark: warm navigation lamp inside an open instrument frame.
h.cylinder('BeaconStoneFoundation',(0,.45,0),2.2,.9,M[11],vertices=16,top=1.85)
h.cylinder('BeaconTurquoiseTower',(0,3.3,0),1.25,5.0,M[6],vertices=12,top=.9)
for y in [1.0,5.7]:h.ring('BeaconGoldCollar',(0,y,0),1.35,.12,M[7],'y',24)
h.cylinder('BeaconHoneyCore',(0,6.8,0),.65,2.2,M[8],vertices=16)
for j in range(6):
    a=j*math.tau/6
    beam('BeaconOpenFrame',(math.cos(a)*1.2,5.9,math.sin(a)*1.2),(math.cos(a)*1.2,7.9,math.sin(a)*1.2),.09,7,8)
radial('BeaconSnowRoof',(0,7.9,0),[(0,1.65,0),(.2,1.72,.03),(.9,.7,0),(1.3,.03,0)],0,0,6)
star('RidgeNavigationStar',(0,10.15,0),1.0,7,.3)
snow_drift('BeaconSnowFoot',(0,0,0),(5,.65,4.9),2)
export('ridge_beacon','Warm star-topped ridge lighthouse, open lamp enclosure and sculpted snow roof')

# Distant mountains retain ridged terrain silhouettes instead of conical props.
for variant in range(2):
    n=48;levels=11;verts=[];faces=[]
    for k in range(levels):
        t=k/(levels-1)
        for j in range(n):
            a=j*math.tau/n
            ridge=.16*math.sin(a*5+.7)+.07*math.sin(a*11+variant)
            r=(1-t)**.85*(1+ridge)*(54+variant*10)
            y=t*(70+variant*14)+math.sin(a*3+variant)*8*math.sin(t*math.pi)
            x=r*math.cos(a)+t*t*(9 if variant else -9)
            z=r*math.sin(a)*.78
            verts.append((x,y,z))
    for k in range(levels-1):
        for j in range(n):faces.append((k*n+j,k*n+(j+1)%n,(k+1)*n+(j+1)%n,(k+1)*n+j))
    faces.append(tuple(range(n-1,-1,-1)))
    obj=h.mesh('RidgedSnowMountain',verts,faces,M[11],smooth=False)
    obj.data.materials.append(M[1]);obj.data.materials.append(M[0])
    for p in obj.data.polygons:
        row=p.index//n
        p.material_index=2 if row>=5+(p.index%7==0) else (1 if row>=2 else 0)
    export('mountain_%d'%variant,'Ridged distant snow massif; three broad rock/snow strata, opaque low-cost horizon mesh')

beam('Signpost',(0,0,0),(0,3.5,0),.16,5,10)
box('SignGoldRim',(0,2.65,0),(2.9,1.65,.20),7,.20)
box('SignTealFace',(0,2.65,-.14),(2.73,1.48,.13),6,.16)
# Broad chevron readable from the chase camera, front -Z, points to +X.
h.mesh('CreamDirectionChevron',[(-.65,3.12,-.23),(-.15,3.12,-.23),(.53,2.65,-.23),(-.15,2.18,-.23),(-.65,2.18,-.23),(.03,2.65,-.23)],[(0,1,2,3,4,5)],M[14],smooth=False)
snow_drift('SignSnowCap',(0,3.38,0),(3.1,.28,.45),2)
snow_drift('SignSnowFoot',(0,0,0),(1.5,.25,1.3),3)
export('direction_sign','Raised ivory chevron on teal-and-gold sign, snow cap; points +X when viewed toward +Z')

if TREES_ONLY:
    previous=json.loads((SRC/'manifest.json').read_text())
    for old in previous['assets']:
        if old['id'].startswith('snow_pine_'):continue
        reports.append(old)
        bpy.ops.import_scene.gltf(filepath=str(OUT/(old['id']+'.glb')))
        obj=h.join([o for o in bpy.context.scene.objects if o.type=='MESH'],old['id'])
        data=obj.data.copy();data.use_fake_user=True;preview_meshes.append((old['id'],data))
        h.reset()
manifest={'revision':2,'source':'Original procedural Blender geometry and original palette atlas; no third-party assets',
          'axes':'GLB Godot +Y up, -Z front; editable Blender +Z up',
          'material':'AuroraSharedAtlas: opaque albedo + roughness/metalness + emissive warm/cyan tiles',
          'atlas_size':[1024,1024],'collision':'Decorative meshes only. Track supplies continuous road and guardrail collision.',
          'assets':reports}
(SRC/'manifest.json').write_text(json.dumps(manifest,indent=2))
(OUT/'manifest.json').write_text(json.dumps(manifest,indent=2))

# Contact sheet: physically rendered exported topology/material, no concept art.
# Each object is normalised only for this overview, actual GLBs keep metre scale.
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=16
scene.render.resolution_x=384;scene.render.resolution_y=320;scene.render.resolution_percentage=100
scene.render.film_transparent=True
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.42,.60,.72,1)
scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.55
scene.view_settings.view_transform='AgX'
thumbs=[]
for index,(name,meshdata) in enumerate(preview_meshes):
    h.reset()
    obj=bpy.data.objects.new(name,meshdata);scene.collection.objects.link(obj)
    size=max(reports[index]['size']);factor=6.3/size;obj.scale=(factor,)*3
    bpy.context.view_layer.update()
    # Ground-centred asset and all cameras are identical after normalisation.
    target=Vector((0,0,2.5 if reports[index]['size'][1]>=size*.55 else 1.25))
    bpy.ops.object.camera_add(location=target+Vector((9,14,9)))
    camera=bpy.context.object;camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO';camera.data.ortho_scale=8.6;scene.camera=camera
    for location,energy,color,sz in [((2,-5,10),1250,(.86,.94,1),7),((-5,1,7),950,(.58,.80,1),6),((4,6,9),1500,(1,.77,.48),5)]:
        bpy.ops.object.light_add(type='AREA',location=location);light=bpy.context.object;light.data.energy=energy;light.data.color=color;light.data.shape='DISK';light.data.size=sz
        light.rotation_euler=(Vector((0,0,2))-light.location).to_track_quat('-Z','Y').to_euler()
    # Label is in camera space, so it does not inherit model world orientation.
    textcurve=bpy.data.curves.new('ContactLabel','FONT');textcurve.body='%02d  %s'%(index+1,name);textcurve.size=.29
    textobj=bpy.data.objects.new('ContactLabel',textcurve);scene.collection.objects.link(textobj)
    textobj.rotation_euler=camera.rotation_euler;textobj.location=camera.location+camera.rotation_euler.to_quaternion()@Vector((-3.9,-3.27,-12))
    textcurve.materials.append(h.material('ContactInk','18394c',0,.7))
    path=SRC/'renders'/(name+'.png');scene.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)
    img=bpy.data.images.load(str(path));pixels=np.array(img.pixels[:],dtype=np.float32).reshape(320,384,4)[::-1]
    # Render-loaded image values are display encoded; composite onto pale blue.
    rgb=pixels[:,:,:3]*pixels[:,:,3:4]+np.array([.91,.95,.98])*(1-pixels[:,:,3:4])
    thumbs.append(np.clip(rgb*255,0,255).astype(np.uint8));bpy.data.images.remove(img)
sheet=np.concatenate([np.concatenate(thumbs[row*6:(row+1)*6],axis=1) for row in range(3)],axis=0)
h.png(SRC/'contact-sheet.png',sheet)
print('AURORA_KIT_COMPLETE',len(reports),'assets',sum(x['triangles'] for x in reports),'triangles',flush=True)
