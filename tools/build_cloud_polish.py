"""Original C1-C3 cloud-world kit. Blender -b -P tools/build_cloud_polish.py.
Game coordinates: +Y up, -Z forward. Editable sources plus atlas-UV GLBs.
No external model or texture inputs. The runtime shares one atlas material.
"""
from pathlib import Path
import sys, math, random, json
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).parent))
import build_art_v04 as h
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/models/cloud_polish';OUT.mkdir(parents=True,exist_ok=True)
SRC=ROOT/'art/source/cloud_polish';SRC.mkdir(parents=True,exist_ok=True)
TEX=ROOT/'assets/textures/cloud_polish';TEX.mkdir(parents=True,exist_ok=True)
def material(name,hex_color,metal=0,rough=.5):
 mat=bpy.data.materials.new(name);mat.use_nodes=True
 nodes=mat.node_tree.nodes;nodes.clear()
 shader=nodes.new('ShaderNodeBsdfPrincipled');shader.name='Principled BSDF'
 output=nodes.new('ShaderNodeOutputMaterial');mat.node_tree.links.new(shader.outputs['BSDF'],output.inputs['Surface'])
 shader.inputs['Base Color'].default_value=h.color(hex_color)
 shader.inputs['Metallic'].default_value=metal;shader.inputs['Roughness'].default_value=rough
 mat.diffuse_color=h.color(hex_color)
 return mat
h.material=material
COLORS=['f4e5ca' ,'e3c69c','248c9d','d9b365','698f75','90b28b','e8a0ad','f7ced1','476c61','8b7662','95a6b0','c2c7bd','72949f','faf1dc','e5eff8','fffaf0']
M=[h.material('kit_%02d'%i,c,.35 if i in [2,3] else 0,.34 if i in [2,3] else .8) for i,c in enumerate(COLORS)]
rng=random.Random(141026)
# Shared color/roughness atlas, four by four 256px tiles with generous UV insets.
atlas=np.zeros((1024,1024,3),dtype=np.uint8);orm=np.zeros_like(atlas)
for i,c in enumerate(COLORS):
 x,y=i%4*256,i//4*256
 base=np.array([int(c[j:j+2],16) for j in [0,2,4]])
 grad=np.linspace(1.03,.91,256)[:,None,None]
 noise=np.random.default_rng(i).normal(0,.3,(256,256,1))
 atlas[y:y+256,x:x+256]=np.clip(base*grad+noise,0,255)
 orm[y:y+256,x:x+256]=[255,90 if i in [2,3] else 215,85 if i in [2,3] else 0]
h.png(TEX/'kit-albedo.png',atlas);h.png(TEX/'kit-orm.png',orm)
atlas_mat=h.material('CloudKitAtlas','ffffff')
bs=atlas_mat.node_tree.nodes.get('Principled BSDF')
im=atlas_mat.node_tree.nodes.new('ShaderNodeTexImage');im.image=bpy.data.images.load(str(TEX/'kit-albedo.png'));im.image.pack();atlas_mat.node_tree.links.new(im.outputs['Color'],bs.inputs['Base Color'])
reports=[]

def export(name):
 objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
 for o in objects:
  for layer in list(o.data.uv_layers):o.data.uv_layers.remove(layer)
  o.data.uv_layers.new(name='UVMap')
  # Material palette → atlas island; art source remains separate editable objects.
  coords=[v.co.z for v in o.data.vertices];lo=min(coords);hi=max(coords)
  for p in o.data.polygons:
   mat=o.data.materials[p.material_index];idx=int(mat.name.split('_')[1].split('.')[0]) if mat.name.startswith('kit_') else 0
   for li in p.loop_indices:
    v=o.data.vertices[o.data.loops[li].vertex_index].co
    u=.25+.5*(.5+.5*math.sin(v.x*.19+v.y*.17));t=(v.z-lo)/max(.01,hi-lo)
    o.data.uv_layers.active.data[li].uv=((idx%4+u)/4,(3-idx//4+.2+.6*t)/4)
  o.data.materials.clear();o.data.materials.append(atlas_mat)
  for p in o.data.polygons:p.material_index=0
 bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(name+'.blend')))
 obj=h.join(objects,name)
 # Runtime shader/material assigned centrally, avoids embedding the same atlas in every GLB.
 white=h.material('SharedAtlasRuntime','ffffff')
 obj.data.materials.clear();obj.data.materials.append(white)
 bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',use_selection=False,export_yup=True)
 obj.data.calc_loop_triangles()
 reports.append(dict(id=name,triangles=len(obj.data.loop_triangles),surfaces=1,bytes=(OUT/(name+'.glb')).stat().st_size))
 h.reset()

