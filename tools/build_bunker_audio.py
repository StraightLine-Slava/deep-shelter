"""Original mono placeholder loops. Rebuild without external recordings."""
from array import array
from math import sin, tau, exp
from pathlib import Path
import random
import sys
import wave

root = Path(__file__).resolve().parents[1] / "assets/audio/ambience"
rate = 16000
length = 8
rng = random.Random(1986)
air = 0.0
loops = {k: array("h") for k in ("ventilation", "generator", "drips", "fluorescent")}
for sample in range(rate * length):
    t = sample / rate
    phase = t * tau
    air = 0.944 * air + 0.056 * rng.uniform(-1, 1)
    wind = air * (0.67 + 0.18 * sin(phase * 0.25))
    hum = 0.10 * sin(phase * 100) + 0.035 * sin(phase * 200)
    motor = 0.21 * sin(phase * 48 + 0.2 * sin(phase * 0.5)) + 0.13 * sin(phase * 72)
    drips = 0.0
    for onset, pitch in [(0.4,630), (1.86,810), (4.27,575), (4.45,615), (6.8,740)]:
        d = t - onset
        if 0 < d < 0.6:
            drips += (1-exp(-d*350)) * exp(-d*18) * sin(tau * pitch * (d + d*d))
    values = (wind + 0.04 * sin(phase * 64), motor + 0.35 * wind + hum * 0.3,
              wind * 0.35 + drips * 0.72, wind * 0.29 + hum * (1 + 0.3*sin(phase * 0.5)))
    fade = min(1, t * 15, (length - t) * 15)
    for name, value in zip(loops, values):
        loops[name].append(round(32767 * value * fade))
for name, pcm in loops.items():
    if sys.byteorder == "big":
        pcm.byteswap()
    path = root / (name + ".wav")
    with wave.open(str(path), "wb") as file:
        file.setparams((1,2,rate,0,"NONE","NONE"))
        file.writeframes(pcm.tobytes())
    meta = path.with_suffix(".wav.import")
    if not meta.exists():
        meta.write_text('[remap]\nimporter="wav"\ntype="AudioStreamWAV"\n[params]\nedit/loop_mode=2\n')
