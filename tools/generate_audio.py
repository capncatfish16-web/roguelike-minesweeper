#!/usr/bin/env python3
"""Procedural audio synthesizer for Delvesweeper.

Generates:
- Zelda-inspired modal BGM loops (D Dorian dungeon theme + G Major/Mixolydian
  cozy merchant waltz) using Karplus-Strong harp/lute, breathy wooden ocarina,
  bowed cello, frame drum, and seamless loop-wrapped stereo cavern reverb.
- Crunchy, layered, Balatro-inspired tactile SFX (stone clicks, rupee coins,
  slime squelches, iron tumbler locks, wooden dice rerolls, Joker pops, etc.).
"""

import os
import wave
import numpy as np

SR = 44100
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)


# --- Utilities ---------------------------------------------------------------

NOTE_SEMITONES = {
    "C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4,
    "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9,
    "A#": 10, "Bb": 10, "B": 11,
}


def note_freq(name: str) -> float:
    if len(name) >= 3 and name[1] in "#b":
        pitch, octave = name[:2], int(name[2:])
    else:
        pitch, octave = name[0], int(name[1:])
    midi = (octave + 1) * 12 + NOTE_SEMITONES[pitch]
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def save_wav(filename: str, stereo: np.ndarray, peak_db: float = -1.0) -> None:
    if stereo.ndim == 1:
        stereo = np.stack([stereo, stereo], axis=-1)
    peak = float(np.max(np.abs(stereo)))
    if peak > 1e-6:
        target = 10.0 ** (peak_db / 20.0)
        stereo = stereo * (target / peak)
    stereo = np.clip(stereo, -1.0, 1.0)
    pcm = (stereo * 32767.0).astype(np.int16)
    path = os.path.join(OUT_DIR, filename)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def one_pole_lp(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    alpha = 1.0 - np.exp(-2.0 * np.pi * cutoff_hz / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += alpha * (x[i] - acc)
        y[i] = acc
    return y


def fft_bandpass(x: np.ndarray, lo_hz: float, hi_hz: float) -> np.ndarray:
    n = len(x)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec = np.fft.rfft(x)
    mask = np.ones_like(freqs)
    if lo_hz > 0:
        mask *= 1.0 / np.sqrt(1.0 + (lo_hz / np.maximum(freqs, 1e-3)) ** 4)
    if hi_hz < SR * 0.5:
        mask *= 1.0 / np.sqrt(1.0 + (freqs / hi_hz) ** 4)
    return np.fft.irfft(spec * mask, n=n)


def soft_clip(x: np.ndarray, drive: float = 1.4) -> np.ndarray:
    return np.tanh(x * drive) / np.tanh(drive)


def pan_stereo(mono: np.ndarray, pan: float = 0.0) -> np.ndarray:
    angle = (pan + 1.0) * 0.25 * np.pi
    return np.stack([mono * np.cos(angle), mono * np.sin(angle)], axis=-1)


def mix_at(buf: np.ndarray, sig: np.ndarray, start_sec: float, gain: float = 1.0, pan: float = 0.0) -> None:
    s = int(round(start_sec * SR))
    if s < 0 or s >= len(buf):
        return
    st = pan_stereo(sig, pan) if sig.ndim == 1 else sig
    end = min(len(buf), s + len(st))
    buf[s:end] += st[: end - s] * gain


def stereo_reverb(stereo: np.ndarray, wet: float = 0.26, decay: float = 0.52) -> np.ndarray:
    """Lush multi-tap cavern reverb (fast vectorized FFT convolution)."""
    ir_len = int(SR * 1.45)
    rng = np.random.default_rng(77)
    t = np.arange(ir_len) / SR
    ir = np.zeros((ir_len, 2), dtype=np.float64)
    # Early stone-wall reflections
    taps = [
        (0.017, 0.45, -0.5), (0.029, 0.38, 0.55), (0.043, 0.32, -0.35),
        (0.061, 0.28, 0.4), (0.083, 0.22, -0.25), (0.113, 0.18, 0.3),
    ]
    for dt, amp, p in taps:
        idx = int(dt * SR)
        if idx < ir_len:
            ir[idx, 0] += amp * np.cos((p + 1) * 0.25 * np.pi)
            ir[idx, 1] += amp * np.sin((p + 1) * 0.25 * np.pi)
    # Diffused warm tail
    env = np.exp(-t / (0.28 + decay * 0.45)) * (1.0 - np.exp(-t / 0.025))
    for ch in range(2):
        tail = rng.standard_normal(ir_len) * env * 0.14
        tail = fft_bandpass(tail, 160.0, 3800.0)
        ir[:, ch] += tail
    n_fft = 1 << int(np.ceil(np.log2(len(stereo) + ir_len)))
    out = np.zeros_like(stereo)
    for ch in range(2):
        conv = np.fft.irfft(
            np.fft.rfft(stereo[:, ch], n_fft) * np.fft.rfft(ir[:, ch], n_fft),
            n_fft,
        )[: len(stereo)]
        out[:, ch] = stereo[:, ch] * (1.0 - wet * 0.35) + conv * wet
    return out


# --- Instrument Synthesizers -------------------------------------------------

def synth_harp(freq: float, dur: float, bright: float = 0.72, rng: np.random.Generator = None) -> np.ndarray:
    """Karplus-Strong plucked Celtic harp / lute string."""
    if rng is None:
        rng = np.random.default_rng(int(freq * 100))
    n = int(SR * dur)
    delay = max(2, int(round(SR / freq)))
    # Plucked excitation with warm low-passed noise burst
    buf = rng.standard_normal(delay)
    buf -= np.mean(buf)
    # Smooth initial pluck according to brightness
    for _ in range(max(1, int((1.0 - bright) * 6))):
        buf = 0.5 * (buf + np.roll(buf, 1))
    out = np.zeros(n, dtype=np.float64)
    damp = 0.9962 if freq < 450 else 0.9948
    ring = buf.copy()
    idx = 0
    for i in range(n):
        nxt = (idx + 1) % delay
        val = ring[idx]
        out[i] = val
        ring[idx] = damp * (0.52 * val + 0.48 * ring[nxt])
        idx = nxt
    t = np.arange(n) / SR
    fade_out = np.minimum(1.0, (dur - t) / 0.04)
    return out * np.clip(fade_out, 0.0, 1.0)


def synth_ocarina(freq: float, dur: float, vibrato: float = 0.009) -> np.ndarray:
    """Breathy wooden Zelda-style ocarina / transverse flute."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    rng = np.random.default_rng(int(freq * 17))
    vib_env = np.clip((t - 0.14) / 0.22, 0.0, 1.0)
    inst_freq = freq * (1.0 + vibrato * vib_env * np.sin(2.0 * np.pi * 5.3 * t))
    phase = 2.0 * np.pi * np.cumsum(inst_freq) / SR
    # Warm hollow woodwind harmonic balance
    tone = (
        1.00 * np.sin(phase)
        + 0.20 * np.sin(2.0 * phase + 0.3)
        + 0.06 * np.sin(3.0 * phase)
        + 0.02 * np.sin(4.0 * phase)
    )
    # Breath chiff on note attack
    noise = fft_bandpass(rng.standard_normal(n), max(600.0, freq * 1.4), min(6500.0, freq * 5.0))
    chiff_env = np.exp(-t / 0.045) * 0.22 + 0.028
    # Smooth expressive envelope
    atk = np.clip(t / 0.038, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.075, 0.0, 1.0)
    env = atk * rel * (0.85 + 0.15 * np.sin(np.minimum(t / max(dur, 0.1), 1.0) * np.pi))
    return (tone + noise * chiff_env) * env


def synth_cello(freq: float, dur: float) -> np.ndarray:
    """Warm bowed contrabass / cello drone."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    vib = 1.0 + 0.0035 * np.clip((t - 0.2) / 0.3, 0.0, 1.0) * np.sin(2.0 * np.pi * 4.5 * t)
    phase = 2.0 * np.pi * np.cumsum(freq * vib) / SR
    # Rich low harmonics without harsh buzz
    sig = (
        0.90 * np.sin(phase)
        + 0.45 * np.sin(2.0 * phase)
        + 0.22 * np.sin(3.0 * phase)
        + 0.10 * np.sin(4.0 * phase)
        + 0.05 * np.sin(5.0 * phase)
    )
    atk = np.clip(t / 0.12, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.16, 0.0, 1.0)
    return sig * atk * rel


def synth_pizzicato(freq: float, dur: float) -> np.ndarray:
    """Bouncy plucked upright/pizzicato bass for the tavern shop."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    pitch = freq * (1.0 + 0.04 * np.exp(-t / 0.02))
    phase = 2.0 * np.pi * np.cumsum(pitch) / SR
    sig = 1.0 * np.sin(phase) + 0.38 * np.sin(2.0 * phase) * np.exp(-t / 0.18) + 0.12 * np.sin(3.0 * phase) * np.exp(-t / 0.08)
    env = np.clip(t / 0.006, 0.0, 1.0) * np.exp(-t / 0.28)
    return sig * env


def synth_frame_drum(accent: bool = True) -> np.ndarray:
    """Medieval bodhran / hand drum."""
    dur = 0.24
    n = int(SR * dur)
    t = np.arange(n) / SR
    rng = np.random.default_rng(11 if accent else 19)
    f0 = 112.0 if accent else 148.0
    f_end = 62.0 if accent else 86.0
    freq = f_end + (f0 - f_end) * np.exp(-t / 0.045)
    body = np.sin(2.0 * np.pi * np.cumsum(freq) / SR) * np.exp(-t / 0.11)
    skin = fft_bandpass(rng.standard_normal(n), 250.0, 1400.0) * np.exp(-t / 0.022) * 0.35
    return (body + skin) * (0.9 if accent else 0.55)


def synth_tambourine(soft: bool = True) -> np.ndarray:
    dur = 0.11
    n = int(SR * dur)
    t = np.arange(n) / SR
    rng = np.random.default_rng(31)
    sh = fft_bandpass(rng.standard_normal(n), 4800.0, 11500.0) * np.exp(-t / 0.032)
    return sh * (0.28 if soft else 0.45)


# --- BGM 1: Zelda-Inspired D Dorian Dungeon Theme ----------------------------

def generate_bgm_dungeon() -> None:
    bpm = 104.0
    beat = 60.0 / bpm
    bars = 16
    loop_dur = bars * 4.0 * beat
    # Render 2 full cycles and slice the 2nd so reverb tails wrap seamlessly!
    total_dur = loop_dur * 2.0 + 1.5
    buf = np.zeros((int(SR * total_dur), 2), dtype=np.float64)
    rng = np.random.default_rng(2026)

    chords = [
        # Bars 1-4: Mysterious D Dorian exploration (Dm9 -> G6/D -> Cadd9 -> Am7)
        ("D2", ["D3", "A3", "E4", "F4", "A4", "F4", "E4", "A3"]),
        ("D2", ["D3", "G3", "B3", "D4", "G4", "D4", "B3", "G3"]),
        ("C2", ["C3", "G3", "D4", "E4", "G4", "E4", "D4", "G3"]),
        ("A1", ["A2", "E3", "G3", "C4", "E4", "C4", "G3", "E3"]),
        # Bars 5-8: Heroic Dorian rise (Dm9 -> G6 -> Fmaj7 -> A7sus4)
        ("D2", ["D3", "A3", "F4", "A4", "D5", "A4", "F4", "A3"]),
        ("G2", ["G3", "B3", "D4", "E4", "G4", "E4", "D4", "B3"]),
        ("F2", ["F3", "C4", "E4", "A4", "C5", "A4", "E4", "C4"]),
        ("A1", ["A2", "E3", "A3", "D4", "E4", "C#4", "A3", "E3"]),
        # Bars 9-12: Ancient temple wonder (Fmaj7 -> G6 -> Am7 -> Dm9)
        ("F2", ["F3", "C4", "A4", "C5", "A4", "E4", "C4", "A3"]),
        ("G2", ["G3", "D4", "B4", "D5", "B4", "G4", "D4", "B3"]),
        ("A2", ["A3", "E4", "G4", "C5", "G4", "E4", "C4", "E3"]),
        ("D2", ["D3", "A3", "E4", "F4", "A4", "F4", "E4", "A3"]),
        # Bars 13-16: Adventurous refrain & turnaround
        ("F2", ["F3", "C4", "E4", "A4", "F4", "C4", "A3", "C4"]),
        ("G2", ["G3", "D4", "G4", "B4", "G4", "D4", "B3", "D4"]),
        ("C2", ["C3", "G3", "E4", "G4", "A3", "E4", "C4", "E3"]),
        ("D2", ["D3", "A3", "D4", "E4", "F4", "A4", "E4", "A3"]),
    ]

    # Zelda-style D Dorian ocarina melody: (start_beat, dur_beats, note)
    melody = [
        # Bars 1-4 (haunting 5th leap + signature B natural Dorian lift!)
        (0.0, 1.5, "A4"), (1.5, 0.5, "D5"), (2.0, 1.0, "F5"), (3.0, 1.0, "E5"),
        (4.0, 1.5, "D5"), (5.5, 0.5, "B4"), (6.0, 2.0, "G4"),
        (8.0, 1.0, "E5"), (9.0, 0.5, "D5"), (9.5, 0.5, "C5"), (10.0, 1.5, "D5"), (11.5, 0.5, "C5"),
        (12.0, 2.5, "A4"), (15.0, 1.0, "G4"),
        # Bars 5-8 (soaring heroic phrase)
        (16.0, 1.5, "A4"), (17.5, 0.5, "D5"), (18.0, 1.0, "F5"), (19.0, 1.0, "G5"),
        (20.0, 1.5, "E5"), (21.5, 0.5, "D5"), (22.0, 2.0, "B4"),
        (24.0, 1.5, "C5"), (25.5, 0.5, "D5"), (26.0, 1.0, "E5"), (27.0, 1.0, "C5"),
        (28.0, 2.0, "D5"), (30.0, 1.5, "E5"),
        # Bars 9-12 (mystical high-register answer)
        (32.0, 1.5, "F5"), (33.5, 0.5, "E5"), (34.0, 1.0, "C5"), (35.0, 1.0, "A4"),
        (36.0, 1.5, "B4"), (37.5, 0.5, "D5"), (38.0, 2.0, "G5"),
        (40.0, 1.0, "E5"), (41.0, 1.0, "D5"), (42.0, 1.0, "C5"), (43.0, 1.0, "E5"),
        (44.0, 3.0, "D5"),
        # Bars 13-16 (warm resolution back to loop)
        (48.0, 1.5, "A4"), (49.5, 0.5, "C5"), (50.0, 1.0, "E5"), (51.0, 1.0, "F5"),
        (52.0, 1.5, "D5"), (53.5, 0.5, "B4"), (54.0, 1.0, "G4"), (55.0, 1.0, "B4"),
        (56.0, 1.5, "C5"), (57.5, 0.5, "B4"), (58.0, 1.0, "A4"), (59.0, 1.0, "G4"),
        (60.0, 3.5, "D5"),
    ]

    # Plucked lute counter-melody during bars 5-16
    lute_notes = [
        (18.0, "A3"), (19.0, "D4"), (22.0, "D4"), (23.0, "G4"),
        (26.0, "A3"), (27.0, "C4"), (30.0, "A3"), (31.0, "E4"),
        (34.0, "F4"), (35.0, "A4"), (38.0, "D4"), (39.0, "B4"),
        (42.0, "G4"), (43.0, "E4"), (46.0, "F4"), (47.0, "E4"),
        (50.0, "C4"), (51.0, "A4"), (54.0, "B4"), (55.0, "D4"),
        (58.0, "E4"), (59.0, "C4"), (62.0, "A4"), (63.0, "F4"),
    ]

    drum_hi = synth_frame_drum(True)
    drum_lo = synth_frame_drum(False)
    tamb = synth_tambourine(True)

    for cycle in range(2):
        base_t = cycle * loop_dur
        # Chords: harp arpeggios, cello drone, gentle hand drum
        for bar_i, (bass_note, arp) in enumerate(chords):
            t_bar = base_t + bar_i * 4.0 * beat
            # Bowed cello root + soft fifth
            mix_at(buf, synth_cello(note_freq(bass_note), 4.0 * beat + 0.12), t_bar, 0.23, -0.15)
            mix_at(buf, synth_cello(note_freq(bass_note) * 1.5, 4.0 * beat + 0.12), t_bar, 0.09, 0.18)
            # Rolling 8th-note Celtic harp arpeggio
            for step, nname in enumerate(arp):
                t_step = t_bar + step * 0.5 * beat
                pan = -0.45 + 0.9 * (step / 7.0)
                mix_at(buf, synth_harp(note_freq(nname), 1.35, 0.68, rng), t_step, 0.26, pan)
            # Soft adventuring percussion pulse
            mix_at(buf, drum_hi, t_bar, 0.20, -0.05)
            mix_at(buf, tamb, t_bar + 1.0 * beat, 0.10, 0.35)
            mix_at(buf, drum_lo, t_bar + 2.0 * beat, 0.15, 0.05)
            mix_at(buf, drum_lo, t_bar + 2.5 * beat, 0.13, -0.05)
            mix_at(buf, tamb, t_bar + 3.0 * beat, 0.11, 0.35)

        # Ocarina lead
        for sb, db, nname in melody:
            mix_at(buf, synth_ocarina(note_freq(nname), db * beat, 0.0085), base_t + sb * beat, 0.34, 0.08)

        # Lute counter-voice
        for sb, nname in lute_notes:
            mix_at(buf, synth_harp(note_freq(nname), 0.85, 0.88, rng), base_t + sb * beat, 0.22, -0.32)

    wet = stereo_reverb(buf, wet=0.28, decay=0.55)
    start_i = int(round(loop_dur * SR))
    loop_len = int(round(loop_dur * SR))
    loop = wet[start_i : start_i + loop_len]
    # Micro crossfade (12ms) at edges for absolute zero-click loop
    cf = int(0.012 * SR)
    ramp = np.linspace(0.0, 1.0, cf)[:, None]
    loop[:cf] = loop[:cf] * ramp + wet[start_i - cf : start_i] * (1.0 - ramp)
    save_wav("bgm_dungeon.wav", loop, peak_db=-3.0)


# --- BGM 2: Cozy Zelda Tavern / Peddler Shop Waltz ---------------------------

def generate_bgm_shop() -> None:
    bpm = 132.0
    beat = 60.0 / bpm
    bars = 16
    loop_dur = bars * 3.0 * beat  # 3/4 jaunty medieval waltz!
    total_dur = loop_dur * 2.0 + 1.4
    buf = np.zeros((int(SR * total_dur), 2), dtype=np.float64)
    rng = np.random.default_rng(3030)

    waltz_chords = [
        ("G2", ["G3", "B3", "D4"]), ("D2", ["F#3", "A3", "D4"]),
        ("E2", ["G3", "B3", "E4"]), ("C2", ["G3", "C4", "E4"]),
        ("G2", ["G3", "B3", "D4"]), ("C2", ["G3", "C4", "E4"]),
        ("A2", ["A3", "C4", "E4"]), ("D2", ["F#3", "A3", "C4"]),
        ("E2", ["G3", "B3", "E4"]), ("B2", ["F#3", "B3", "D4"]),
        ("C2", ["G3", "C4", "E4"]), ("G2", ["G3", "B3", "D4"]),
        ("A2", ["A3", "C4", "E4"]), ("D2", ["F#3", "A3", "D4"]),
        ("G2", ["G3", "B3", "D4"]), ("D2", ["A3", "C4", "F#4"]),
    ]

    melody = [
        # Bars 1-8 (cheerful village/shop bounce)
        (0.0, 1.0, "D5"), (1.0, 1.0, "B4"), (2.0, 1.0, "G4"),
        (3.0, 1.5, "A4"), (4.5, 0.5, "B4"), (5.0, 1.0, "A4"),
        (6.0, 1.0, "G4"), (7.0, 1.0, "B4"), (8.0, 1.0, "E5"),
        (9.0, 2.0, "D5"), (11.0, 1.0, "C5"),
        (12.0, 1.0, "B4"), (13.0, 1.0, "D5"), (14.0, 1.0, "G5"),
        (15.0, 1.5, "E5"), (16.5, 0.5, "D5"), (17.0, 1.0, "C5"),
        (18.0, 1.0, "B4"), (19.0, 1.0, "C5"), (20.0, 1.0, "A4"),
        (21.0, 2.5, "D5"),
        # Bars 9-16 (playful variation)
        (24.0, 1.0, "E5"), (25.0, 1.0, "G5"), (26.0, 1.0, "E5"),
        (27.0, 1.5, "D5"), (28.5, 0.5, "B4"), (29.0, 1.0, "D5"),
        (30.0, 1.0, "C5"), (31.0, 1.0, "E5"), (32.0, 1.0, "C5"),
        (33.0, 2.0, "B4"), (35.0, 1.0, "G4"),
        (36.0, 1.0, "A4"), (37.0, 1.0, "B4"), (38.0, 1.0, "C5"),
        (39.0, 1.0, "D5"), (40.0, 1.0, "E5"), (41.0, 1.0, "F#5"),
        (42.0, 2.0, "G5"), (44.0, 1.0, "D5"),
        (45.0, 2.0, "A4"), (47.0, 1.0, "C5"),
    ]

    tamb = synth_tambourine(False)
    for cycle in range(2):
        base_t = cycle * loop_dur
        for bar_i, (bass, triad) in enumerate(waltz_chords):
            t_bar = base_t + bar_i * 3.0 * beat
            # Oom (pizzicato bass on beat 1)
            mix_at(buf, synth_pizzicato(note_freq(bass), 0.75), t_bar, 0.42, -0.1)
            # Pah-pah (lute strums on beats 2 & 3)
            for b_off, g in [(1.0, 0.24), (2.0, 0.19)]:
                for k, nname in enumerate(triad):
                    mix_at(buf, synth_harp(note_freq(nname), 0.65, 0.84, rng),
                           t_bar + b_off * beat + k * 0.014, g, -0.3 + k * 0.3)
            # Light harp sparkle on beat 1 every 2 bars
            if bar_i % 2 == 0:
                mix_at(buf, synth_harp(note_freq(triad[2]) * 2.0, 1.0, 0.78, rng), t_bar, 0.14, 0.4)
            mix_at(buf, tamb, t_bar + 1.0 * beat, 0.09, 0.35)
            mix_at(buf, tamb, t_bar + 2.0 * beat, 0.07, -0.35)

        for sb, db, nname in melody:
            mix_at(buf, synth_ocarina(note_freq(nname), db * beat * 0.92, 0.006),
                   base_t + sb * beat, 0.32, 0.05)

    wet = stereo_reverb(buf, wet=0.20, decay=0.35)
    start_i = int(round(loop_dur * SR))
    loop_len = int(round(loop_dur * SR))
    loop = wet[start_i : start_i + loop_len]
    cf = int(0.012 * SR)
    ramp = np.linspace(0.0, 1.0, cf)[:, None]
    loop[:cf] = loop[:cf] * ramp + wet[start_i - cf : start_i] * (1.0 - ramp)
    save_wav("bgm_shop.wav", loop, peak_db=-3.2)


# --- Crunchy, Tactile, Unique SFX --------------------------------------------

def generate_sfx() -> None:
    rng = np.random.default_rng(42)

    # 1. Tile reveal: crisp slate/domino click + warm wooden-stone ping (loves pitch-shifting!)
    dur = 0.095
    t = np.arange(int(SR * dur)) / SR
    click = fft_bandpass(rng.standard_normal(len(t)), 1400, 6200) * np.exp(-t / 0.007) * 0.85
    body = (
        np.sin(2 * np.pi * (587.33 * (1 + 0.12 * np.exp(-t / 0.006))) * t) * np.exp(-t / 0.026) * 0.65
        + np.sin(2 * np.pi * 1174.66 * t) * np.exp(-t / 0.016) * 0.32
        + np.sin(2 * np.pi * 1760.0 * t) * np.exp(-t / 0.010) * 0.18
    )
    save_wav("sfx_tile_reveal.wav", soft_clip(click + body, 1.5), -1.5)

    # 2. Cascade pop: crystalline wooden marimba plock (played in rapid ascending runs!)
    dur = 0.12
    t = np.arange(int(SR * dur)) / SR
    f = note_freq("D5")
    pop = (
        np.sin(2 * np.pi * (f * (1 + 0.18 * np.exp(-t / 0.005))) * t) * np.exp(-t / 0.038)
        + 0.35 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t / 0.020)
        + 0.15 * np.sin(2 * np.pi * f * 3.98 * t) * np.exp(-t / 0.012)
        + fft_bandpass(rng.standard_normal(len(t)), 2200, 7500) * np.exp(-t / 0.004) * 0.4
    )
    save_wav("sfx_cascade_pop.wav", soft_clip(pop, 1.3), -2.0)

    # 3. Flag place: cloth snap + forged iron pennant pin clink!
    dur = 0.14
    t = np.arange(int(SR * dur)) / SR
    snap = fft_bandpass(rng.standard_normal(len(t)), 900, 4800) * np.exp(-t / 0.010) * 0.7
    clink = (
        np.sin(2 * np.pi * 1046.5 * t) * np.exp(-t / 0.045) * 0.5
        + np.sin(2 * np.pi * 2349.3 * t) * np.exp(-t / 0.032) * 0.45
        + np.sin(2 * np.pi * 3520.0 * t) * np.exp(-t / 0.020) * 0.25
    )
    save_wav("sfx_flag_place.wav", soft_clip(snap + clink, 1.4), -2.0)

    # 4. Flag remove: crisp damped wooden pluck-down
    dur = 0.10
    t = np.arange(int(SR * dur)) / SR
    f = 420.0 * np.exp(-t / 0.045) + 190.0
    rem = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.030) * 0.75
    rem += fft_bandpass(rng.standard_normal(len(t)), 600, 2600) * np.exp(-t / 0.008) * 0.45
    save_wav("sfx_flag_remove.wav", soft_clip(rem, 1.3), -2.5)

    # 5. Coin: Zelda-rupee / Balatro-gold metallic shimmer double-ping!
    dur = 0.34
    t = np.arange(int(SR * dur)) / SR
    n1 = (
        np.sin(2 * np.pi * 1975.5 * t) * np.exp(-t / 0.06)
        + 0.45 * np.sin(2 * np.pi * 3951.0 * t) * np.exp(-t / 0.04)
        + 0.25 * np.sin(2 * np.pi * 5274.0 * t) * np.exp(-t / 0.025)
    )
    t2 = np.maximum(0.0, t - 0.055)
    m2 = (t >= 0.055).astype(np.float64)
    n2 = m2 * (
        np.sin(2 * np.pi * 2637.0 * t2) * np.exp(-t2 / 0.14)
        + 0.50 * np.sin(2 * np.pi * 5274.0 * t2) * np.exp(-t2 / 0.08)
        + 0.25 * np.sin(2 * np.pi * 6645.0 * t2) * np.exp(-t2 / 0.05)
    )
    save_wav("sfx_coin.wav", soft_clip(n1 * 0.65 + n2 * 0.9, 1.25), -1.5)

    # 6. Treasure: ascending Dorian harp & glockenspiel sparkle!
    dur = 0.62
    buf = np.zeros((int(SR * dur), 2))
    for i, nname in enumerate(["D5", "F5", "A5", "B5", "D6"]):
        f = note_freq(nname)
        st = i * 0.062
        h = synth_harp(f, 0.45, 0.88, rng)
        tt = np.arange(int(SR * 0.35)) / SR
        bell = (np.sin(2 * np.pi * f * 2 * tt) * np.exp(-tt / 0.12) * 0.35)
        mix_at(buf, h, st, 0.75, -0.3 + i * 0.15)
        mix_at(buf, bell, st, 0.45, 0.3 - i * 0.15)
    save_wav("sfx_treasure.wav", stereo_reverb(buf, 0.22, 0.3), -1.2)

    # 7. Vault open: heavy iron tumbler clack-clunk + golden chord bloom!
    dur = 0.72
    buf = np.zeros((int(SR * dur), 2))
    # Tumbler clack 1 & 2
    for idx, (st, f0) in enumerate([(0.0, 480.0), (0.075, 640.0)]):
        tt = np.arange(int(SR * 0.07)) / SR
        cl = fft_bandpass(rng.standard_normal(len(tt)), 800, 4200) * np.exp(-tt / 0.009)
        cl += np.sin(2 * np.pi * f0 * tt) * np.exp(-tt / 0.025) * 0.8
        mix_at(buf, soft_clip(cl, 1.7), st, 0.85, -0.15 if idx == 0 else 0.15)
    # Triumphant chord
    for i, nname in enumerate(["D4", "F#4", "A4", "D5", "E5"]):
        mix_at(buf, synth_harp(note_freq(nname), 0.52, 0.9, rng), 0.15 + i * 0.028, 0.55, -0.35 + i * 0.17)
    save_wav("sfx_vault_open.wav", stereo_reverb(buf, 0.25, 0.4), -1.2)

    # 8. Slime wake: bubbly squelchy wobble-bloop
    dur = 0.26
    t = np.arange(int(SR * dur)) / SR
    f = 220.0 + 260.0 * np.sin(np.pi * t / dur) + 55.0 * np.sin(2 * np.pi * 24.0 * t)
    bloop = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / dur) ** 0.6
    bloop += 0.3 * np.sin(4 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.12)
    save_wav("sfx_slime_wake.wav", soft_clip(bloop, 1.5), -2.0)

    # 9. Slime hit: crunchy steel slice + gelatinous splat!
    dur = 0.22
    t = np.arange(int(SR * dur)) / SR
    shing = fft_bandpass(rng.standard_normal(len(t)), 2400, 9500) * np.exp(-t / 0.028) * 0.75
    thwack = np.sin(2 * np.pi * np.cumsum(260 * np.exp(-t / 0.035) + 75) / SR) * np.exp(-t / 0.065) * 0.9
    squelch = np.sin(2 * np.pi * np.cumsum(420 - 180 * np.sin(2 * np.pi * 16 * t)) / SR) * np.exp(-t / 0.08) * 0.45
    save_wav("sfx_slime_hit.wav", soft_clip(shing + thwack + squelch, 1.8), -1.2)

    # 10. Slime die: juicy multi-bubble pop-splorch + celebratory sparkle
    dur = 0.36
    buf = np.zeros((int(SR * dur), 2))
    for i, (st, f_start, f_end) in enumerate([(0.0, 260, 620), (0.045, 340, 880), (0.095, 480, 1240)]):
        tt = np.arange(int(SR * 0.09)) / SR
        f = f_start + (f_end - f_start) * (tt / 0.09)
        pop = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / 0.03)
        mix_at(buf, soft_clip(pop, 1.5), st, 0.7, -0.25 + i * 0.25)
    mix_at(buf, synth_harp(note_freq("A5"), 0.24, 0.9, rng), 0.12, 0.5, 0.0)
    save_wav("sfx_slime_die.wav", buf, -1.2)

    # 11. Mine boom: crunchy weighty dungeon blast (sub thump + crumbling stone + metallic ring)
    dur = 0.65
    t = np.arange(int(SR * dur)) / SR
    sub = np.sin(2 * np.pi * np.cumsum(125 * np.exp(-t / 0.075) + 32) / SR) * np.exp(-t / 0.22) * 1.15
    roar = fft_bandpass(rng.standard_normal(len(t)), 90, 2400) * np.exp(-t / 0.18) * 0.95
    # Crunchy stone debris crackle (coarse sample-and-hold grit on early transient)
    crackle = rng.standard_normal(len(t)) * np.exp(-t / 0.09)
    crackle = np.repeat(crackle[::6], 6)[: len(t)] * 0.45
    ring = np.sin(2 * np.pi * 640 * t) * np.exp(-t / 0.16) * 0.18
    save_wav("sfx_mine_boom.wav", stereo_reverb(pan_stereo(soft_clip(sub + roar + crackle + ring, 2.0)), 0.18, 0.35), -0.8)

    # 12. Trap alarm: bear-trap SNAP + eerie medieval warning double-bell!
    dur = 0.58
    buf = np.zeros((int(SR * dur), 2))
    tt = np.arange(int(SR * 0.09)) / SR
    snap = fft_bandpass(rng.standard_normal(len(tt)), 1200, 7000) * np.exp(-tt / 0.014)
    snap += np.sin(2 * np.pi * 920 * tt) * np.exp(-tt / 0.025) * 0.7
    mix_at(buf, soft_clip(snap, 2.0), 0.0, 0.9, 0.0)
    for idx, (st, f) in enumerate([(0.08, 622.25), (0.24, 466.16)]):  # Eb5 -> Bb4 tense tritone/4th!
        bt = np.arange(int(SR * 0.30)) / SR
        bell = (
            np.sin(2 * np.pi * f * bt) * np.exp(-bt / 0.12)
            + 0.45 * np.sin(2 * np.pi * f * 2.41 * bt) * np.exp(-bt / 0.06)
        )
        mix_at(buf, bell, st, 0.7, -0.2 if idx == 0 else 0.2)
    save_wav("sfx_trap_alarm.wav", stereo_reverb(buf, 0.2, 0.3), -1.2)

    # 13. Shield block: resonant forged-iron CLANG!
    dur = 0.42
    t = np.arange(int(SR * dur)) / SR
    clang = (
        np.sin(2 * np.pi * 520 * t) * np.exp(-t / 0.16) * 0.65
        + np.sin(2 * np.pi * 830 * t) * np.exp(-t / 0.13) * 0.55
        + np.sin(2 * np.pi * 1390 * t) * np.exp(-t / 0.09) * 0.45
        + np.sin(2 * np.pi * 2210 * t) * np.exp(-t / 0.06) * 0.30
        + fft_bandpass(rng.standard_normal(len(t)), 1500, 8000) * np.exp(-t / 0.012) * 0.6
    )
    save_wav("sfx_shield_block.wav", soft_clip(clang, 1.5), -1.2)

    # 14. Heal: Fairy-Fountain-inspired ascending harp shimmer!
    dur = 0.68
    buf = np.zeros((int(SR * dur), 2))
    for i, nname in enumerate(["D5", "E5", "F#5", "A5", "D6", "F#6"]):
        mix_at(buf, synth_harp(note_freq(nname), 0.42, 0.82, rng), i * 0.055, 0.62, -0.45 + i * 0.18)
    save_wav("sfx_heal.wav", stereo_reverb(buf, 0.32, 0.45), -1.5)

    # 15. Scan: arcane crystalline radar sweep + shimmering harmonic triad
    dur = 0.55
    t = np.arange(int(SR * dur)) / SR
    sweep = np.sin(2 * np.pi * np.cumsum(440 + 1100 * (1 - np.exp(-t / 0.18))) / SR) * np.exp(-t / 0.24) * 0.5
    chord = (
        np.sin(2 * np.pi * note_freq("D5") * t) * np.exp(-t / 0.26) * 0.4
        + np.sin(2 * np.pi * note_freq("A5") * t) * np.exp(-t / 0.22) * 0.35
        + np.sin(2 * np.pi * note_freq("E6") * t) * np.exp(-t / 0.18) * 0.25
    )
    save_wav("sfx_scan.wav", stereo_reverb(pan_stereo(sweep + chord), 0.28, 0.4), -1.5)

    # 16. Defuse: precision mechanical tick-snick + bright relieved chime
    dur = 0.32
    buf = np.zeros((int(SR * dur), 2))
    for st, f0 in [(0.0, 1800.0), (0.045, 2600.0)]:
        tt = np.arange(int(SR * 0.04)) / SR
        ck = fft_bandpass(rng.standard_normal(len(tt)), 2200, 9000) * np.exp(-tt / 0.005)
        ck += np.sin(2 * np.pi * f0 * tt) * np.exp(-tt / 0.012) * 0.6
        mix_at(buf, ck, st, 0.85, 0.0)
    mix_at(buf, synth_harp(note_freq("A5"), 0.22, 0.92, rng), 0.09, 0.65, 0.15)
    mix_at(buf, synth_harp(note_freq("D6"), 0.22, 0.92, rng), 0.13, 0.65, -0.15)
    save_wav("sfx_defuse.wav", buf, -1.5)

    # 17. Shop buy: tactile wooden counter clack + crisp Balatro ka-ching!
    dur = 0.44
    buf = np.zeros((int(SR * dur), 2))
    tt = np.arange(int(SR * 0.05)) / SR
    wood = np.sin(2 * np.pi * 340 * tt) * np.exp(-tt / 0.016) + fft_bandpass(rng.standard_normal(len(tt)), 800, 3500) * np.exp(-tt / 0.006) * 0.6
    mix_at(buf, soft_clip(wood, 1.5), 0.0, 0.85, -0.1)
    for i, f in enumerate([1568.0, 2093.0, 3136.0]):
        ct = np.arange(int(SR * 0.26)) / SR
        ch = np.sin(2 * np.pi * f * ct) * np.exp(-ct / 0.11) + 0.4 * np.sin(2 * np.pi * f * 2.01 * ct) * np.exp(-ct / 0.06)
        mix_at(buf, ch, 0.055 + i * 0.038, 0.65, -0.25 + i * 0.25)
    save_wav("sfx_shop_buy.wav", buf, -1.2)

    # 18. Shop sell: gold pouch drop + bright coin cascade
    dur = 0.42
    buf = np.zeros((int(SR * dur), 2))
    for i, f in enumerate([2349.3, 1975.5, 2637.0, 3136.0]):
        ct = np.arange(int(SR * 0.18)) / SR
        ch = np.sin(2 * np.pi * f * ct) * np.exp(-ct / 0.075) + 0.35 * np.sin(2 * np.pi * f * 2.5 * ct) * np.exp(-ct / 0.04)
        mix_at(buf, ch, i * 0.048, 0.65, -0.3 + i * 0.2)
    save_wav("sfx_shop_sell.wav", buf, -1.5)

    # 19. Reroll: crunchy wooden dice / tile clatter shuffle!
    dur = 0.34
    buf = np.zeros((int(SR * dur), 2))
    for i, (st, f0, p) in enumerate([(0.0, 520, -0.35), (0.045, 680, 0.25), (0.095, 590, -0.15), (0.15, 760, 0.35), (0.21, 910, 0.0)]):
        tt = np.arange(int(SR * 0.06)) / SR
        cl = np.sin(2 * np.pi * f0 * tt) * np.exp(-tt / 0.015) * 0.75
        cl += fft_bandpass(rng.standard_normal(len(tt)), 1100, 5200) * np.exp(-tt / 0.007) * 0.75
        mix_at(buf, soft_clip(cl, 1.6), st, 0.85, p)
    save_wav("sfx_reroll.wav", buf, -1.5)

    # 20. Nope / locked: gentle muffled wooden double-bonk
    dur = 0.18
    buf = np.zeros((int(SR * dur), 2))
    for st, f0 in [(0.0, 210.0), (0.075, 165.0)]:
        tt = np.arange(int(SR * 0.08)) / SR
        bk = np.sin(2 * np.pi * f0 * tt) * np.exp(-tt / 0.025)
        mix_at(buf, soft_clip(bk, 1.4), st, 0.8, 0.0)
    save_wav("sfx_shop_nope.wav", buf, -2.5)

    # 21. Relic trigger pop (Balatro Joker-pop!): snappy transient + crystalline ping!
    dur = 0.22
    t = np.arange(int(SR * dur)) / SR
    pop = (
        np.sin(2 * np.pi * np.cumsum(880 * (1 + 0.35 * np.exp(-t / 0.012))) / SR) * np.exp(-t / 0.055) * 0.8
        + np.sin(2 * np.pi * 1760 * t) * np.exp(-t / 0.085) * 0.55
        + np.sin(2 * np.pi * 2637 * t) * np.exp(-t / 0.060) * 0.35
        + fft_bandpass(rng.standard_normal(len(t)), 2500, 8500) * np.exp(-t / 0.005) * 0.45
    )
    save_wav("sfx_relic_pop.wav", soft_clip(pop, 1.35), -1.5)

    # 22. UI hover: crisp 24ms tactile card tick
    dur = 0.026
    t = np.arange(int(SR * dur)) / SR
    hv = fft_bandpass(rng.standard_normal(len(t)), 2600, 8500) * np.exp(-t / 0.004) * 0.45
    hv += np.sin(2 * np.pi * 1420 * t) * np.exp(-t / 0.007) * 0.45
    save_wav("sfx_ui_hover.wav", hv, -6.0)

    # 23. UI click: crisp wooden-card clack
    dur = 0.055
    t = np.arange(int(SR * dur)) / SR
    ck = fft_bandpass(rng.standard_normal(len(t)), 1400, 6000) * np.exp(-t / 0.006) * 0.65
    ck += np.sin(2 * np.pi * 680 * t) * np.exp(-t / 0.016) * 0.75
    save_wav("sfx_ui_click.wav", soft_clip(ck, 1.4), -3.0)

    # 24. Floor clear: Zelda Dorian -> Picardy third (D major!) triumph fanfare!
    dur = 1.45
    buf = np.zeros((int(SR * dur), 2))
    fanfare = [
        (0.00, 0.14, "D5"), (0.13, 0.14, "F5"), (0.26, 0.14, "A5"),
        (0.39, 0.16, "B5"), (0.54, 0.80, "D6"),
    ]
    for st, d, nname in fanfare:
        mix_at(buf, synth_ocarina(note_freq(nname), d, 0.008), st, 0.45, 0.0)
        mix_at(buf, synth_harp(note_freq(nname), d + 0.35, 0.86, rng), st, 0.55, -0.2)
    # Glowing Picardy D Major final chord!
    for i, nname in enumerate(["D4", "F#4", "A4", "D5", "F#5"]):
        mix_at(buf, synth_harp(note_freq(nname), 0.90, 0.85, rng), 0.54 + i * 0.025, 0.48, -0.4 + i * 0.2)
    save_wav("sfx_floor_clear.wav", stereo_reverb(buf, 0.30, 0.5), -1.0)

    # 25. Victory fanfare: heroic grand Zelda-style cadence
    dur = 2.1
    buf = np.zeros((int(SR * dur), 2))
    notes = [
        (0.00, 0.18, "A4"), (0.18, 0.18, "D5"), (0.36, 0.18, "E5"),
        (0.54, 0.22, "F#5"), (0.76, 0.16, "A5"), (0.92, 0.95, "D6"),
    ]
    for st, d, nname in notes:
        mix_at(buf, synth_ocarina(note_freq(nname), d, 0.009), st, 0.48, 0.05)
        mix_at(buf, synth_harp(note_freq(nname), d + 0.5, 0.9, rng), st, 0.55, -0.15)
    for i, nname in enumerate(["D3", "A3", "D4", "F#4", "A4", "D5", "F#5"]):
        mix_at(buf, synth_harp(note_freq(nname), 1.15, 0.85, rng), 0.92 + i * 0.022, 0.42, -0.45 + i * 0.15)
    save_wav("sfx_victory.wav", stereo_reverb(buf, 0.32, 0.55), -1.0)

    # 26. Game over: solemn descending D Dorian cadence
    dur = 1.65
    buf = np.zeros((int(SR * dur), 2))
    for i, (st, d, nname) in enumerate([(0.0, 0.32, "A4"), (0.30, 0.32, "G4"), (0.60, 0.35, "F4"), (0.92, 0.65, "D4")]):
        mix_at(buf, synth_ocarina(note_freq(nname), d, 0.01), st, 0.42, 0.0)
        mix_at(buf, synth_harp(note_freq(nname), d + 0.3, 0.62, rng), st, 0.45, -0.2 + i * 0.12)
    mix_at(buf, synth_cello(note_freq("D2"), 0.85), 0.90, 0.45, 0.0)
    save_wav("sfx_gameover.wav", stereo_reverb(buf, 0.30, 0.5), -1.5)


if __name__ == "__main__":
    print("Synthesizing Zelda-inspired dungeon theme...")
    generate_bgm_dungeon()
    print("Synthesizing cozy merchant shop waltz...")
    generate_bgm_shop()
    print("Synthesizing 26 crunchy SFX...")
    generate_sfx()
    files = sorted(os.listdir(OUT_DIR))
    print(f"Done! Generated {len(files)} audio files in {OUT_DIR}")
