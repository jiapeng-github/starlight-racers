"""Pack runtime materials without changing geometry or the editable authoring master.
Blender -b --python tools/optimize_rover_a.py
"""
from pathlib import Path
import json
import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'art/source/garage_v2/rover_a'
OUT = ROOT / 'assets/garage_v2'
TEX = OUT / 'textures/rover-a-atlas'


def image_file(name, pixels, data=False):
    h, w, _ = pixels.shape
    image = bpy.data.images.new(name, w, h, alpha=True)
    image.colorspace_settings.name = 'Non-Color' if data else 'sRGB'
    image.pixels.foreach_set(pixels.astype(np.float32).ravel())
    image.filepath_raw = str(TEX / (name + '.png'))
    image.file_format = 'PNG'
    image.save()
    return image


def srgb(linear):
    linear = np.asarray(linear)
    return np.where(linear <= .0031308, linear * 12.92, 1.055 * linear ** (1 / 2.4) - .055)


def material(name, albedo, orm=None, emission=None, coat=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    nodes.clear()
    bs = nodes.new('ShaderNodeBsdfPrincipled')
    output = nodes.new('ShaderNodeOutputMaterial')
    links = m.node_tree.links
    links.new(bs.outputs['BSDF'], output.inputs['Surface'])
    def tex(image):
        n = nodes.new('ShaderNodeTexImage')
        n.image = image
        n.extension = 'EXTEND'
        return n
    links.new(tex(albedo).outputs['Color'], bs.inputs['Base Color'])
    bs.inputs['Metallic'].default_value = .25
    bs.inputs['Roughness'].default_value = .28
    bs.inputs['Coat Weight'].default_value = .35
    if orm:
        separate = nodes.new('ShaderNodeSeparateColor')
        links.new(tex(orm).outputs['Color'], separate.inputs['Color'])
        links.new(separate.outputs['Green'], bs.inputs['Roughness'])
        links.new(separate.outputs['Blue'], bs.inputs['Metallic'])
    if emission:
        links.new(tex(emission).outputs['Color'], bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value = 1
    if coat:
        links.new(tex(coat).outputs['Color'], bs.inputs['Coat Weight'])
    return m


def optimize():
    TEX.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=str(SRC / 'rover-a-runtime.blend'))
    original = list(bpy.data.materials)
    paint_names = ['Rover A body paint UV', 'Rover A roof paint UV',
                   'Rover A orange enamel', 'Rover A deep teal enamel']
    paint_pixels = np.ones((1024, 1024, 4), dtype=np.float32)
    mapping = {}
    for i, name in enumerate(paint_names):
        m = bpy.data.materials[name]
        image_nodes = [n for n in m.node_tree.nodes if n.type == 'TEX_IMAGE']
        if image_nodes:
            # 8 px gutters; preserve the original 4:1 image ratio.
            im = image_nodes[0].image.copy()
            im.scale(1008, 252)
            pixels = np.array(im.pixels[:]).reshape(252, 1008, 4)
            y = i * 272
            paint_pixels[y:y+268, :, :] = np.pad(pixels, ((8,8),(8,8),(0,0)), mode='edge')
            mapping[name] = (8, y+8, 1008, 252, 1024, False)
        else:
            x = (i-2)*128
            rgb = srgb(m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value[:3])
            paint_pixels[560:688, x:x+128, :3] = rgb
            mapping[name] = (x+64, 624, 0, 0, 1024, True)
    paint_mat = material('Rover A atlas paint UV', image_file('paint', paint_pixels))
    details = [m for m in original if m.name not in paint_names and not m.name.startswith('Tinted glazing')]
    assert len(details) <= 16
    albedo = np.ones((128,128,4), dtype=np.float32)
    orm = np.ones_like(albedo)
    emission = np.zeros_like(albedo); emission[:,:,3] = 1
    coat = np.ones_like(albedo)
    for i,m in enumerate(details):
        x,y = i%4*32,i//4*32
        bs = m.node_tree.nodes['Principled BSDF']
        area = np.s_[y:y+32,x:x+32,:3]
        albedo[area] = srgb(bs.inputs['Base Color'].default_value[:3])
        orm[area] = [1,bs.inputs['Roughness'].default_value,bs.inputs['Metallic'].default_value]
        emission[area] = srgb(np.array(bs.inputs['Emission Color'].default_value[:3])*bs.inputs['Emission Strength'].default_value)
        coat[area] = bs.inputs['Coat Weight'].default_value
        mapping[m.name] = (x+16,y+16,0,0,128,True)
    detail_mat = material('Rover A detail atlas', image_file('details',albedo),
                          image_file('orm',orm,True),image_file('emission',emission),image_file('coat',coat,True))
    before, after = [], []
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH': continue
        mesh = obj.data
        mesh.calc_loop_triangles()
        before.append({'name':obj.name,'triangles':len(mesh.loop_triangles),
                       'surfaces':len({p.material_index for p in mesh.polygons})})
        # Glazing stays separate; the solid projector layer retains its glass material too.
        old_materials = list(mesh.materials)
        old_uv = [tuple(v.uv) for v in mesh.uv_layers.active.data]
        new_slots, slot_indices = [], []
        atlas_uv = []
        for polygon in mesh.polygons:
            source = old_materials[polygon.material_index]
            target = paint_mat if source.name in paint_names else source if source.name.startswith('Tinted glazing') else detail_mat
            if target not in new_slots: new_slots.append(target)
            slot_indices.append(new_slots.index(target))
            for loop in polygon.loop_indices:
                u,v = old_uv[loop]
                if source.name in mapping:
                    x,y,w,h,size,solid = mapping[source.name]
                    if not solid:
                        assert -.001 <= u <= 1.001 and -.001 <= v <= 1.001, (source.name,u,v)
                    u,v = ((x+(0 if solid else min(1,max(0,u))*w))/size,
                           (y+(0 if solid else min(1,max(0,v))*h))/size)
                atlas_uv.append((loop,(u,v)))
        while mesh.uv_layers: mesh.uv_layers.remove(mesh.uv_layers[0])
        uv = mesh.uv_layers.new(name='UVMap')
        for loop, value in atlas_uv: uv.data[loop].uv = value
        mesh.materials.clear()
        for m in new_slots: mesh.materials.append(m)
        for p,index in zip(mesh.polygons,slot_indices): p.material_index = index
        after.append({'name':obj.name,'triangles':len(mesh.loop_triangles),'surfaces':len(new_slots)})
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'rover-a-optimized.blend'))
    path = OUT/'rover-a.glb'
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_apply=True,export_yup=True)
    report = {'scope':'Material/UV packing only; no geometry decimation', 'before':before,'after':after,
              'glb_bytes':path.stat().st_size,'textures':[{'name':p.name,'bytes':p.stat().st_size} for p in sorted(TEX.glob('*.png'))],
              'texture_rgba8_mip_estimate_bytes':int((1024*1024+4*128*128)*4*4/3)}
    (SRC/'optimization.json').write_text(json.dumps(report,indent=2))
    print('ROVER_A_OPTIMIZED',json.dumps(report))


if __name__ == '__main__': optimize()