# Soft cloud variants. Union smooth lobes, retain smooth normals after decimation.
for variant in range(3):
 h.reset()
 for j in range(7+variant):
  a=j*2.4
  h.ellipsoid('CloudLobe',(math.sin(a)*(8+j*.6),1.5+math.sin(j*1.7)*3,math.cos(a)*(5+j*.65)),(14+j%3*3,12+j%4*2,13+j%2*4),M[14],20,12)
 o=h.join(list(bpy.context.scene.objects),'SoftCloud')
 mod=o.modifiers.new('Soft union','REMESH');mod.mode='VOXEL';mod.voxel_size=.9;mod.use_smooth_shade=True;h.apply(o)
 mod=o.modifiers.new('Smooth lobes','SMOOTH');mod.factor=1;mod.iterations=4;h.apply(o)
 mod=o.modifiers.new('Cloud budget','DECIMATE');mod.ratio=.20;h.apply(o)
 for p in o.data.polygons:p.use_smooth=True
 export('cloud_%d'%variant)

# Stratified island, faceting constrained to broad natural slabs; tufted rim and trailing ivy.
levels=[(0,18),(-1.6,18.5),(-5,17),(-8,14.7),(-10,15.2),(-14,12),(-18,8),(-23,3.2),(-25,.3)]
verts=[];faces=[];n=40
for k,(y,r) in enumerate(levels):
 for j in range(n):
  a=math.tau*j/n;rr=r*(1+.045*math.sin(a*7+.3*k))
  verts.append((math.cos(a)*rr,y+.35*math.sin(a*5),math.sin(a)*rr*.85))
for k in range(len(levels)-1):
 for j in range(n):faces.append((k*n+j,k*n+(j+1)%n,(k+1)*n+(j+1)%n,(k+1)*n+j))
