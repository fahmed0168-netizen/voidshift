#!/usr/bin/env python3
"""Generate every VOIDSHIFT sound effect from scratch.

All output is synthesized here (noise, oscillators, simple filters), so the
audio in this repo is original work released with the game. Deterministic:
a fixed seed makes byte-identical files on every run.

Usage: python3 tools/gen_audio.py [outdir]
"""
import math
import os
import random
import struct
import sys
import wave

SR = 44100
rnd = random.Random(20261208)


def write_wav(path, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = 0.92 / peak if peak > 0.98 else 1.0
    data = bytearray()
    for s in samples:
        v = int(max(-1.0, min(1.0, s * scale)) * 32767)
        data += struct.pack("<h", v)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(data))


def env(n, attack, decay, curve=2.0):
    """Simple attack/decay envelope over n samples."""
    a = max(1, int(attack * SR))
    out = []
    for i in range(n):
        if i < a:
            out.append(i / a)
        else:
            t = (i - a) / max(1, n - a)
            out.append(max(0.0, (1.0 - t) ** curve))
    return out


def noise(n):
    return [rnd.uniform(-1, 1) for _ in range(n)]


def lowpass(sig, cutoff):
    a = math.exp(-2.0 * math.pi * cutoff / SR)
    out = []
    y = 0.0
    for s in sig:
        y = (1 - a) * s + a * y
        out.append(y)
    return out


def highpass(sig, cutoff):
    lp = lowpass(sig, cutoff)
    return [s - l for s, l in zip(sig, lp)]


def bandpass(sig, lo, hi):
    return lowpass(highpass(sig, lo), hi)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = [0.0] * n
    for p in parts:
        for i, s in enumerate(p):
            out[i] += s
    return out


def gain(sig, g):
    return [s * g for s in sig]


def concat(*parts):
    out = []
    for p in parts:
        out.extend(p)
    return out


def tone(n, freq, kind="sine", detune=0.0, phase=0.0):
    out = []
    for i in range(n):
        t = i / SR
        f = freq * (1.0 + detune)
        if kind == "sine":
            v = math.sin(2 * math.pi * f * t + phase)
        elif kind == "tri":
            v = 2.0 * abs(2.0 * ((f * t + phase / 6.283) % 1.0) - 1.0) - 1.0
        elif kind == "saw":
            v = 2.0 * ((f * t) % 1.0) - 1.0
        else:
            v = 1.0 if math.sin(2 * math.pi * f * t + phase) >= 0 else -1.0
        out.append(v)
    return out


def fm(n, carrier, mod, index):
    out = []
    for i in range(n):
        t = i / SR
        m = math.sin(2 * math.pi * mod * t) * index
        out.append(math.sin(2 * math.pi * carrier * t + m))
    return out


def comb(sig, delay_s, feedback=0.35, mix_amt=0.35):
    d = int(delay_s * SR)
    if d <= 0 or d >= len(sig):
        return sig
    out = list(sig)
    for i in range(d, len(out)):
        out[i] += out[i - d] * feedback * mix_amt
    return out


def sweep(n, f0, f1, kind="sine"):
    out = []
    ph = 0.0
    for i in range(n):
        f = f0 + (f1 - f0) * (i / n)
        ph += 2 * math.pi * f / SR
        if kind == "sine":
            out.append(math.sin(ph))
        elif kind == "saw":
            out.append(2.0 * ((ph / (2 * math.pi)) % 1.0) - 1.0)
        else:
            out.append(1.0 if math.sin(ph) >= 0 else -1.0)
    return out


def shaped(sig, e):
    return [s * g for s, g in zip(sig, e)]


