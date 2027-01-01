#!/usr/bin/env python3
"""Generates crunchy signature SFX for each new Slime variant's ability."""

import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import generate_audio as ga

SR = ga.SR


def generate_slime_sfx() -> None:
    rng = np.random.default_rng(606)

    # 1. Frost freeze: crystalline ice chime + crisp crackle
    dur = 0.42
    buf = np.zeros((int(SR * dur), 2))
    t = np.arange(int(SR * dur)) / SR
    crackle = ga.fft_bandpass(rng.standard_normal(len(t)), 3200, 11000) * np.exp(-t / 0.06) * 0.6
    ga.mix_at(buf, crackle, 0.0, 0.85, 0.0)
    for i, f0 in enumerate([2093.0, 2793.8, 3520.0, 4186.0]):
        ct = np.arange(int(SR * 0.24)) / SR
        ch = np.sin(2 * np.pi * f0 * ct) * np.exp(-ct / 0.09) + 0.35 * np.sin(2 * np.pi * f0 * 1.5 * ct) * np.exp(-ct / 0.05)
        ga.mix_at(buf, ch, i * 0.032, 0.45, -0.35 + i * 0.23)
    ga.save_wav("sfx_frost_freeze.wav", ga.stereo_reverb(buf, 0.25, 0.35), -1.5)

    # 2. Cinder burn blast: volcanic whoosh + sizzling fire crackle
    dur = 0.48
    t = np.arange(int(SR * dur)) / SR
    boom = np.sin(2 * np.pi * np.cumsum(155 * np.exp(-t / 0.06) + 45) / SR) * np.exp(-t / 0.16) * 1.0
    sizzle = ga.fft_bandpass(rng.standard_normal(len(t)), 1400, 8200) * np.exp(-t / 0.18) * 0.75
    ga.save_wav("sfx_cinder_burst.wav", ga.pan_stereo(ga.soft_clip(boom + sizzle, 1.8)), -1.0)

    # 3. Venom spore puff: toxic bubbling hiss
    dur = 0.36
    t = np.arange(int(SR * dur)) / SR
    hiss = ga.fft_bandpass(rng.standard_normal(len(t)), 1100, 5200) * np.sin(np.pi * t / dur) * 0.55
    bub = np.sin(2 * np.pi * np.cumsum(320 + 180 * np.sin(2 * np.pi * 22 * t)) / SR) * np.exp(-t / 0.14) * 0.45
    ga.save_wav("sfx_venom_spore.wav", ga.soft_clip(hiss + bub, 1.4), -2.0)

    # 4. Bone visor crack: heavy iron helm clang + dry bone shatter!
    dur = 0.38
    buf = np.zeros((int(SR * dur), 2))
    t = np.arange(int(SR * dur)) / SR
    clang = (
        np.sin(2 * np.pi * 610 * t) * np.exp(-t / 0.12) * 0.65
        + np.sin(2 * np.pi * 1140 * t) * np.exp(-t / 0.08) * 0.55
        + ga.fft_bandpass(rng.standard_normal(len(t)), 1800, 8500) * np.exp(-t / 0.018) * 0.8
    )
    ga.mix_at(buf, ga.soft_clip(clang, 1.7), 0.0, 0.9, 0.0)
    # Dry bone clatter ticks
    for i, (st, f0) in enumerate([(0.055, 880), (0.095, 1120), (0.14, 740)]):
        bt = np.arange(int(SR * 0.045)) / SR
        bk = np.sin(2 * np.pi * f0 * bt) * np.exp(-bt / 0.012) * 0.7
        ga.mix_at(buf, bk, st, 0.75, -0.3 + i * 0.3)
    ga.save_wav("sfx_bone_crack.wav", buf, -1.2)

    # 5. Gilded Mimic flee: rapid scampering coins vanishing downward
    dur = 0.45
    buf = np.zeros((int(SR * dur), 2))
    for i, f0 in enumerate([2637, 2349, 1976, 1568, 1175]):
        ct = np.arange(int(SR * 0.10)) / SR
        c = np.sin(2 * np.pi * f0 * ct) * np.exp(-ct / 0.04)
        ga.mix_at(buf, c, i * 0.055, 0.65, -0.4 + i * 0.2)
    ga.save_wav("sfx_mimic_flee.wav", buf, -1.8)
    print("Generated 5 new Slime variant ability SFX!")


if __name__ == "__main__":
    generate_slime_sfx()
