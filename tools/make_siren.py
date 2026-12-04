"""Writes the drill siren: a rising and falling "wail", 28 s
(iOS plays notification sounds only up to 30 s).
Usage: python3 tools/make_siren.py out.wav  then  afconvert -f caff -d LEI16 out.wav DaiynBol/Resources/drill_siren.caf"""
import math, struct, sys, wave
rate, seconds = 22050, 28
lo, hi, period = 650.0, 1500.0, 2.0   # Hz, Hz, seconds per rise+fall
phase, frames = 0.0, bytearray()
for i in range(rate * seconds):
    t = i / rate
    f = lo + (hi - lo) * (0.5 - 0.5 * math.cos(2 * math.pi * t / period))
    phase += 2 * math.pi * f / rate
    # a little 3rd harmonic makes it sound like a siren, not a pure beep
    s = 0.75 * math.sin(phase) + 0.2 * math.sin(3 * phase)
    fade = min(1.0, t / 0.05, (seconds - t) / 0.3)
    frames += struct.pack('<h', int(32767 * 0.95 * s * fade))
with wave.open(sys.argv[1], 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(bytes(frames))
