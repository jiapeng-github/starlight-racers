"""Render an actual 360-degree offline turntable from the saved P1 geometry."""
import bpy, math
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'art/source/garage_v2/comet/comet-p1-review-studio.blend'))
scene=bpy.context.scene
root=bpy.data.objects.new('Turntable pivot',None);scene.collection.objects.link(root)
for obj in list(scene.objects):
    if obj != root and obj.parent is None and obj.type in {'MESH','EMPTY'} and obj.name != 'Studio floor':obj.parent=root
scene.camera.location=(4,6,2.7)
scene.camera.rotation_euler=(Vector((0,0,.45))-scene.camera.location).to_track_quat('-Z','Y').to_euler()
scene.render.resolution_x=720;scene.render.resolution_y=540
scene.cycles.samples=16
scene.frame_start=1;scene.frame_end=48;scene.render.fps=12
root.rotation_euler.z=0;root.keyframe_insert(data_path='rotation_euler',frame=1)
root.rotation_euler.z=math.tau;root.keyframe_insert(data_path='rotation_euler',frame=49)
for curve in root.animation_data.action.fcurves:
    for key in curve.keyframe_points:key.interpolation='LINEAR'
scene.render.image_settings.file_format='FFMPEG'
scene.render.ffmpeg.format='MPEG4';scene.render.ffmpeg.codec='H264'
scene.render.ffmpeg.constant_rate_factor='HIGH'
scene.render.filepath=str(ROOT/'art/renders/garage_v2/comet/turntable.mp4')
bpy.ops.render.render(animation=True)
print('P1_TURNTABLE_COMPLETE')
