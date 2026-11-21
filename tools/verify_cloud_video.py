"""Decode both delivered MP4 files and save review frames using Blender VSE."""
from pathlib import Path
import bpy,json,sys
root=Path(__file__).resolve().parents[1]/(sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else 'docs/previews/cloud-polish')
rows=[]
for name,count in [('full-lap',702),('observatory-200m',90)]:
 bpy.ops.wm.read_factory_settings(use_empty=True)
 s=bpy.context.scene;s.sequence_editor_create()
 strip=s.sequence_editor.strips.new_movie(name,str(root/(name+'.mp4')),channel=1,frame_start=1)
 assert strip.frame_duration==count,(name,strip.frame_duration)
 assert strip.elements[0].orig_width==960 and strip.elements[0].orig_height==540
 s.render.resolution_x=960;s.render.resolution_y=540;s.render.resolution_percentage=100
 s.render.fps=12;s.view_settings.view_transform='Standard';s.view_settings.look='None'
 s.render.image_settings.file_format='PNG'
 for tag,frame in [('start',1),('middle',count//2),('end',count)]:
  s.frame_set(frame);s.render.filepath=str(root/(name+'-'+tag+'.png'))
  bpy.ops.render.render(write_still=True)
 rows.append({'file':name+'.mp4','decoded_frames':strip.frame_duration,'width':960,'height':540,'fps':12,'seconds':count/12,'bytes':(root/(name+'.mp4')).stat().st_size})
(root/'video-audit.json').write_text(json.dumps(rows,indent=2))
print('CLOUD_VIDEO_DECODE_VERIFIED',rows)
