"""Second-pass cloud-world kit. Blender -b -P tools/build_cloud_refined.py.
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
OUT=ROOT/'assets/models/cloud_refined';OUT.mkdir(parents=True,exist_ok=True)
SRC=ROOT/'art/source/cloud_refined';SRC.mkdir(parents=True,exist_ok=True)
TEX=ROOT/'assets/textures/cloud_refined';TEX.mkdir(parents=True,exist_ok=True)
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
 # Bake static contact shading into vertex colours. This is independent of
 # lights at runtime and therefore also survives the mobile shadow-free tier.
 color=obj.data.color_attributes.new(name='AmbientOcclusion',type='FLOAT_COLOR',domain='CORNER')
 obj.data.color_attributes.active_color=color
 if not name.startswith('cloud_'):
  scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=16
  scene.render.bake.target='VERTEX_COLORS'
  bpy.ops.object.bake(type='AO')
  for loop in color.data:
   shade=.74+.26*max(0,min(1,loop.color[0]))**.65
   loop.color=(shade,shade,shade,1)
 else:
  for loop in color.data:loop.color=(1,1,1,1)
 # Runtime shader/material assigned centrally, avoids embedding the same atlas in every GLB.
 white=h.material('SharedAtlasRuntime','ffffff')
 obj.data.materials.clear();obj.data.materials.append(white)
 bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',use_selection=False,export_yup=True,export_vertex_color='ACTIVE')
 obj.data.calc_loop_triangles()
 coords=[(v.co.x,v.co.z,-v.co.y) for v in obj.data.vertices]
 reports.append(dict(id=name,triangles=len(obj.data.loop_triangles),surfaces=1,bytes=(OUT/(name+'.glb')).stat().st_size,vertex_ao=True,bounds_min=[min(c[i] for c in coords) for i in range(3)],bounds_max=[max(c[i] for c in coords) for i in range(3)]))
 h.reset()

from cloud_refine_nature import build_nature, build_cypress
from cloud_refine_architecture import build_architecture
build_nature(h,M,export)
build_cypress(h,M,export)

# Stone cantilever: anchored at the bridge edge, supports planters over the void.
profile=[(0,.15),(2.6,.15),(2.6,-.18),(1.9,-.32),(.35,-1.1),(0,-1.1)]
verts=[(x,y,z) for z in [-.62,.62] for x,y in profile]
n=len(profile);faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
h.mesh('CarvedCorbel',verts,faces,M[0],smooth=False)
h.box('CorbelCornice',(1.3,.21,0),(2.68,.16,1.38),M[1],.035)
h.box('GoldSupportEdge',(1.3,.31,0),(2.68,.035,1.40),M[3],.008)
export('flower_bracket')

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
build_architecture(h,M,export)

# Airship, one static mesh animated as a whole.
h.ellipsoid('Envelope',(0,0,0),(24,8,8),M[13],32,16)
for x in [-7,0,7]:h.ring('EnvelopeBand',(x,0,0),3.85,.1,M[3],'x',32)
h.box('Gondola',(0,-4.5,0),(7,1.7,3),M[2],.35)
for x in [-2.5,0,2.5]:h.box('Window',(x,-4.3,-1.53),(1.2,.65,.07),M[12],.1)
h.box('TailHorizontal',(10,0,0),(5,.2,8),M[2],.07)
h.box('TailVertical',(10,1.5,0),(5,4,.2),M[2],.07)
export('airship')
(SRC/'manifest.json').write_text(json.dumps({'source':'Original procedural Blender geometry and atlas, no third-party assets','axes':'Godot +Y up, -Z forward','runtime_material':'Shared kit-albedo.png / kit-orm.png applied by CloudScenery', 'revision':2,'assets':reports},indent=2))
print('CLOUD_REFINED_ASSETS',json.dumps(reports))
