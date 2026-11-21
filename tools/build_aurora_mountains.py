"""Original, editable multi-summit mountain kit for Aurora Snowland.

Run Blender -b -P tools/build_aurora_mountains.py. Three watertight terrain
meshes share one UV atlas and one opaque material, with no collision shapes.
Textures and forms are authored here, not generated photographs or billboards.
"""
from pathlib import Path
import math, sys, json
import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import build_art_v04 as h

OUT = ROOT / 'assets/models/aurora_refined'
SRC = ROOT / 'art/source/aurora_refined'
for folder in (OUT, SRC, OUT/'textures', SRC/'renders'):
    folder.mkdir(parents=True, exist_ok=True)
bpy.context.preferences.filepaths.save_version = 0

# x/z, height, footprint x/z, ridge angle. Individual ridges meet in a
# continuous foothill mass instead of separate cones intersecting each other.
SPECS = [
    {'id':'mountain_massif_0', 'name':'Crown Ridge', 'width':246, 'depth':196,
     'height':136, 'seed':2,
     'peaks':[(-22,-8,115,78,71,.2), (44,17,83,72,61,1.1),
              (-70,22,62,54,49,-.2), (1,49,66,64,46,2.2),
              (18,-49,57,59,45,.6)]},
    {'id':'mountain_massif_1', 'name':'Sleeping Glacier', 'width':260, 'depth':180,
     'height':111, 'seed':5,
     'peaks':[(-52,-9,84,69,63,.9), (13,12,92,65,59,-.3),
              (71,-10,63,58,61,1.7), (-10,-39,62,67,48,1.5),
              (-85,21,48,47,43,.1)]},
    {'id':'mountain_massif_2', 'name':'Twin Lantern Peaks', 'width':226, 'depth':218,
     'height':126, 'seed':9,
     'peaks':[(-39,17,103,66,74,.1), (32,-19,107,70,69,-.9),
              (38,49,62,61,54,1.3), (-35,-49,70,60,56,.3),
              (71,9,41,44,57,2.1)]},
]

def smoothstep(a, b, x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)

def noise(x,z):
    """Deterministic broad sculpting noise, independent of Blender render RNG."""
    ix=np.floor(x);iz=np.floor(z);fx=x-ix;fz=z-iz
    fx=fx*fx*(3-2*fx);fz=fz*fz*(3-2*fz)
    def value(a,b):
        q=np.sin(a*127.1+b*311.7)*43758.5453
        return (q-np.floor(q))*2-1
    return ((value(ix,iz)*(1-fx)+value(ix+1,iz)*fx)*(1-fz)
            +(value(ix,iz+1)*(1-fx)+value(ix+1,iz+1)*fx)*fz)

def raw_height(x, z, spec, detail=True):
    phase=spec['seed']
    # Large-scale flow bends spurs. Fine scales remain broad enough to survive
    # phone mipmapping and never become photorealistic erosion noise.
    wx=x+3.0*np.sin(z*.055+phase)+1.3*np.sin(z*.113+x*.027)
    wz=z+3.3*np.sin(x*.049-phase)+1.1*np.cos(x*.10-z*.02)
    hills=[]
    for i,(px,pz,high,sx,sz,angle) in enumerate(spec['peaks']):
        dx=wx-px;dz=wz-pz
        u=(dx*math.cos(angle)-dz*math.sin(angle))/sx
        v=(dx*math.sin(angle)+dz*math.cos(angle))/sz
        r=np.sqrt(u*u+v*v+.0025)-.05
        theta=np.arctan2(v,u)
        # Five broad buttresses split into secondary rock folds below the tip.
        folds=(.26*np.cos(theta*5+phase+i*.9+r*1.5)
               +.095*np.cos(theta*9-i+r*3.8)
               +.023*np.cos(theta*17+r*8+i))
        r=r*(1+folds*smoothstep(.025,.3,r))
        shape=np.clip(1-r,0,1)**(1.10+.30*np.cos(theta+phase+i)+.09*np.sin(theta*3+i))
        hills.append(high*shape)
    # A rounded union retains valleys while avoiding hard max() seams.
    summit=np.power(sum(q**7 for q in hills),1/7)
    foot=np.exp(-((x/(spec['width']*.37))**4+(z/(spec['depth']*.37))**4))*18
    relief=(noise(wx*.07+phase,wz*.07)*5.1
            +noise(wx*.16,wz*.16+phase)*2.3
            +noise(wx*.31+8,wz*.31)*.85)
    relief+=.45*np.sin(summit*.43+wx*.17+wz*.19)*np.sin(wx*.09-wz*.14)
    relief*=smoothstep(12,42,summit)*(1-smoothstep(95,125,summit))
    if not detail:relief=0
    footprint=np.sqrt((x/(spec['width']*.50))**2+(z/(spec['depth']*.50))**2)
    apron=1-smoothstep(.74,1.0,footprint)
    return np.maximum(0,(summit+foot+relief)*apron)