o=h.mesh('LayeredRock',verts,faces,M[10],smooth=False)
for m in [M[11],M[12]]:o.data.materials.append(m)
for p in o.data.polygons:p.material_index=(p.index//n)%3
h.cylinder('GardenLawn',(0,.15,0),17.8,.7,M[5],vertices=64)
for i in range(18):
 a=i*math.tau/18
 h.ellipsoid('TurfEdge',(math.cos(a)*17,-.1,math.sin(a)*14.5),(4.5,1,3.5),M[4],12,8)
 if i%2==0:
  for j in range(5):
   h.ellipsoid('TrailingIvy',(math.cos(a)*(17-j*.18),-1-j*1.1,math.sin(a)*(14.8-j*.18)),(1.1-j*.12,1.9,1.1-j*.12),M[8 if j%2 else 4],10,6)
export('garden_island')

# Tree canopy: branching, tapered trunk, overlapping asymmetrical clusters.
for variant in range(2):
 h.cylinder('Trunk',(0,2,0),.38,4,M[9],top=.17,vertices=10)
 for j in range(5):
  a=j*2.4
  endpoint=(math.cos(a)*1.5,4.0+j*.22,math.sin(a)*1.4)
  h.tube('Branch',[(0,2.5,0),endpoint],.13,M[9],sides=6)
  for k in range(3):
   at=(endpoint[0]+math.sin(k*2+j)*.8,endpoint[1]+k*.55,endpoint[2]+math.cos(k*2+j)*.8)
   h.ellipsoid('CanopyCluster',at,(2.7,2.1,2.4),M[(6+k%2) if variant else (4+k%2)],12,8)
 export('tree_blossom' if variant else 'tree_sage')
for variant in range(2):
 for j in range(5):
  a=j*2.4
  h.ellipsoid('Shrub',(math.sin(a)*.55,.6+(.15*j),math.cos(a)*.55),(1.7,1.2,1.5),M[4+j%2],12,8)
 if variant:
  for j in range(14):
   a=j*2.4;x=math.sin(a)*.9;z=math.cos(a)*.9;y=1.2+.25*math.sin(j)
   for k in range(5):
    b=k*math.tau/5
    h.ellipsoid('Petal',(x+math.sin(b)*.12,y,z+math.cos(b)*.12),(.24,.13,.24),M[6+j%2],8,4)
   h.ellipsoid('FlowerHeart',(x,y+.06,z),(.13,.1,.13),M[3],8,4)
 export('shrub_flower' if variant else 'shrub_green')
# Stone planter and detailed pier cap.
h.cylinder('PlanterFoot',(0,.1,0),.85,.2,M[1],vertices=24)
h.cylinder('Planter',(0,.65,0),1.05,1.1,M[0],top=1.25,vertices=24)
h.cylinder('Lip',(0,1.22,0),1.35,.22,M[1],vertices=24)
h.cylinder('Soil',(0,1.30,0),1.19,.03,M[9],vertices=24)
export('planter')
for name,at,size,mat,bevel in [('Base',(0,.15,0),(1.05,.3,1.05),1,.06),('Shaft',(0,.85,0),(.72,1.1,.72),0,.035),('Cornice',(0,1.44,0),(1.03,.22,1.03),1,.04)]:h.box(name,at,size,M[mat],bevel)
h.ellipsoid('Finial',(0,1.75,0),(.6,.6,.6),M[3],16,8)
export('pier_cap')
# Rounded normalized beam, used by shared MultiMeshes for road rails/caps.
# Bevel only the cross section: longitudinal end bevels stretched into grooves.
outline=[(-.4,-.5),(.4,-.5),(.5,-.4),(.5,.4),(.4,.5),(-.4,.5),(-.5,.4),(-.5,-.4)]
verts=[(x,y,z) for z in [-.5,.5] for x,y in outline]
faces=[tuple(range(7,-1,-1)),tuple(range(8,16))]+[(j,(j+1)%8,(j+1)%8+8,j+8) for j in range(8)]
h.mesh('ContinuousRail',verts,faces,M[2],smooth=False);export('rail_bevel')
# Pavilion also used as small side-wing/entrance towers.
def pavilion(x=0,z=0,scale=1):
 h.cylinder('PavilionBase',(x,.3,z),3.7,.6,M[0],vertices=32)
 for j in range(8):
  a=j*math.tau/8;xx=x+math.sin(a)*3;zz=z+math.cos(a)*3
  h.cylinder('Column',(xx,3,zz),.23,5.6,M[0],vertices=12)
  h.cylinder('Capital',(xx,5.7,zz),.39,.25,M[1],vertices=12)
 h.cylinder('Cornice',(x,6,z),3.65,.55,M[0],vertices=32)
 h.ellipsoid('Dome',(x,6.3,z),(7,4.8,7),M[2],32,16)
 h.cylinder('DomeBand',(x,6.3,z),3.52,.23,M[3],vertices=32)
 h.cylinder('Spire',(x,9.2,z),.24,1.4,M[3],top=0,vertices=12)
pavilion();export('pavilion')
# Observatory: central drum + terraced wings, arched windows, colonnade, dome ribs.
h.cylinder('Terrace',(0,.25,0),18.5,.5,M[0],vertices=64)
h.cylinder('TerraceRim',(0,.65,0),18.7,.3,M[1],vertices=64)
h.cylinder('Drum',(0,7,0),8.5,12.5,M[0],vertices=64)
for y in [1,6.8,12.8,13.4]:h.cylinder('Cornice',(0,y,0),8.8,.35,M[1],vertices=64)
for j in range(16):
 a=math.tau*j/16;nx=math.sin(a);nz=math.cos(a)
 for y in [3.4,9.0]:
  o=h.box('Window',(nx*8.52,y,nz*8.52),(1.4,3.5,.14),M[12],.12);o.rotation_euler.z=-a
  for off in [-.85,.85]:
   h.cylinder('WindowPilaster',(nx*8.63+math.cos(a)*off,y,nz*8.63-math.sin(a)*off),.13,3.7,M[1],vertices=10)
  h.tube('WindowArch',[(nx*8.65+math.cos(a)*math.cos(t*math.pi/16)*.85,y+1.75+math.sin(t*math.pi/16)*.85,nz*8.65-math.sin(a)*math.cos(t*math.pi/16)*.85) for t in range(17)],.11,M[1],sides=6)
 h.cylinder('UpperColumn',(nx*9.15,10,nz*9.15),.27,6.3,M[0],vertices=12)
 h.cylinder('UpperCapital',(nx*9.15,13.1,nz*9.15),.43,.35,M[3],vertices=12)
# Hemispherical dome avoids a lower hemisphere visible through the drum.
verts=[];faces=[]
for k in range(17):
 t=k*math.pi/32
 for j in range(65):
  a=j*math.tau/64;verts.append((math.sin(a)*9*math.cos(t),13.7+8*math.sin(t),math.cos(a)*9*math.cos(t)))
for k in range(16):
 for j in range(64):a=k*65+j;faces.append((a,a+1,a+66,a+65))
h.mesh('BlueDome',verts,faces,M[2])
for j in range(12):
 a=j*math.tau/12
 h.tube('GoldRib',[(math.sin(a)*9.05*math.cos(t*math.pi/48),13.7+8.05*math.sin(t*math.pi/48),math.cos(a)*9.05*math.cos(t*math.pi/48)) for t in range(25)],.10,M[3],sides=6)
h.cylinder('Crown',(0,22,0),.7,1,M[0],vertices=16)
h.cylinder('Spire',(0,23.5,0),.42,2,M[3],vertices=16,top=0)
for x in [-13,13]:
 pavilion(x,0)
 h.box('Wing',(x*.72,3.5,-2),(9,6,5),M[0],.18)
 for z in [-3,1,5]:
  h.cylinder('BalustradePost',(x,1.7,z),.18,1.7,M[0],vertices=10)
for step in range(6):h.box('FrontSteps',(0,.8-step*.13,10+step*.6),(8,.3,1),M[0],.06)
for axis in ['x','y','z']:h.ring('StarOrbit',(0,16,9),3.1,.12,M[3],axis,40)
h.ellipsoid('StarSun',(0,16,9),(1,1,1),M[3],16,8)
export('observatory_palace')
# Airship, one static mesh animated as a whole.
h.ellipsoid('Envelope',(0,0,0),(24,8,8),M[13],32,16)
for x in [-7,0,7]:h.ring('EnvelopeBand',(x,0,0),3.85,.1,M[3],'x',32)
h.box('Gondola',(0,-4.5,0),(7,1.7,3),M[2],.35)
for x in [-2.5,0,2.5]:h.box('Window',(x,-4.3,-1.53),(1.2,.65,.07),M[12],.1)
h.box('TailHorizontal',(10,0,0),(5,.2,8),M[2],.07)
h.box('TailVertical',(10,1.5,0),(5,4,.2),M[2],.07)
export('airship')
# Windmill tower and independently rotating rotor with open-frame sails.
h.cylinder('Tower',(0,5,0),2.4,10,M[0],top=1.5,vertices=32)
for y in [1,7.8,10]:h.cylinder('TowerRim',(0,y,0),2.3-y*.07,.25,M[1],vertices=32)
h.cylinder('Roof',(0,11,0),2.4,2.3,M[2],top=0,vertices=32)
for y in [2.5,6]:h.box('Window',(0,y,-(2.4-y*.09)),(.8,1.3,.1),M[12],.1)
export('windmill_tower')
for j in range(4):
 a=j*math.pi/2
 for x0,y0,w,ht in [(0,3,.18,5.8),(.65,3.6,.12,4.2),(-.65,3.6,.12,4.2)]+[(0,1.8+k*.7,1.45,.10) for k in range(6)]:
  x=x0*math.cos(a)-y0*math.sin(a);y=x0*math.sin(a)+y0*math.cos(a)
  o=h.box('Sail',(x,y,0),(w,ht,.18),M[1 if abs(w)<.2 else 0],.02);o.rotation_euler.y=-a
h.ellipsoid('Hub',(0,0,-.1),(1.2,1.2,.8),M[3],16,8)
export('windmill_rotor')
(SRC/'manifest.json').write_text(json.dumps({'source':'Original procedural Blender geometry and atlas, no third-party assets','axes':'Godot +Y up, -Z forward','runtime_material':'Shared kit-albedo.png / kit-orm.png applied by CloudScenery','assets':reports},indent=2))
print('CLOUD_POLISH_ASSETS',json.dumps(reports))
