"""Encode and decode-check unretouched Godot nitro captures with Blender VSE."""
from pathlib import Path
import bpy,json
root=Path(__file__).resolve().parents[1]/'docs/previews/nitro'
reports=json.loads((root/'capture.json').read_text())
audit=[]
def setup():
 bpy.ops.wm.read_factory_settings(use_empty=True)
 s=bpy.context.scene;s.sequence_editor_create()
 s.render.resolution_x=1280;s.render.resolution_y=720;s.render.resolution_percentage=100;s.render.fps=20
 s.view_settings.view_transform='Standard';s.view_settings.look='None';s.view_settings.exposure=0;s.view_settings.gamma=1
 return s
for report in reports:
 assert report['rescues']==0
 frames=report['frames'];name=report['vehicle'];s=setup()
 strip=s.sequence_editor.strips.new_image('Actual Godot driving',frames[0],channel=1,frame_start=1)
 for frame in frames[1:]:strip.elements.append(Path(frame).name)
 strip.frame_final_duration=len(frames);s.frame_start=1;s.frame_end=len(frames)
 s.render.image_settings.file_format='FFMPEG';s.render.ffmpeg.format='MPEG4';s.render.ffmpeg.codec='H264';s.render.ffmpeg.constant_rate_factor='HIGH'
 s.render.filepath=str(root/(name+'.mp4'));bpy.ops.render.render(animation=True)
 s=setup();movie=s.sequence_editor.strips.new_movie(name,str(root/(name+'.mp4')),channel=1,frame_start=1)
 assert movie.frame_duration==len(frames)
 assert (movie.elements[0].orig_width,movie.elements[0].orig_height)==(1280,720)
 s.render.image_settings.file_format='PNG'
 for frame in [1,80,160]:
  s.frame_set(frame);s.render.filepath=str(root/(name+'-decoded-'+str(frame)+'.png'));bpy.ops.render.render(write_still=True)
 audit.append({'vehicle':name,'frames':len(frames),'fps':20,'seconds':len(frames)/20,'resolution':[1280,720],'bytes':(root/(name+'.mp4')).stat().st_size,'audio':'silent'})
(root/'video-audit.json').write_text(json.dumps(audit,indent=2))
print('NITRO VIDEO VERIFIED',audit)