def height(x,z,spec):
    return raw_height(x,z,spec)*spec['height_scale']

def snow_coverage(x,z,spec):
    y=height(x,z,spec)
    epsilon=.9
    dx=(raw_height(x+epsilon,z,spec,False)-raw_height(x-epsilon,z,spec,False))*spec['height_scale']/(epsilon*2)
    dz=(raw_height(x,z+epsilon,spec,False)-raw_height(x,z-epsilon,spec,False))*spec['height_scale']/(epsilon*2)
    slope=np.sqrt(dx*dx+dz*dz)
    phase=spec['seed']
    # Leeward snow ribbons follow each summit's valleys, with snow on shoulders
    # and persistent dark cliffs; no horizontal altitude colour bands.
    bend=.5*np.sin(x*.075+z*.037+phase)+.24*np.sin(z*.14-x*.05)
    frost=.12*noise(x*.16+phase,z*.16)+.07*np.sin(z*.22-x*.12)
    # Broad cold rock and fresh snow stay legible at 300–800 metre distances.
    threshold=2.12+.36*bend+.17*dx+.18*smoothstep(80,125,y)
    # A rolling snow edge is wide enough to be sampled by the actual mesh.
    # It stays narrower in the albedo than in the physical deposition field.
    snow=1-smoothstep(threshold-.24,threshold+.24,slope+frost)
    apron_drift=5.5*np.sin(x*.039+z*.027+phase)+3.5*noise(x*.055,z*.055)
    snow=np.maximum(snow,1-smoothstep(8+apron_drift,21+apron_drift,y))
    return snow,slope,y

def sculpted_height(x,z,spec):
    """Continuous rock spine under a real wind-packed snow blanket.

    Deposition changes geometry, not only colour: lee pockets carry thicker
    snow, and the transition to exposed rock rolls through a rounded lip.
    Keep all of this in one sealed surface rather than overlapping shells.
    """
    base=height(x,z,spec)
    broad=raw_height(x,z,spec,False)*spec['height_scale']
    snow,slope,_=snow_coverage(x,z,spec)
    phase=spec['seed']
    curvature=(height(x+3,z,spec)+height(x-3,z,spec)
               +height(x,z+3,spec)+height(x,z-3,spec)-4*base)/9
    lee=.5+.5*np.sin(x*.041+z*.055+phase)
    pockets=np.clip(curvature*.48+.35,0,1)
    thickness=(1.1+1.35*lee+1.6*pockets)*smoothstep(.02,.92,snow)
    # Small relief is buried under deep snow, not mirrored as angular bumps.
    # Snow lips stand proud of the cliff then blend into rounded drifts.
    roll=np.sin(np.clip(snow,0,1)*math.pi)*.72
    filled=base+(broad-base)*snow*.68+thickness+roll
    footprint=np.sqrt((x/(spec['width']*.50))**2+(z/(spec['depth']*.50))**2)
    filled*=1-smoothstep(.94,1.0,footprint)
    return filled*spec.get('snow_height_scale',1.0)

def colour(x,z,spec):
    snow,slope,y=snow_coverage(x,z,spec)
    crevice=noise(x*.10+spec['seed'],z*.10)
    strata=noise(x*.27+y*.045,z*.23-y*.055)
    rock=np.zeros((*y.shape,3))+np.array([89,105,137])
    rock+=crevice[...,None]*np.array([16,18,22])
    rock+=strata[...,None]*np.array([8,9,11])
    rock+=smoothstep(15,110,y)[...,None]*np.array([5,4,3])
    snowcol=np.zeros_like(rock)+np.array([226,235,248])
    snowcol+=(.5+.5*np.sin(x*.04-z*.05))[...,None]*np.array([11,10,5])
    # Tiny blue glacial depressions are paint, not baked sun direction.
    snowcol-=smoothstep(.7,1.8,slope)[...,None]*np.array([10,8,3])
    # A pale blue edge separates rolled snow from the dark exposed cliff.
    # Neither atlas nor geometry includes a baked light direction.
    edge=np.sin(np.clip(snow,0,1)*math.pi)
    snowcol-=edge[...,None]*np.array([9,6,1])
    painted=smoothstep(.28,.72,snow)
    col=np.clip(rock*(1-painted[...,None])+snowcol*painted[...,None],0,255)
    # Two-code-value quantisation is below a visible material step here and
    # keeps the shared embedded atlas inside the existing 2 MiB GLB budget.
    return np.clip(np.round(col/2)*2,0,255).astype(np.uint8)

