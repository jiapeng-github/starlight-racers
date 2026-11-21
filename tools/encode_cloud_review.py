"""Blender VSE encodes actual Godot frames without retouching or added imagery."""
from pathlib import Path
import bpy,json,sys
root=Path(__file__).resolve().parents[1]
out=root/(sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else 'docs/previews/cloud-polish')
report=json.loads((out/'driving-capture.json').read_text())
assert report['laps']>=1 and report['rescues']==0
for name,frames in [('full-lap',report['frames']),('observatory-200m',[f for f in report['frames'] if .42<=f['fraction']<=.55])]:
 bpy.ops.wm.read_factory_settings(use_empty=True)
 s=bpy.context.scene;s.sequence_editor_create()
 strip=s.sequence_editor.strips.new_image('Actual Godot gameplay',frames[0]['file'],channel=1,frame_start=1)
 for frame in frames[1:]:strip.elements.append(Path(frame['file']).name)
 strip.frame_final_duration=len(frames)
 s.render.resolution_x=960;s.render.resolution_y=540;s.render.resolution_percentage=100
 s.frame_start=1;s.frame_end=len(frames);s.render.fps=12
 s.view_settings.view_transform='Standard';s.view_settings.look='None';s.view_settings.exposure=0;s.view_settings.gamma=1
 s.render.image_settings.file_format='FFMPEG';s.render.ffmpeg.format='MPEG4';s.render.ffmpeg.codec='H264';s.render.ffmpeg.constant_rate_factor='HIGH'
 s.render.filepath=str(out/(name+'.mp4'))
 bpy.ops.render.render(animation=True)
 print('CLOUD_VIDEO_COMPLETE',name,len(frames))
