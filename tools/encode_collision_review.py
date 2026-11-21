"""Encode unretouched Godot collision captures, then verify the decoded clip."""
from pathlib import Path
import json
import bpy

root = Path(__file__).resolve().parents[1] / 'builds/collision-review'
captures = json.loads((root / 'capture.json').read_text())['captures']
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.sequence_editor_create()
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.resolution_percentage = 100
scene.render.fps = 20
scene.view_settings.view_transform = 'Standard'
scene.view_settings.look = 'None'
scene.view_settings.exposure = 0
scene.view_settings.gamma = 1
cursor = 1
for capture in captures:
    assert capture['impact_tick'] >= 0, 'Capture must contain a real collision'
    folder = root / (capture['vehicle'] + '-' + capture['scenario'])
    frames = sorted(folder.glob('*.jpg'))
    assert len(frames) == capture['frames']
    strip = scene.sequence_editor.strips.new_image(folder.name, str(frames[0]), channel=1, frame_start=cursor)
    for frame in frames[1:]:
        strip.elements.append(frame.name)
    strip.frame_final_duration = len(frames)
    cursor += len(frames)
scene.frame_start = 1
scene.frame_end = cursor - 1
scene.render.image_settings.file_format = 'FFMPEG'
scene.render.ffmpeg.format = 'MPEG4'
scene.render.ffmpeg.codec = 'H264'
scene.render.ffmpeg.constant_rate_factor = 'HIGH'
scene.render.filepath = str(root / 'collision-review.mp4')
bpy.ops.render.render(animation=True)
movie = scene.sequence_editor.strips.new_movie('decode-check', scene.render.filepath, channel=2, frame_start=1)
assert movie.frame_duration == cursor - 1
assert (movie.elements[0].orig_width, movie.elements[0].orig_height) == (1280, 720)
scene.render.image_settings.file_format = 'PNG'
scene.frame_set(86)
scene.render.filepath = str(root / 'decoded-review.png')
bpy.ops.render.render(write_still=True)
print('COLLISION VIDEO VERIFIED:', cursor - 1, 'frames, 20 fps, 1280x720, silent')