def make_footstep(kind):
    if kind == "concrete":
        n = int(0.16 * SR)
        s = bandpass(noise(n), 300, 3200)
        s = shaped(s, env(n, 0.002, 0.14, 2.6))
        thud = shaped(tone(n, rnd.uniform(70, 95)), env(n, 0.001, 0.06, 3.0))
        return mix(gain(s, 0.7), gain(thud, 0.5))
    if kind == "metal":
        n = int(0.42 * SR)
        s = bandpass(noise(n), 900, 7000)
        s = shaped(s, env(n, 0.001, 0.30, 3.2))
        ring = mix(tone(n, rnd.uniform(680, 900)), tone(n, rnd.uniform(1500, 2100)))
        ring = shaped(ring, env(n, 0.001, 0.34, 2.2))
        return mix(gain(s, 0.55), gain(ring, 0.22))
    # dirt / gravel
    n = int(0.22 * SR)
    s = bandpass(noise(n), 200, 2400)
    s = shaped(s, env(n, 0.003, 0.18, 2.0))
    return gain(s, 0.85)


def make_ambient_ship():
    n = int(8.0 * SR)
    hum = mix(tone(n, 54.0), gain(tone(n, 108.0), 0.4), gain(tone(n, 162.0), 0.15))
    hum = [h * (0.85 + 0.15 * math.sin(2 * math.pi * 0.11 * i / SR)) for i, h in enumerate(hum)]
    air = gain(lowpass(noise(n), 700), 0.22)
    return mix(gain(hum, 0.5), air)


def make_ambient_wind():
    n = int(9.0 * SR)
    base = lowpass(noise(n), 900)
    mod = [0.55 + 0.45 * math.sin(2 * math.pi * 0.07 * i / SR) for i in range(n)]
    gust = [b * m for b, m in zip(base, mod)]
    low = gain(lowpass(noise(n), 180), 0.6)
    return mix(gain(gust, 0.75), low)


def make_ambient_facility():
    n = int(10.0 * SR)
    drone = mix(tone(n, 41.0), gain(tone(n, 61.5), 0.5), gain(tone(n, 82.0), 0.25))
    drone = [d * (0.8 + 0.2 * math.sin(2 * math.pi * 0.05 * i / SR)) for i, d in enumerate(drone)]
    rumble = gain(lowpass(noise(n), 240), 0.5)
    distant = [0.0] * n
    for _ in range(4):
        pos = rnd.randrange(0, n - SR)
        blip = shaped(gain(tone(int(0.5 * SR), rnd.uniform(300, 900)), 0.05), env(int(0.5 * SR), 0.05, 0.45, 1.5))
        for i, b in enumerate(blip):
            distant[pos + i] += b
    return mix(gain(drone, 0.42), gain(rumble, 0.5), gain(comb(distant, 0.09, 0.4, 0.6), 1.0))


def make_ambient_tense():
    n = int(6.0 * SR)
    a = gain(tone(n, 33.0), 0.6)
    b = gain(fm(n, 58.0, 0.7, 2.5), 0.18)
    pulse = [0.5 + 0.5 * math.sin(2 * math.pi * 1.1 * i / SR) for i in range(n)]
    b = [x * p for x, p in zip(b, pulse)]
    return mix(a, b)


def make_drip():
    n = int(0.5 * SR)
    s = shaped(sweep(n, 1500, 520), env(n, 0.001, 0.42, 3.0))
    return mix(gain(s, 0.6), gain(comb(s, 0.055, 0.5, 0.5), 0.5))


def make_creak():
    n = int(0.9 * SR)
    s = []
    ph = 0.0
    for i in range(n):
        f = 120 + 60 * math.sin(2 * math.pi * 3.1 * i / SR) + rnd.uniform(-8, 8)
        ph += 2 * math.pi * f / SR
        s.append((2.0 * ((ph / (2 * math.pi)) % 1.0) - 1.0) * 0.4)
    s = bandpass(s, 150, 1800)
    return shaped(s, env(n, 0.08, 0.8, 1.4))


