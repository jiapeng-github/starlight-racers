"""Decode shipped Ogg/WAV assets with Blender aud, measure headroom and loop seams."""
import aud, numpy as np, json, wave
from pathlib import Path
root=Path(__file__).resolve().parents[1];out=root/'docs/previews/audio';out.mkdir(exist_ok=True)
rows=[]
for path in sorted((root/'assets/audio/music').glob('*.ogg'))+sorted((root/'assets/audio/events').glob('*.wav')):
    snd=aud.Sound.file(str(path));data=snd.data();rate,channels=snd.specs
    a=np.array(data);peak=float(np.max(np.abs(a)));rms=float(np.sqrt(np.mean(a*a)))
    row=dict(file=str(path.relative_to(root)),sample_rate=rate,channels=channels,frames=len(a),seconds=len(a)/rate,peak=peak,rms=rms,finite=bool(np.isfinite(a).all()),bytes=path.stat().st_size)
    assert peak < .99 and rms > .001 and row['finite'],row
    if path.suffix=='.ogg':
        row['loop_seam_delta']=float(np.max(np.abs(a[0]-a[-1])))
        row['last_100ms_rms']=float(np.sqrt(np.mean(a[-int(rate*.1):]**2)))
        assert row['loop_seam_delta'] < .025 and row['last_100ms_rms'] > .001,row
        with wave.open(str(out/(path.stem+'-preview.wav')),'wb') as f:
            f.setnchannels(channels);f.setsampwidth(2);f.setframerate(int(rate));f.writeframes((a[:int(rate*16)]*32767).astype('<i2').tobytes())
    rows.append(row)
(out/'asset-audit.json').write_text(json.dumps({'scope':'Actual decoded shipping files; technical measurements, not a subjective listening approval','assets':rows,'failures':0},indent=2))
print('AUDIO ASSET AUDIT:',len(rows),'files; 0 failures')
