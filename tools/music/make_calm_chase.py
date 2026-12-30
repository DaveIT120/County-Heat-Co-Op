#!/usr/bin/env python3
"""Ruhige Schleichfassung des Verfolgungslieds (chase_calm.ogg) aus chase.ogg.

chase.ogg: „Chase!“ von Ted Kerr (Wolfgang_), CC0. 150 BPM, 48 Takte, läuft als Schleife.
Schlagzeug weitgehend heraus, langsamer (120 BPM), etwas tiefer, dumpfer und mit Hall. Dazu ein leiser
Herzschlag und ein Ticken. Braucht numpy, scipy, librosa, soundfile und ffmpeg.
    python3 tools/music/make_calm_chase.py
"""
import subprocess, pathlib
import numpy as np, librosa
from scipy.signal import butter, sosfilt, fftconvolve

HERE = pathlib.Path(__file__).resolve().parents[2]/"assets/audio/music"
SR = 44100
SLOW = 0.8
y, _ = librosa.load(HERE/"chase.ogg", sr=SR, mono=False)
n = y.shape[1]
pad = 8*SR
rng = np.random.default_rng(7)
beats = librosa.frames_to_time(librosa.beat.beat_track(y=librosa.to_mono(y), sr=SR, bpm=150)[1], sr=SR)
phase = np.angle(np.mean(np.exp(2j*np.pi*beats/0.4)))/(2*np.pi)*0.4 % 0.4
sides = []
for channel in y:
    wrapped = np.concatenate([channel[-pad:], channel, channel[:pad]])
    spec = librosa.stft(wrapped, n_fft=4096, hop_length=1024)
    tones, drums = librosa.decompose.hpss(spec, margin=(2.0, 3.0))
    calm = librosa.istft(tones+drums*0.06, hop_length=1024, length=len(wrapped))
    calm = librosa.effects.time_stretch(calm, rate=SLOW, n_fft=4096)
    calm = librosa.effects.pitch_shift(calm, sr=SR, n_steps=-2, n_fft=4096)
    calm = sosfilt(butter(2, 1500, "low", fs=SR, output="sos"), calm)
    calm = sosfilt(butter(2, 55, "high", fs=SR, output="sos"), calm)
    # Hall: abklingendes Rauschen, je Seite anders.
    t = np.arange(int(2.6*SR))/SR
    room = rng.standard_normal(len(t))*np.exp(-t*2.6)
    room = sosfilt(butter(2, 2400, "low", fs=SR, output="sos"), room)
    room /= np.sqrt(np.sum(room**2))
    wet = fftconvolve(calm, room)[:len(calm)]
    start = int(pad/SLOW); long = int(round(n/SLOW))
    sides.append((calm*0.75+wet*0.55)[start:start+long])
out = np.array(sides)
out *= 0.105/np.sqrt(np.mean(out**2))
long = out.shape[1]
def put(sound, at, gain):
    where = (int(at*SR)+np.arange(len(sound)))%long
    out[:, where] += sound*gain
t = np.arange(int(0.34*SR))/SR
heart = np.sin(2*np.pi*(46*t+7*(1-np.exp(-t*26))))*np.exp(-t*13)*np.minimum(1, t*400)
t = np.arange(int(0.05*SR))/SR
tick = sosfilt(butter(2, [3500, 8000], "band", fs=SR, output="sos"), rng.standard_normal(len(t)))*np.exp(-t*120)
beat = 0.4/SLOW
for i in range(int(round(long/SR/beat))):
    at = phase/SLOW+i*beat
    if i%4 == 0:
        put(heart, at, 0.30); put(heart, at+beat*0.62, 0.17)
    if i%2 == 1:
        put(tick, at, 0.10)
# Lautstärke atmet kaum, Spitzen weich begrenzt.
out = np.tanh(out*1.3)/1.3
out *= 0.8/np.max(np.abs(out))
raw = (np.clip(out, -1, 1).T*32767).astype("<i2").tobytes()
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(HERE/"chase_calm.ogg")], input=raw, check=True)
seam = np.abs(out[:, 0]-out[:, -1]).max(); step = np.abs(np.diff(out[0])).max()
print("%.2f s, Effektivwert %.3f, Naht %.4f (größter Schritt %.4f)" % (long/SR, np.sqrt(np.mean(out**2)), seam, step))