def make_clank():
    n = int(0.7 * SR)
    body = mix(tone(n, 320), gain(tone(n, 745), 0.6), gain(tone(n, 1290), 0.35))
    body = shaped(body, env(n, 0.001, 0.6, 2.5))
    hit = shaped(bandpass(noise(n), 1200, 9000), env(n, 0.001, 0.05, 3.0))
    return mix(gain(body, 0.45), gain(hit, 0.5))


def make_door(open_):
    n = int(1.3 * SR)
    base = make_creak()
    motor = gain(tone(n, 88 if open_ else 66), 0.25)
    motor = shaped(motor, env(n, 0.05, 1.1, 1.2))
    thud = concat([0.0] * int((0.9 if open_ else 0.2) * SR), shaped(tone(int(0.3 * SR), 90), env(int(0.3 * SR), 0.001, 0.25, 3.0)))
    return mix(base, motor, gain(thud, 0.5))


def make_pickup():
    n = int(0.35 * SR)
    a = shaped(tone(n, 420), env(n, 0.002, 0.2, 2.5))
    b = shaped(tone(n, 630), env(n, 0.002, 0.15, 2.5))
    return mix(gain(a, 0.4), gain(b, 0.25), gain(make_clank(), 0.2))


def make_drop():
    n = int(0.6 * SR)
    thud = shaped(mix(tone(n, 95), gain(tone(n, 140), 0.5)), env(n, 0.001, 0.35, 2.8))
    rattle = shaped(bandpass(noise(n), 500, 5000), env(n, 0.001, 0.3, 2.0))
    return mix(gain(thud, 0.6), gain(rattle, 0.3))


def make_click():
    n = int(0.08 * SR)
    s = shaped(bandpass(noise(n), 1500, 9000), env(n, 0.0005, 0.05, 4.0))
    t = shaped(tone(n, 2400), env(n, 0.0005, 0.02, 5.0))
    return mix(gain(s, 0.6), gain(t, 0.3))


def make_hurt():
    n = int(0.5 * SR)
    s = shaped(bandpass(noise(n), 200, 2000), env(n, 0.002, 0.35, 2.2))
    v = shaped(sweep(n, 220, 90, "saw"), env(n, 0.005, 0.4, 2.0))
    return mix(gain(s, 0.4), gain(v, 0.35))


def make_growl():
    n = int(1.6 * SR)
    base = fm(n, 62, 31, 4.0)
    rough = [b * (0.6 + 0.4 * math.sin(2 * math.pi * 17 * i / SR)) for i, b in enumerate(base)]
    rough = lowpass(rough, 1200)
    return shaped(gain(rough, 0.6), env(n, 0.15, 1.4, 1.3))


def make_scream():
    n = int(1.2 * SR)
    s = sweep(n, 900, 300, "saw")
    s = bandpass(s, 300, 5000)
    vib = [x * (0.7 + 0.3 * math.sin(2 * math.pi * 22 * i / SR)) for i, x in enumerate(s)]
    return shaped(gain(vib, 0.5), env(n, 0.02, 1.1, 1.5))


def make_alert():
    n = int(0.9 * SR)
    s = mix(fm(n, 180, 90, 6.0), gain(sweep(n, 400, 120, "tri"), 0.4))
    return shaped(gain(s, 0.4), env(n, 0.01, 0.8, 1.6))


def make_monster_step():
    n = int(0.35 * SR)
    s = shaped(lowpass(noise(n), 500), env(n, 0.002, 0.28, 2.4))
    t = shaped(tone(n, 55), env(n, 0.001, 0.2, 3.0))
    return mix(gain(s, 0.5), gain(t, 0.6))