TILE=1024;ATLAS=2048
pixels=np.zeros((ATLAS,ATLAS,3),dtype=np.uint8);pixels[:]=[222,236,249]
for index,spec in enumerate(SPECS):
    xs=np.linspace(-spec['width']/2,spec['width']/2,400)
    zs=np.linspace(-spec['depth']/2,spec['depth']/2,360)
    xx,zz=np.meshgrid(xs,zs)
    spec['height_scale']=spec['height']/float(raw_height(xx,zz,spec).max())
    spec['snow_height_scale']=spec['height']/float(sculpted_height(xx,zz,spec).max())
    xs=np.linspace(-spec['width']/2,spec['width']/2,TILE)
    zs=np.linspace(-spec['depth']/2,spec['depth']/2,TILE)
    xx,zz=np.meshgrid(xs,zs)
    tile=colour(xx,zz,spec)
    x=index%2*TILE;y=index//2*TILE
    pixels[y:y+TILE,x:x+TILE]=tile
h.png(OUT/'textures/mountain-albedo.png',pixels)

mat=bpy.data.materials.new('AuroraMountainAtlas');mat.use_nodes=True
mat.node_tree.nodes.clear()
bs=mat.node_tree.nodes.new('ShaderNodeBsdfPrincipled');bs.name='Principled BSDF'
out=mat.node_tree.nodes.new('ShaderNodeOutputMaterial')
mat.node_tree.links.new(bs.outputs['BSDF'],out.inputs['Surface'])
bs.inputs['Roughness'].default_value=.9
bs.inputs['Specular IOR Level'].default_value=.22
tex=mat.node_tree.nodes.new('ShaderNodeTexImage')
tex.image=bpy.data.images.load(str(OUT/'textures/mountain-albedo.png'));tex.image.pack()
mat.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])

reports=[];meshes=[]
for index,spec in enumerate(SPECS):
    h.reset()
    NX=137;NZ=113
    xs=np.linspace(-spec['width']/2,spec['width']/2,NX)
    zs=np.linspace(-spec['depth']/2,spec['depth']/2,NZ)
    xx,zz=np.meshgrid(xs,zs);yy=sculpted_height(xx,zz,spec)
    snow,_,_=snow_coverage(xx,zz,spec)
    verts=[(float(xx[j,i]),float(yy[j,i]),float(zz[j,i])) for j in range(NZ) for i in range(NX)]
    faces=[]
    for j in range(NZ-1):
        for i in range(NX-1):
            a=j*NX+i
            # Alternate diagonals prevent the low-poly grid having one direction.
            if (i+j)%2:faces.extend([(a,a+1,a+NX),(a+1,a+NX+1,a+NX)])
            else:faces.extend([(a,a+1,a+NX+1),(a,a+NX+1,a+NX)])
    # Base is completely sealed. It sits 10m below the snow apron so terrain
    # can hide the flat export boundary without the mesh intersecting the road.
    rim=list(range(NX))+[j*NX+NX-1 for j in range(1,NZ)]
    rim += [((NZ-1)*NX+i) for i in range(NX-2,-1,-1)]
    rim += [j*NX for j in range(NZ-2,0,-1)]
    lower=[]
    for vi in rim:
        v=verts[vi];lower.append(len(verts));verts.append((v[0],-10.,v[2]))
    for k in range(len(rim)):
        q=(k+1)%len(rim);faces.append((rim[k],rim[q],lower[q],lower[k]))
    faces.append(tuple(reversed(lower)))
    uv=[]
    for vx,vy,vz in verts:
        u=(vx/spec['width']+.5)
        v=(vz/spec['depth']+.5)
        # PNG row zero is the top; glTF V=0 is the bottom of the image.
        u=(index%2+(u*(TILE-2)+1)/TILE)/2
        v=1-(index//2+(v*(TILE-2)+1)/TILE)/2
        uv.append((u,v))
    obj=h.mesh(spec['id'],verts,faces,mat,uvs=uv,smooth=True)
    obj['design']=spec['name']+' / continuous rock spine and sculpted rolled snow blanket'
    obj['revision']=2
    obj['snow_deposition']='1.1–4.05 m lee-pocket thickness with rolled cliff edges; peak height normalized'
    obj['collision']='none; scenery only'
    bpy.context.scene['asset_id']=spec['id']
    bpy.context.scene['authoring']='Original continuous rock heightfield + geometric snow deposition + original snow/rock atlas'
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(spec['id']+'.blend')))
    bpy.ops.export_scene.gltf(filepath=str(OUT/(spec['id']+'.glb')),export_format='GLB',export_yup=True)
    obj.data.calc_loop_triangles()
    report={'id':spec['id'],'display_name':spec['name'],
            'triangles':len(obj.data.loop_triangles),'surfaces':1,
            'material':'AuroraMountainAtlas','size':[spec['width'],round(float(yy.max())+10,2),spec['depth']],
            'bounds_min':[-spec['width']/2,-10,-spec['depth']/2],
            'bounds_max':[spec['width']/2,round(float(yy.max()),2),spec['depth']/2],
            'bytes':(OUT/(spec['id']+'.glb')).stat().st_size,
            'collision':'none','smooth_normals':True,'snow_geometry':'continuous rolled lip and variable lee-pocket thickness',
            'placement':'Put root 8–22m below local terrain; yaw freely; use 0.75–1.6 scale for layered vistas.'}
    reports.append(report)
    mesh=obj.data.copy();mesh.use_fake_user=True;meshes.append(mesh)
    print('MOUNTAIN_ASSET',json.dumps(report),flush=True)

