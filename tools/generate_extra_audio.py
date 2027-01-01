#!/usr/bin/env python3
"""Generates Goblin SFX, Lore Trace chime, and Dramatic Intro Cutscene music & SFX."""

import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import generate_audio as ga

SR = ga.SR


def generate_extras() -> None:
    rng = np.random.default_rng(909)

    # 1. Goblin wake: mischievous high cackle flutter + quick dagger draw!
    dur = 0.34
    t = np.arange(int(SR * dur)) / SR
    f = 420 + 210 * np.sin(2 * np.pi * 19 * t) * np.exp(-t / 0.20) + 120 * np.exp(-t / 0.08)
    cackle = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.14) * 0.55
    cackle += 0.35 * np.sin(4 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.10)
    shing = ga.fft_bandpass(rng.standard_normal(len(t)), 3000, 9500) * np.exp(-t / 0.03) * 0.45
    ga.save_wav("sfx_goblin_wake.wav", ga.soft_clip(cackle + shing, 1.5), -1.8)

    # 2. Goblin steal: quick cloth YOINK + stolen coins slipping downward!
    dur = 0.38
    buf = np.zeros((int(SR * dur), 2))
    tt = np.arange(int(SR * 0.08)) / SR
    yoink = ga.fft_bandpass(rng.standard_normal(len(tt)), 700, 3200) * np.exp(-tt / 0.025)
    ga.mix_at(buf, yoink, 0.0, 0.7, -0.2)
    for i, f0 in enumerate([2637.0, 2093.0, 1568.0]):
        ct = np.arange(int(SR * 0.14)) / SR
        cl = np.sin(2 * np.pi * f0 * ct) * np.exp(-ct / 0.05) + 0.4 * np.sin(2 * np.pi * f0 * 2.2 * ct) * np.exp(-ct / 0.03)
        ga.mix_at(buf, cl, 0.05 + i * 0.055, 0.65, -0.3 + i * 0.3)
    ga.save_wav("sfx_goblin_steal.wav", buf, -1.5)

    # 3. Goblin die: startled squeak + bursting sack of gold coins!
    dur = 0.50
    buf = np.zeros((int(SR * dur), 2))
    qt = np.arange(int(SR * 0.14)) / SR
    sq = np.sin(2 * np.pi * np.cumsum(720 * np.exp(-qt / 0.06) + 220) / SR) * np.exp(-qt / 0.05)
    ga.mix_at(buf, ga.soft_clip(sq, 1.6), 0.0, 0.75, 0.0)
    for i, f0 in enumerate([1760.0, 2349.3, 2637.0, 3136.0, 3520.0]):
        ct = np.arange(int(SR * 0.18)) / SR
        cl = np.sin(2 * np.pi * f0 * ct) * np.exp(-ct / 0.08) + 0.35 * np.sin(2 * np.pi * f0 * 2.4 * ct) * np.exp(-ct / 0.04)
        ga.mix_at(buf, cl, 0.09 + i * 0.042, 0.55, -0.4 + i * 0.2)
    ga.save_wav("sfx_goblin_die.wav", buf, -1.2)

    # 4. Lore trace found: crisp aged parchment rustle + mysterious Dorian harp harmonic!
    dur = 0.88
    buf = np.zeros((int(SR * dur), 2))
    pt = np.arange(int(SR * 0.16)) / SR
    paper = ga.fft_bandpass(rng.standard_normal(len(pt)), 1600, 6800) * np.sin(np.pi * pt / 0.16) * 0.55
    ga.mix_at(buf, paper, 0.0, 0.7, -0.15)
    for i, nname in enumerate(["D5", "A5", "B5", "E6"]):
        ga.mix_at(buf, ga.synth_harp(ga.note_freq(nname), 0.62, 0.78, rng), 0.07 + i * 0.08, 0.55, -0.35 + i * 0.22)
    ga.save_wav("sfx_trace_found.wav", ga.stereo_reverb(buf, 0.34, 0.5), -1.5)

    # 5. Cutscene ambush: shattering vault crack + massive violet eclipse bass drop + eerie shimmer!
    dur = 2.4
    buf = np.zeros((int(SR * dur), 2))
    t = np.arange(int(SR * dur)) / SR
    crack = ga.fft_bandpass(rng.standard_normal(len(t)), 900, 9000) * np.exp(-t / 0.045) * 1.1
    sub = np.sin(2 * np.pi * np.cumsum(140 * np.exp(-t / 0.22) + 34) / SR) * np.exp(-t / 0.85) * 1.2
    rumble = ga.fft_bandpass(rng.standard_normal(len(t)), 45, 520) * np.exp(-t / 0.55) * 0.85
    # Eerie ghostly tritone shimmer (D5 + Ab5)
    ghost = (
        np.sin(2 * np.pi * ga.note_freq("D5") * t) * 0.22
        + np.sin(2 * np.pi * ga.note_freq("Ab5") * t) * 0.20
    ) * np.clip((t - 0.12) / 0.35, 0.0, 1.0) * np.exp(-t / 1.45)
    mix = ga.pan_stereo(ga.soft_clip(crack + sub + rumble, 1.9)) + np.stack([ghost, ghost * 0.85], axis=-1)
    ga.save_wav("sfx_cutscene_ambush.wav", ga.stereo_reverb(mix, 0.36, 0.65), -0.6)

    # 6. Cutscene heartbeat: deep muffled cinematic lub-dub
    dur = 0.90
    t = np.arange(int(SR * dur)) / SR
    b1 = np.sin(2 * np.pi * np.cumsum(72 * np.exp(-t / 0.04) + 36) / SR) * np.exp(-t / 0.075)
    t2 = np.maximum(0.0, t - 0.24)
    m2 = (t >= 0.24).astype(np.float64)
    b2 = m2 * np.sin(2 * np.pi * np.cumsum(62 * np.exp(-t2 / 0.04) + 32) / SR) * np.exp(-t2 / 0.09) * 0.78
    ga.save_wav("sfx_cutscene_heartbeat.wav", ga.pan_stereo(ga.soft_clip(b1 + b2, 1.5)), -1.0)

    # 7. Typewriter parchment tick (ultra subtle 18ms)
    dur = 0.020
    t = np.arange(int(SR * dur)) / SR
    tk = ga.fft_bandpass(rng.standard_normal(len(t)), 2400, 7500) * np.exp(-t / 0.003) * 0.4
    tk += np.sin(2 * np.pi * 1150 * t) * np.exp(-t / 0.005) * 0.35
    ga.save_wav("sfx_typewriter_tick.wav", tk, -9.0)

    # 8. Dramatic Cutscene BGM (cinematic 24s D Dorian/Phrygian tension loop)
    bpm = 84.0
    beat = 60.0 / bpm
    bars = 8
    loop_dur = bars * 4.0 * beat
    total_dur = loop_dur * 2.0 + 1.5
    buf = np.zeros((int(SR * total_dur), 2))
    prog = [
        ("D2", ["D3", "A3", "F4", "E4"]),
        ("C2", ["C3", "G3", "E4", "D4"]),
        ("Bb1", ["Bb2", "F3", "D4", "A3"]),
        ("A1", ["A2", "E3", "C#4", "E4"]),
        ("D2", ["D3", "A3", "F4", "A4"]),
        ("G2", ["G3", "B3", "D4", "G4"]),
        ("Bb1", ["Bb2", "F3", "D4", "F4"]),
        ("A1", ["A2", "E3", "A3", "E4"]),
    ]
    mel = [
        (0.0, 2.0, "A4"), (2.0, 1.0, "F4"), (3.0, 1.0, "E4"),
        (4.0, 3.0, "D4"),
        (8.0, 2.0, "F4"), (10.0, 1.0, "G4"), (11.0, 1.0, "A4"),
        (12.0, 3.0, "E4"),
        (16.0, 1.5, "A4"), (17.5, 0.5, "D5"), (18.0, 2.0, "F5"),
        (20.0, 1.5, "E5"), (21.5, 0.5, "D5"), (22.0, 2.0, "B4"),
        (24.0, 2.0, "A4"), (26.0, 2.0, "F4"),
        (28.0, 3.5, "E4"),
    ]
    drum = ga.synth_frame_drum(True)
    for cyc in range(2):
        bt = cyc * loop_dur
        for bi, (bass, arp) in enumerate(prog):
            tb = bt + bi * 4.0 * beat
            ga.mix_at(buf, ga.synth_cello(ga.note_freq(bass), 4.0 * beat + 0.2), tb, 0.36, -0.1)
            ga.mix_at(buf, ga.synth_cello(ga.note_freq(bass) * 1.5, 4.0 * beat + 0.2), tb, 0.14, 0.15)
            ga.mix_at(buf, drum, tb, 0.26, 0.0)
            ga.mix_at(buf, drum, tb + 2.5 * beat, 0.18, 0.0)
            for si, nn in enumerate(arp):
                ga.mix_at(buf, ga.synth_harp(ga.note_freq(nn), 1.6, 0.65, rng), tb + si * beat, 0.24, -0.35 + si * 0.23)
        for sb, db, nn in mel:
            ga.mix_at(buf, ga.synth_ocarina(ga.note_freq(nn), db * beat, 0.01), bt + sb * beat, 0.32, 0.05)

    wet = ga.stereo_reverb(buf, 0.36, 0.65)
    si = int(round(loop_dur * SR))
    ll = int(round(loop_dur * SR))
    loop = wet[si : si + ll]
    cf = int(0.015 * SR)
    ramp = np.linspace(0.0, 1.0, cf)[:, None]
    loop[:cf] = loop[:cf] * ramp + wet[si - cf : si] * (1.0 - ramp)
    ga.save_wav("bgm_cutscene.wav", loop, -3.0)
    print("Generated 8 new Goblin, Lore Trace & Cutscene audio files!")


if __name__ == "__main__":
    generate_extras()