def make_ui(kind):
    if kind == "click":
        n = int(0.07 * SR)
        return shaped(gain(tone(n, 900), 0.35), env(n, 0.001, 0.05, 3.0))
    if kind == "hover":
        n = int(0.05 * SR)
        return shaped(gain(tone(n, 1400), 0.15), env(n, 0.001, 0.04, 3.0))
    if kind == "confirm":
        n = int(0.3 * SR)
        a = shaped(tone(n, 660), env(n, 0.002, 0.12, 2.0))
        b = concat([0.0] * int(0.08 * SR), shaped(tone(int(0.2 * SR), 990), env(int(0.2 * SR), 0.002, 0.18, 2.0)))
        return mix(gain(a, 0.3), gain(b, 0.3))
    n = int(0.25 * SR)
    return shaped(gain(sweep(n, 500, 200, "tri"), 0.3), env(n, 0.002, 0.2, 2.0))


def make_beep(error=False):
    n = int(0.22 * SR)
    f = 320 if error else 880
    s = shaped(tone(n, f), env(n, 0.002, 0.18, 2.0))
    return gain(s, 0.35)


def make_alarm():
    n = int(2.0 * SR)
    out = []
    for i in range(n):
        t = i / SR
        f = 700 if int(t * 3) % 2 == 0 else 520
        out.append(math.sin(2 * math.pi * f * t) * 0.35)
    return shaped(out, env(n, 0.02, 1.9, 1.2))


def make_heartbeat():
    n = int(0.9 * SR)
    def beat(at, amp):
        m = int(0.16 * SR)
        b = shaped(tone(m, 55), env(m, 0.005, 0.12, 3.0))
        return concat([0.0] * int(at * SR), gain(b, amp))
    return mix(beat(0.0, 0.7), beat(0.28, 0.45))


def make_breath():
    n = int(1.1 * SR)
    s = bandpass(noise(n), 400, 3000)
    e = [0.0] * n
    for i in range(n):
        t = i / n
        e[i] = max(0.0, math.sin(math.pi * min(1.0, t * 1.6)) ** 1.5) * (0.6 if t < 0.5 else 1.0)
    return shaped(gain(s, 0.4), e)


def make_cash():
    n = int(0.9 * SR)
    out = [0.0] * n
    for k in range(7):
        m = int(0.12 * SR)
        pos = rnd.randrange(0, n - m)
        blip = shaped(mix(tone(m, rnd.uniform(900, 2200)), gain(noise(m), 0.3)), env(m, 0.001, 0.08, 3.0))
        for i, b in enumerate(blip):
            out[pos + i] += b * 0.25
    return out


def make_ping():
    n = int(1.4 * SR)
    s = shaped(sweep(n, 1200, 900), env(n, 0.005, 1.2, 2.0))
    return mix(gain(s, 0.3), gain(comb(s, 0.11, 0.6, 0.5), 0.35))


def make_machine():
    n = int(3.0 * SR)
    hum = mix(tone(n, 120), gain(tone(n, 240), 0.3))
    clank = concat([0.0] * int(1.2 * SR), gain(make_clank(), 0.3))
    return mix(gain(hum, 0.2), clank)


SOUNDS = {
    "amb_ship": make_ambient_ship,
    "amb_wind": make_ambient_wind,
    "amb_facility": make_ambient_facility,
    "amb_tense": make_ambient_tense,
    "drip_1": make_drip,
    "drip_2": make_drip,
    "creak_1": make_creak,
    "creak_2": make_creak,
    "clank_1": make_clank,
    "clank_2": make_clank,
    "machine_1": make_machine,
    "door_open": lambda: make_door(True),
    "door_close": lambda: make_door(False),
    "pickup": make_pickup,
    "drop": make_drop,
    "flashlight_click": make_click,
    "hurt_1": make_hurt,
    "hurt_2": make_hurt,
    "monster_growl_1": make_growl,
    "monster_growl_2": make_growl,
    "monster_scream": make_scream,
    "monster_alert": make_alert,
    "monster_step_1": make_monster_step,
    "monster_step_2": make_monster_step,
    "ui_click": lambda: make_ui("click"),
    "ui_hover": lambda: make_ui("hover"),
    "ui_confirm": lambda: make_ui("confirm"),
    "ui_back": lambda: make_ui("back"),
    "beep": make_beep,
    "error_beep": lambda: make_beep(True),
    "alarm": make_alarm,
    "heartbeat": make_heartbeat,
    "breath": make_breath,
    "cash": make_cash,
    "ping": make_ping,
}


