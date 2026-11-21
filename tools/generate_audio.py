"""Deterministic original synthesized placeholder SFX; Python standard library only."""
from pathlib import Path
import math
import random
import struct
import wave

RATE = 22050
DEST = Path(__file__).resolve().parents[1] / 'assets/audio'
DEST.mkdir(parents=True, exist_ok=True)
rng = random.Random(2718)

def write(name, duration, sample):
    count = round(duration * RATE)
    data = bytearray()
    for i in range(count):
        value = max(-0.95, min(0.95, sample(i / RATE, duration)))
        data.extend(struct.pack('<h', round(value * 32767)))
    with wave.open(str(DEST / name), 'wb') as out:
        out.setparams((1, 2, RATE, count, 'NONE', 'not compressed'))
        out.writeframes(data)

# Integer harmonics over exactly one second keep the engine loop continuous.
write('engine.wav', 1, lambda t, d: (0.25*math.sin(math.tau*75*t) +
      0.12*math.sin(math.tau*150*t) + 0.05*math.sin(math.tau*225*t)) *
      (0.85 + 0.15*math.cos(math.tau*25*t)))
write('boost.wav', .65, lambda t, d: math.sin(math.pi*t/d)**1.2 *
      (0.16*math.sin(math.tau*(240*t+330*t*t)) + 0.12*rng.uniform(-1,1)))
write('bump.wav', .2, lambda t, d: min(1,t/.005)*math.exp(-28*t) *
      (0.35*math.sin(math.tau*85*t) + 0.17*rng.uniform(-1,1)))
print('Generated engine, boost and bump WAV files.')
