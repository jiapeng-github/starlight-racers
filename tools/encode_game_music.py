"""Run with Blender -b -P tools/encode_game_music.py. No image/video changes."""
import bpy,json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
rows=[]
for name in ['garage','cloud','aurora']:
    scene=bpy.context.scene
    if scene.sequence_editor:scene.sequence_editor_clear()
    editor=scene.sequence_editor_create()
    scene.render.fps=30
    source=root/'art/audio/source'/(name+'.wav')
    strip=editor.strips.new_sound(name,str(source),channel=1,frame_start=1)
    scene.render.fps=30;scene.frame_start=1
    scene.frame_end=strip.frame_final_end-1
    dest=root/'assets/audio/music'/(name+'.ogg')
    bpy.ops.sound.mixdown(filepath=str(dest),container='OGG',codec='VORBIS',format='S16',bitrate=160,accuracy=1024)
    rows.append({'file':str(dest.relative_to(root)),'bytes':dest.stat().st_size,'source':str(source.relative_to(root))})
(root/'art/audio/encoded.json').write_text(json.dumps(rows,indent=2))
print(rows)