def main():
    outdir = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    os.makedirs(outdir, exist_ok=True)
    total = 0
    for name, fn in sorted(SOUNDS.items()):
        samples = fn()
        path = os.path.join(outdir, name + ".wav")
        write_wav(path, samples)
        size = os.path.getsize(path)
        total += size
        print("%-18s %6.2fs %7d bytes" % (name, len(samples) / SR, size))
    for kind in ("concrete", "metal", "dirt"):
        for i in (1, 2, 3):
            samples = make_footstep(kind)
            path = os.path.join(outdir, "step_%s_%d.wav" % (kind, i))
            write_wav(path, samples)
            size = os.path.getsize(path)
            total += size
            print("%-18s %6.2fs %7d bytes" % (os.path.basename(path), len(samples) / SR, size))
    print("total %d files, %.2f MB" % (len(SOUNDS) + 9, total / 1048576.0))


# --- Ambience layers -------------------------------------------------------
# These are loops, not one-shots, and they are written at 22.05 kHz because a
# bed that never stops would otherwise cost megabytes for no audible gain.
LOOP_SR = 22050


def write_wav_at(path, samples, sr):
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = 0.92 / peak if peak > 0.98 else 1.0
    data = bytearray()
    for s in samples:
        v = int(max(-1.0, min(1.0, s * scale)) * 32767)
        data += struct.pack("<h", v)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(bytes(data))


def _lowpass(xs, a):
    y = 0.0
    out = []
    for v in xs:
        y += a * (v - y)
        out.append(y)
    return out


def _close_loop(xs, fade_s):
    """Blend the tail into the head so the loop has no seam."""
    n = int(fade_s * LOOP_SR)
    if n * 2 >= len(xs):
        return xs
    head = xs[:n]
    tail = xs[-n:]
    body = xs[n:-n]
    blend = [tail[i] * (1.0 - i / float(n)) + head[i] * (i / float(n)) for i in range(n)]
    return blend + body + blend


def _normalise(xs, level):
    peak = max(1e-9, max(abs(v) for v in xs))
    return [level * v / peak for v in xs]


def make_amb_bed():
    """Low rumble that never stops. Partials are multiples of 1/30 Hz so the
    30 s loop closes on itself; the noise floor is crossfaded."""
    dur = 30.0
    n = int(dur * LOOP_SR)
    tone = []
    for i in range(n):
        t = i / float(LOOP_SR)
        tone.append(
            0.55 * math.sin(2 * math.pi * (1140 / dur) * t)
            + 0.35 * math.sin(2 * math.pi * (1530 / dur) * t + 1.1)
            + 0.22 * math.sin(2 * math.pi * (2190 / dur) * t + 2.4)
            + 0.12 * math.sin(2 * math.pi * (3000 / dur) * t)
        )
    noise = _lowpass([rnd.uniform(-1, 1) for _ in range(n)], 0.004)
    noise = _normalise(noise, 1.0)
    mixed = [0.55 * a + 0.45 * b for a, b in zip(tone, noise)]
    return _normalise(_close_loop(mixed, 1.0), 0.42)


def make_amb_tension_layer():
    """Two close partials that beat against each other, swelling twice per 24 s
    loop. Rides under the bed and is raised when the crew is in trouble."""
    dur = 24.0
    n = int(dur * LOOP_SR)
    out = []
    for i in range(n):
        t = i / float(LOOP_SR)
        swell = 0.45 + 0.55 * abs(math.sin(math.pi * t / (dur * 0.5)))
        v = 0.6 * math.sin(2 * math.pi * (2760 / dur) * t)
        v += 0.5 * math.sin(2 * math.pi * (2782 / dur) * t + 0.7)
        v += 0.25 * math.sin(2 * math.pi * (5520 / dur) * t + 1.9)
        out.append(swell * v)
    return _normalise(_close_loop(out, 0.8), 0.38)


