"""Original deterministic loops, standard library only; no sampled third-party audio."""
from pathlib import Path
import math, random, struct, wave, json
root=Path(__file__).resolve().parents[1]
out=root/'assets/audio/cloud';out.mkdir(parents=True,exist_ok=True)
rate=22050;duration=8;count=rate*duration
rng=random.Random(1014)
noise=[rng.uniform(-1,1) for _ in range(count)]
low=0.;water=[];wind=[];garden=[]
for i,n in enumerate(noise):
 t=i/rate
 low=.985*low+.015*n
 wind.append(low*.8+math.sin(math.tau*22*t)*.008)
 water.append(n*.045+low*.22+math.sin(math.tau*130*t)*.004)
 phase=t%2
 envelope=math.sin(math.pi*min(1,phase/.20))**2 if phase<.20 else 0
 garden.append(envelope*.035*math.sin(math.tau*(1800*phase+2300*phase*phase)))
# Make a short equal-length boundary crossfade; keep every loop endpoint continuous.
for name,samples in [('wind',wind),('waterfall',water),('garden',garden)]:
 fade=rate//4
 for i in range(fade):
  f=i/fade
  samples[-fade+i]=samples[-fade+i]*(1-f)+samples[i]*f
 samples=samples[fade:]
 peak=max(abs(s) for s in samples)
 with wave.open(str(out/(name+'.wav')),'wb') as w:
  w.setparams((1,2,rate,len(samples),'NONE','not compressed'))
  w.writeframes(b''.join(struct.pack('<h',round(max(-1,min(1,s))*32767)) for s in samples))
 print(name,'seconds',len(samples)/rate,'peak',peak)
(out/'sources.json').write_text(json.dumps({'authoring':'Original synthesized ambience; tools/generate_cloud_ambience.py; no third-party recordings','license':'Project original assets','loops':['wind.wav','waterfall.wav','garden.wav'],'rate':rate},indent=2))
