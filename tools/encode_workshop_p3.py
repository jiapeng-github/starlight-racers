"""Encode actual Godot capture frames; Blender is only the video encoder here."""
from pathlib import Path
import bpy, sys
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/(sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else 'docs/previews/garage-v2/p3')
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene;s.sequence_editor_create()
frames=sorted((OUT/'frames').glob('*.png'))
assert len(frames)==48
strip=s.sequence_editor.strips.new_image('Godot realtime capture',str(frames[0]),channel=1,frame_start=1)
for file in frames[1:]:strip.elements.append(file.name)
strip.frame_final_duration=len(frames)
s.render.resolution_x=960;s.render.resolution_y=720;s.render.resolution_percentage=100
s.frame_start=1;s.frame_end=48;s.render.fps=12
s.view_settings.view_transform='Standard';s.view_settings.look='None';s.view_settings.exposure=0;s.view_settings.gamma=1
s.render.image_settings.file_format='FFMPEG';s.render.ffmpeg.format='MPEG4';s.render.ffmpeg.codec='H264';s.render.ffmpeg.constant_rate_factor='HIGH'
s.render.filepath=str(OUT/'godot-turntable.mp4')
bpy.ops.render.render(animation=True)
print('P3_VIDEO_COMPLETE')