def make_monster_presence():
    """Slow rasping breath for the distance-attenuated loop each monster
    carries. Two breaths per 8 s."""
    dur = 8.0
    n = int(dur * LOOP_SR)
    breath = _normalise(_lowpass([rnd.uniform(-1, 1) for _ in range(n)], 0.06), 1.0)
    out = []
    for i in range(n):
        t = i / float(LOOP_SR)
        e = max(0.0, math.sin(2 * math.pi * t / dur * 2.0)) ** 2
        rasp = 0.6 + 0.4 * math.sin(2 * math.pi * 37.0 * t)
        out.append(e * rasp * breath[i])
    return _normalise(_close_loop(out, 0.4), 0.5)


def make_amb_bed_b():
    """Second bed at a different length (26 s), so the two together never line
    up and the loop period stops being audible."""
    dur = 26.0
    n = int(dur * LOOP_SR)
    tone = []
    for i in range(n):
        t = i / float(LOOP_SR)
        tone.append(
            0.5 * math.sin(2 * math.pi * (988 / dur) * t + 0.4)
            + 0.4 * math.sin(2 * math.pi * (1326 / dur) * t + 2.0)
            + 0.2 * math.sin(2 * math.pi * (2340 / dur) * t + 0.9)
        )
    noise = _normalise(_lowpass([rnd.uniform(-1, 1) for _ in range(n)], 0.0025), 1.0)
    mixed = [0.5 * a + 0.5 * b for a, b in zip(tone, noise)]
    return _normalise(_close_loop(mixed, 1.0), 0.34)


def _presence(rate_hz, band, rasp_hz, level, dur=8.0):
    n = int(dur * LOOP_SR)
    src = _normalise(_lowpass([rnd.uniform(-1, 1) for _ in range(n)], band), 1.0)
    out = []
    for i in range(n):
        t = i / float(LOOP_SR)
        e = max(0.0, math.sin(2 * math.pi * t / dur * rate_hz)) ** 2
        rasp = 0.6 + 0.4 * math.sin(2 * math.pi * rasp_hz * t)
        out.append(e * rasp * src[i])
    return _normalise(_close_loop(out, 0.4), level)


def make_presence_watcher():
    return _presence(2.0, 0.16, 61.0, 0.42)


def make_presence_crawler():
    return _presence(6.0, 0.30, 143.0, 0.36, 6.0)


def make_presence_lurker():
    return _presence(1.0, 0.02, 23.0, 0.48, 9.0)


def make_presence_mimic():
    return _presence(3.0, 0.08, 47.0, 0.40, 7.0)


LOOPS = {
    "amb_bed": make_amb_bed,
    "amb_bed_b": make_amb_bed_b,
    "presence_watcher": make_presence_watcher,
    "presence_crawler": make_presence_crawler,
    "presence_lurker": make_presence_lurker,
    "presence_mimic": make_presence_mimic,
    "amb_tension_layer": make_amb_tension_layer,
    "monster_presence": make_monster_presence,
}


def write_loops(outdir):
    total = 0
    for name, fn in sorted(LOOPS.items()):
        samples = fn()
        path = os.path.join(outdir, name + ".wav")
        write_wav_at(path, samples, LOOP_SR)
        size = os.path.getsize(path)
        total += size
        print("%-20s %6.2fs %7d bytes" % (name, len(samples) / float(LOOP_SR), size))
    print("loops: %d files, %.2f MB" % (len(LOOPS), total / 1048576.0))


if __name__ == "__main__":
    if "--loops-only" in sys.argv:
        args = [a for a in sys.argv[1:] if not a.startswith("--")]
        write_loops(args[0] if args else "assets/audio")
    else:
        main()
        write_loops(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio"))
