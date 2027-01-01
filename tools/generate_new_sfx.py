#!/usr/bin/env python3
"""Generate 6 crisp, crunchy SFX WAV files for the new Flag Quiver, Special
Goblin mechanics (Burrow Escape, Greed Bribe Horn, Relic Pilfer), Merchant's
Anvil +1 forging, and Black Market Legendary acquisition."""

import math
import os
import wave
import numpy as np

SR = 44100
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)


def save_wav(name, samples):
    samples = np.clip(samples, -1.0, 1.0)
    pcm = (samples * 32767.0).astype(np.int16)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def make_flag_empty():
    # Hollow wooden quiver knock (two short muted woody taps)
    dur = 0.22
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    sig = np.zeros_like(t)
    for start, f0 in [(0.0, 290.0), (0.085, 220.0)]:
        m = np.maximum(0.0, t - start)
        env = np.where(t >= start, np.exp(-m * 42.0), 0.0)
        tone = np.sin(2 * np.pi * (f0 - 60 * m) * m) * 0.7 + np.sin(2 * np.pi * f0 * 2.1 * m) * 0.25
        sig += tone * env
    return sig * 0.8


def make_relic_pilfer():
    # Sharp sneaky yoink + metallic clink!
    dur = 0.42
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    freq = 640.0 * np.exp(-t * 3.5) + 180.0 * np.sin(2 * np.pi * 16 * t)
    phase = np.cumsum(2 * np.pi * freq / SR)
    yoink = np.sin(phase) * np.exp(-t * 8.0) * 0.55
    # High metallic grab clink at 0.14s
    m = np.maximum(0.0, t - 0.14)
    env2 = np.where(t >= 0.14, np.exp(-m * 16.0), 0.0)
    clink = (np.sin(2 * np.pi * 1760 * m) + 0.6 * np.sin(2 * np.pi * 2349 * m)) * env2 * 0.35
    return (yoink + clink) * 0.85


def make_goblin_burrow():
    # Maniacal cackle sweep + crumbling underground tunnel collapse rumble!
    rng = np.random.default_rng(7)
    dur = 0.72
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # 3 rapid mocking cackle chirps
    cackle = np.zeros_like(t)
    for i, st in enumerate([0.0, 0.10, 0.20]):
        m = np.maximum(0.0, t - st)
        env = np.where((t >= st) & (t < st + 0.09), np.exp(-m * 28.0), 0.0)
        f = 540.0 + i * 75.0 + 180.0 * np.sin(2 * np.pi * 28.0 * m)
        cackle += np.tanh(np.sin(np.cumsum(2 * np.pi * f / SR)) * 1.8) * env * 0.35
    # Deep dirt collapse rumble starting at 0.22s
    m2 = np.maximum(0.0, t - 0.20)
    rumble_env = np.where(t >= 0.20, np.exp(-m2 * 4.5) * np.minimum(1.0, m2 * 25.0), 0.0)
    noise = rng.normal(0.0, 1.0, len(t))
    # Simple lowpass moving average for chunky earth rumble
    kernel = np.ones(28) / 28.0
    low_noise = np.convolve(noise, kernel, mode="same")
    sub = np.sin(2 * np.pi * (95.0 - 45.0 * m2) * m2)
    collapse = (low_noise * 1.6 + sub * 0.6) * rumble_env * 0.65
    return np.tanh((cackle + collapse) * 1.15) * 0.88


def make_goblin_bribe():
    # Brass greed-horn blast + sparkling coin scatter!
    dur = 0.62
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Sawtooth-like medieval brass horn (D4 -> A4 -> G4!)
    f_horn = np.where(t < 0.14, 293.66, np.where(t < 0.34, 440.0, 392.0))
    ph = np.cumsum(2 * np.pi * f_horn / SR)
    horn = (np.sin(ph) + 0.55 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + 0.2 * np.sin(4 * ph))
    horn_env = np.minimum(1.0, t * 28.0) * np.exp(-np.maximum(0.0, t - 0.22) * 5.2)
    sig = horn * horn_env * 0.36
    # Sparkling coins tossed into the dungeon!
    for i, (st, freq) in enumerate([(0.18, 2217.0), (0.24, 2637.0), (0.31, 3136.0), (0.39, 2793.0)]):
        m = np.maximum(0.0, t - st)
        env = np.where(t >= st, np.exp(-m * 22.0), 0.0)
        sig += (np.sin(2 * np.pi * freq * m) + 0.5 * np.sin(2 * np.pi * freq * 1.49 * m)) * env * 0.22
    return np.tanh(sig * 1.2) * 0.85


def make_anvil_forge():
    # Satisfying medieval blacksmith hammer-on-anvil CLANG + shimmering gold ring!
    rng = np.random.default_rng(12)
    dur = 0.82
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Sharp metallic impact transient
    hit = rng.normal(0.0, 1.0, len(t)) * np.exp(-t * 95.0) * 0.55
    # Inharmonic anvil bell partials + triumphant fifth!
    partials = [
        (880.0, 0.42, 4.5),
        (1318.5, 0.34, 5.2),
        (2145.0, 0.26, 7.5),
        (3120.0, 0.18, 10.5),
        (4280.0, 0.12, 14.0),
    ]
    ring = np.zeros_like(t)
    for freq, amp, dec in partials:
        ring += np.sin(2 * np.pi * freq * t) * np.exp(-t * dec) * amp
    # Second golden shimmer ping at 0.16s
    m = np.maximum(0.0, t - 0.16)
    shimmer = np.where(t >= 0.16, np.exp(-m * 6.0), 0.0) * (
        np.sin(2 * np.pi * 1760.0 * m) * 0.20 + np.sin(2 * np.pi * 2637.0 * m) * 0.15
    )
    return np.tanh((hit + ring + shimmer) * 1.1) * 0.88


def make_legendary_buy():
    # Majestic Zelda-inspired Lydian/Major arpeggio chord fanfare!
    dur = 0.95
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    notes = [(0.00, 293.66), (0.09, 440.0), (0.18, 554.37), (0.27, 659.25), (0.36, 880.0)]
    sig = np.zeros_like(t)
    for st, freq in notes:
        m = np.maximum(0.0, t - st)
        env = np.where(t >= st, np.minimum(1.0, m * 55.0) * np.exp(-m * 3.2), 0.0)
        tone = (
            np.sin(2 * np.pi * freq * m) * 0.60
            + np.sin(2 * np.pi * freq * 2.0 * m) * 0.25
            + np.sin(2 * np.pi * freq * 3.0 * m) * 0.10
        )
        sig += tone * env * 0.28
    return np.tanh(sig * 1.15) * 0.88


def main():
    sfx = {
        "sfx_flag_empty.wav": make_flag_empty(),
        "sfx_relic_pilfer.wav": make_relic_pilfer(),
        "sfx_goblin_burrow.wav": make_goblin_burrow(),
        "sfx_goblin_bribe.wav": make_goblin_bribe(),
        "sfx_anvil_forge.wav": make_anvil_forge(),
        "sfx_legendary_buy.wav": make_legendary_buy(),
    }
    for name, samples in sfx.items():
        save_wav(name, samples)
    print(f"Generated {len(sfx)} new SFX files in {OUT_DIR}")


if __name__ == "__main__":
    main()