manifest={'revision':2,'original':True,'axes':'GLB Y up / Blender Z up','material':'AuroraMountainAtlas',
          'revision_notes':'Continuous smoothly shaded rock ridges replace 8–10 m planar faults; physically displaced wind-packed snow blankets and rolled edges replace texture-only snow.',
          'budgets':{'triangles_per_asset':32000,'bytes_per_asset':2097152,'surfaces_per_asset':1,'textures':1},
          'texture':'textures/mountain-albedo.png','atlas_size':[2048,2048],
          'opaque':True,'collision':'none','assets':reports}
(OUT/'mountain-manifest.json').write_text(json.dumps(manifest,indent=2))
(SRC/'mountain-manifest.json').write_text(json.dumps(manifest,indent=2))

# Native physical render of shipped geometry/material, from a driver's horizon
# rather than a top-down model sheet. No AI compositing or relighting of captures.
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=32
scene.render.resolution_x=1100;scene.render.resolution_y=660
scene.render.resolution_percentage=100
scene.render.film_transparent=False
scene.world.use_nodes=True
scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.26,.37,.55,1)
scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.65
scene.view_settings.view_transform='AgX'
for index,mesh in enumerate(meshes):
    h.reset()
    obj=bpy.data.objects.new(SPECS[index]['id'],mesh);scene.collection.objects.link(obj)
    target=Vector((0,0,48))
    bpy.ops.object.camera_add(location=(225,345,145))
    cam=bpy.context.object;cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.type='ORTHO';cam.data.ortho_scale=310;scene.camera=cam
    bpy.ops.object.light_add(type='SUN',location=(-90,10,190))
    sun=bpy.context.object;sun.data.energy=2.2;sun.data.color=(.85,.91,1)
    sun.data.angle=.14;sun.rotation_euler=(Vector((0,0,40))-sun.location).to_track_quat('-Z','Y').to_euler()
    # The background contains no photograph: plain blue preview plus a plane.
    ground=h.box('PreviewGround',(0,-11,0),(2000,1,2000),None)
    groundmat=bpy.data.materials.new('PreviewSnow');groundmat.diffuse_color=(.47,.60,.75,1)
    ground.data.materials.append(groundmat)
    scene.render.filepath=str(SRC/'renders'/(SPECS[index]['id']+'.png'))
    bpy.ops.render.render(write_still=True)
    cam.location=(-270,-310,128)
    cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(SRC/'renders'/(SPECS[index]['id']+'-reverse.png'))
    bpy.ops.render.render(write_still=True)
print('AURORA_MOUNTAINS_COMPLETE',len(reports),sum(x['triangles'] for x in reports),flush=True)
