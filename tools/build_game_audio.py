"""Original, deterministic score and SFX for Starlight Racers; numpy + stdlib.
Music: hand-authored notes, layered additive/FM instruments, circular reverb tails.
No downloaded samples, voice, third-party melody, or network dependency.
"""
from pathlib import Path
import hashlib, json, math, wave
import numpy as np
ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT/'art/audio/source'
SFX = ROOT/'assets/audio/events'
RATE = 44100
rng = np.random.default_rng(20261026)
report = []

def wav(path, a, target=.72, loop=False):
    a = np.asarray(a, dtype=np.float64)
    a -= a.mean(axis=0)
    peak = float(np.max(np.abs(a)))
    a *= target/max(peak, 1e-8)
    if not loop:
        n = min(400,len(a)//5)
        a[:n] *= np.linspace(0,1,n)[:,None] if a.ndim==2 else np.linspace(0,1,n)
        a[-n:] *= np.linspace(1,0,n)[:,None] if a.ndim==2 else np.linspace(1,0,n)
    if loop:
        # Join both sides to the same value over 3 ms; no time removed from beat grid.
        n=128; midpoint=(a[0]+a[-1])*.5
        w=.5+.5*np.cos(np.linspace(0,np.pi,n))
        if a.ndim==2:w=w[:,None]
        a[:n]=a[:n]*(1-w)+midpoint*w
        a[-n:]=a[-n:]*(1-w[::-1])+midpoint*w[::-1]
    pcm = (a*32767).round().astype('<i2')
    with wave.open(str(path),'wb') as f:
        f.setnchannels(2 if a.ndim==2 else 1);f.setsampwidth(2);f.setframerate(RATE);f.writeframes(pcm.tobytes())
    report.append(dict(file=str(path.relative_to(ROOT)),seconds=round(len(a)/RATE,4),channels=2 if a.ndim==2 else 1,
        peak_dbfs=round(20*math.log10(np.max(np.abs(a))),2),rms_dbfs=round(20*math.log10(np.sqrt(np.mean(a*a))),2),
        seam_delta=float(np.max(np.abs(a[0]-a[-1]))) if loop else None,sha256=hashlib.sha256(path.read_bytes()).hexdigest()))

def tone(note, duration, kind='pluck'):
    t=np.arange(round(duration*RATE))/RATE;f=440*2**((note-69)/12)
    attack=np.minimum(t/.009,1)
    if kind=='bell':
        a=(np.sin(2*np.pi*f*t+2.3*np.sin(2*np.pi*2*f*t)*np.exp(-t*6))+.18*np.sin(2*np.pi*3*f*t))*np.exp(-t*3.5)
    elif kind=='pad':
        a=sum(np.sin(2*np.pi*f*k*t+(.003 if k%2 else -.003)*f*t)/k**2 for k in range(1,6))
        a*=np.minimum(t/.18,1)*np.minimum((duration-t)/.3,1)*.65
    elif kind=='bass':
        a=(np.sin(2*np.pi*f*t)+.22*np.sin(2*np.pi*2*f*t))*np.exp(-t*2.7)
    elif kind=='marimba':
        a=(np.sin(2*np.pi*f*t)+.32*np.sin(2*np.pi*4*f*t)*np.exp(-t*15))*np.exp(-t*5)
    else:
        a=sum(np.sin(2*np.pi*f*k*t)/k**2 for k in range(1,7))*np.exp(-t*4.2)
    return a*attack*np.minimum((duration-t)/.025,1)

def drum(kind,duration=.18):
    t=np.arange(round(duration*RATE))/RATE
    noise=rng.uniform(-1,1,len(t))
    if kind=='kick':return np.sin(2*np.pi*(48*t+4*(1-np.exp(-t*32))))*np.exp(-t*20)*np.minimum(t/.003,1)
    if kind=='snare':return (.55*noise+.3*np.sin(2*np.pi*170*t))*np.exp(-t*26)*np.minimum(t/.002,1)
    return (noise-np.roll(noise,1))*.18*np.exp(-t*75)*np.minimum(t/.002,1)

def score(name,bpm,bars,key,style):
    beat=60/bpm;length=round(bars*4*beat*RATE);a=np.zeros((length,2))
    def add(sample,when,amp=1,pan=0):
        idx=(round(when*beat*RATE)+np.arange(len(sample)))%length
        p=(pan+1)*np.pi/4
        np.add.at(a[:,0],idx,sample*amp*np.cos(p));np.add.at(a[:,1],idx,sample*amp*np.sin(p))
    chords=[(0,4,7,11),(9,12,16,19),(5,9,12,16),(7,11,14,17), (4,7,11,14),(9,12,16,19),(2,5,9,12),(7,11,14,17)]
    # Relative semitone motifs, varied A / B sections and intentional rests.
    motifs=[[(0,12),(.75,16),(1.5,19),(2.5,16),(3.25,14)],[(.5,12),(1.25,9),(2,12),(3,16)],
      [(0,17),(1,16),(1.75,12),(2.5,9)],[(0,14),(1.5,19),(2.25,17),(3.25,14)],
      [(0,16),(.75,19),(1.5,23),(2.75,19)],[(.5,21),(1.25,19),(2,16),(3,12)],
      [(0,14),(1,17),(2,21),(2.75,17)],[(0,19),(1,17),(2,14),(3,11)]]
    for bar in range(bars):
        chord=chords[bar%8];base=bar*4;B=(bar//8)%2==1
        for n in chord:add(tone(key+n,beat*4.3,'pad'),base,.037 if style!='aurora' else .065,(n%3-1)*.45)
        for k in [0,2]:add(tone(key-24+chord[0],beat*1.5,'bass'),base+k,.24)
        for k in range(8):
            n=chord[k%4]+key+(12 if B and k%3==0 else 0)
            add(tone(n,beat*.8,'marimba' if style=='garage' else 'pluck'),base+k*.5,.085,(-1 if k%2 else 1)*.38)
        for at,n in motifs[bar%8]:
            # Aurora gives space to the pads; garage alternate phrase has a softer answer.
            add(tone(key+n,beat*(1.65 if style=='aurora' else 1.1),'bell' if style=='aurora' else 'marimba' if style=='garage' else 'pluck'),base+at,.17 if B else .22,.12)
        for k in ([0,2] if style=='garage' else [0,1,2,3]):add(drum('kick',.3),base+k,.25 if style=='garage' else .35)
        for k in [1,3]:add(drum('snare'),base+k,.065 if style=='garage' else .12)
        for k in range(8):add(drum('hat',.09),base+k*.5,.15 if style=='garage' else .25,(-1 if k%2 else 1)*.3)
        if bar%4==3:
            for k in [3.5,3.75]:add(drum('hat',.08),base+k,.18,.2)
    # Circular stereo delays preserve the loop tail without silence or a new attack at seam.
    dry=a.copy()
    for delay,gain in [(beat*.75,.13),(beat*1.5,.06),(.041,.1)]:a+=np.roll(dry[:,::-1],round(delay*RATE),axis=0)*gain
    a=np.tanh(a*1.5)
    wav(SOURCE/(name+'.wav'),a,.65,True)

for d in [SOURCE,SFX]:d.mkdir(parents=True,exist_ok=True)
(SOURCE.parent/'.gdignore').touch()
score('garage',100,24,60,'garage')
score('cloud',128,32,62,'cloud')
score('aurora',120,32,64,'aurora')

def chord_event(name,notes,spacing=.11,dur=.75):
    a=np.zeros(round((spacing*(len(notes)-1)+dur)*RATE))
    for i,n in enumerate(notes):
        v=tone(n,dur,'bell')*.45;s=round(i*spacing*RATE);a[s:s+len(v)]+=v
    wav(SFX/(name+'.wav'),a,.55)
chord_event('click',[81],dur=.10)
chord_event('countdown',[76],dur=.16)
chord_event('go',[72,79,84],.06,.40)
chord_event('lap',[76,79,84,88],.09,.7)
chord_event('finish',[72,76,79,84,88,91,96],.13,1.55)
chord_event('record',[79,84,88,91,96,100,103],.12,1.6)
chord_event('rescue',[84,79,76,84],.10,.4)
chord_event('nitro_ready',[84,91],.09,.30)
t=np.arange(round(.42*RATE))/RATE
v=np.sin(np.pi*t/.42)**1.3*(.18*np.sin(2*np.pi*(180*t+700*t*t))+.10*rng.uniform(-1,1,len(t)))
wav(SFX/'nitro_start.wav',v,.62)
t=np.arange(RATE)/RATE
# Harmonics and periodic modulation make a continuous one-second sustain.
v=(.12*np.sin(2*np.pi*155*t)+.08*np.sin(2*np.pi*310*t)+.03*np.sin(2*np.pi*620*t))*(.86+.14*np.sin(2*np.pi*4*t))
wav(SFX/'nitro_loop.wav',v,.38,True)
# Round, low mechanical impact instead of a harsh crash.
t=np.arange(round(.24*RATE))/RATE
v=(np.sin(2*np.pi*(92*t-70*t*t))+.25*rng.uniform(-1,1,len(t)))*np.exp(-t*24)*np.minimum(t/.004,1)
wav(SFX/'bump.wav',v,.65)
(ROOT/'art/audio/manifest.json').write_text(json.dumps({'authoring':'Original deterministic composition and synthesis; no external samples. ElevenLabs attempt returned 429; no generated asset obtained.','sample_rate':RATE,'music_bpm':{'garage':100,'cloud':128,'aurora':120},'assets':report},ensure_ascii=False,indent=2))
print(json.dumps(report,indent=2))
