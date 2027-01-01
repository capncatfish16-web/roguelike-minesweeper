#!/usr/bin/env python3
"""Composes and synthesizes 11 distinct Zelda-inspired modal OST tracks
and encodes them as lightweight, hardware-looping OGG Vorbis files:
- 8 unique per-floor biome themes (bgm_floor_1.ogg .. bgm_floor_8.ogg)
- Quiet introspective Journal / Bestiary solo harp theme (bgm_journal.ogg)
- Cozy G Major tavern Peddler Shop waltz (bgm_shop.ogg)
- Dramatic orchestral-modal Intro Cutscene theme (bgm_cutscene.ogg)
"""

import os
import sys
import subprocess
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import generate_audio as ga

SR = ga.SR
OUT_DIR = ga.OUT_DIR


def save_ogg(name_base: str, stereo: np.ndarray, peak_db: float = -3.0) -> None:
    tmp_wav = f"/tmp/{name_base}.wav"
    if stereo.ndim == 1:
        stereo = np.stack([stereo, stereo], axis=-1)
    peak = float(np.max(np.abs(stereo)))
    if peak > 1e-6:
        stereo = stereo * ((10.0 ** (peak_db / 20.0)) / peak)
    stereo = np.clip(stereo, -1.0, 1.0)
    import wave
    pcm = (stereo * 32767.0).astype(np.int16)
    with wave.open(tmp_wav, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    out_ogg = os.path.join(OUT_DIR, f"{name_base}.ogg")
    subprocess.run(["oggenc", "-Q", "-q", "4", "-o", out_ogg, tmp_wav], check=True)
    os.remove(tmp_wav)


def synth_bell(freq: float, dur: float) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    sig = (
        0.75 * np.sin(2 * np.pi * freq * t) * np.exp(-t / (dur * 0.45))
        + 0.35 * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.25))
        + 0.18 * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t / (dur * 0.15))
    )
    return sig * np.clip(t / 0.005, 0.0, 1.0)


def synth_organ(freq: float, dur: float) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    sig = (
        0.65 * np.sin(2 * np.pi * freq * t)
        + 0.35 * np.sin(2 * np.pi * freq * 2 * t)
        + 0.20 * np.sin(2 * np.pi * freq * 3 * t)
        + 0.10 * np.sin(2 * np.pi * freq * 4 * t)
    )
    atk = np.clip(t / 0.18, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.20, 0.0, 1.0)
    return sig * atk * rel


def synth_anvil(rng: np.random.Generator) -> np.ndarray:
    dur = 0.26
    n = int(SR * dur)
    t = np.arange(n) / SR
    sig = (
        0.55 * np.sin(2 * np.pi * 1180 * t) * np.exp(-t / 0.09)
        + 0.45 * np.sin(2 * np.pi * 1890 * t) * np.exp(-t / 0.06)
        + 0.30 * np.sin(2 * np.pi * 3140 * t) * np.exp(-t / 0.035)
        + ga.fft_bandpass(rng.standard_normal(n), 2500, 9500) * np.exp(-t / 0.008) * 0.55
    )
    return ga.soft_clip(sig, 1.5)


def render_seamless_loop(loop_dur: float, builder, wet: float = 0.28, decay: float = 0.5) -> np.ndarray:
    total = loop_dur * 2.0 + 1.5
    buf = np.zeros((int(SR * total), 2), dtype=np.float64)
    for cyc in range(2):
        builder(buf, cyc * loop_dur)
    rv = ga.stereo_reverb(buf, wet=wet, decay=decay)
    si = int(round(loop_dur * SR))
    ll = int(round(loop_dur * SR))
    loop = rv[si : si + ll]
    cf = int(0.015 * SR)
    ramp = np.linspace(0.0, 1.0, cf)[:, None]
    loop[:cf] = loop[:cf] * ramp + rv[si - cf : si] * (1.0 - ramp)
    return loop


def build_floor_track(
    idx: int, bpm: float, chords: list, melody: list,
    style: str, wet: float = 0.28, decay: float = 0.52
) -> None:
    beat = 60.0 / bpm
    bars = len(chords)
    loop_dur = bars * 4.0 * beat
    rng = np.random.default_rng(1000 + idx * 77)
    drum_hi = ga.synth_frame_drum(True)
    drum_lo = ga.synth_frame_drum(False)
    tamb = ga.synth_tambourine(True)
    anvil = synth_anvil(rng)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, arp) in enumerate(chords):
            tb = base_t + bi * 4.0 * beat
            if style in ("water", "ossuary", "eclipse", "sanctum", "crypt"):
                ga.mix_at(buf, ga.synth_cello(ga.note_freq(bass), 4.0 * beat + 0.15), tb, 0.24, -0.15)
            elif style in ("catacomb", "warren"):
                for b_off, mult in [(0.0, 1.0), (1.5, 1.5), (2.0, 1.0), (3.0, 1.5)]:
                    ga.mix_at(buf, ga.synth_pizzicato(ga.note_freq(bass) * mult, 0.6), tb + b_off * beat, 0.36, -0.15)
            elif style == "forge":
                for b_off in (0.0, 1.5, 2.0, 3.5):
                    ga.mix_at(buf, ga.synth_cello(ga.note_freq(bass), 0.75 * beat), tb + b_off * beat, 0.34, -0.1)

            if style == "ossuary":
                ga.mix_at(buf, synth_organ(ga.note_freq(bass) * 2.0, 4.0 * beat), tb, 0.14, 0.2)
                if bi % 2 == 0:
                    ga.mix_at(buf, synth_bell(ga.note_freq(arp[0]) * 2.0, 1.6), tb, 0.22, 0.35)

            # Arpeggio layer
            step_len = 4.0 / len(arp)
            for si, nn in enumerate(arp):
                ts = tb + si * step_len * beat
                pan = -0.45 + 0.9 * (si / max(1, len(arp) - 1))
                bright = 0.88 if style in ("ossuary", "warren", "forge") else 0.70
                ga.mix_at(buf, ga.synth_harp(ga.note_freq(nn), 1.25, bright, rng), ts, 0.25, pan)
                if style == "water" and si % 2 == 0:
                    ga.mix_at(buf, synth_bell(ga.note_freq(nn) * 2.0, 0.9), ts, 0.11, -pan)

            # Percussion per biome!
            if style == "crypt":
                ga.mix_at(buf, drum_hi, tb, 0.19, 0.0)
                ga.mix_at(buf, tamb, tb + 1.0 * beat, 0.10, 0.3)
                ga.mix_at(buf, drum_lo, tb + 2.5 * beat, 0.14, 0.0)
            elif style == "catacomb":
                ga.mix_at(buf, drum_hi, tb, 0.22, -0.1)
                ga.mix_at(buf, tamb, tb + 0.5 * beat, 0.11, 0.35)
                ga.mix_at(buf, drum_lo, tb + 1.5 * beat, 0.18, 0.1)
                ga.mix_at(buf, tamb, tb + 2.5 * beat, 0.12, -0.35)
                ga.mix_at(buf, drum_lo, tb + 3.0 * beat, 0.16, 0.0)
            elif style == "warren":
                for off in (0.0, 1.0, 2.0, 2.5, 3.5):
                    ga.mix_at(buf, drum_lo if off > 0 else drum_hi, tb + off * beat, 0.18, -0.2 if off % 2 == 0 else 0.2)
            elif style == "forge":
                ga.mix_at(buf, drum_hi, tb, 0.30, 0.0)
                ga.mix_at(buf, anvil, tb + 1.0 * beat, 0.22, 0.32)
                ga.mix_at(buf, drum_hi, tb + 2.0 * beat, 0.26, 0.0)
                ga.mix_at(buf, drum_lo, tb + 2.5 * beat, 0.22, -0.1)
                ga.mix_at(buf, anvil, tb + 3.0 * beat, 0.24, -0.32)
            elif style == "eclipse":
                ga.mix_at(buf, drum_hi, tb, 0.26, 0.0)
                ga.mix_at(buf, drum_hi, tb + 0.75 * beat, 0.20, 0.0)
                ga.mix_at(buf, drum_lo, tb + 2.0 * beat, 0.22, 0.1)
                ga.mix_at(buf, tamb, tb + 3.0 * beat, 0.14, 0.35)
            elif style == "sanctum":
                for off, g in [(0.0, 0.28), (1.0, 0.16), (1.5, 0.20), (2.0, 0.25), (3.0, 0.18), (3.5, 0.22)]:
                    ga.mix_at(buf, drum_hi if g > 0.24 else drum_lo, tb + off * beat, g, 0.0)

        # Lead melody
        for sb, db, nn in melody:
            t_n = base_t + sb * beat
            if style == "water":
                ga.mix_at(buf, ga.synth_ocarina(ga.note_freq(nn), db * beat, 0.011), t_n, 0.30, 0.08)
                ga.mix_at(buf, synth_bell(ga.note_freq(nn), db * beat + 0.3), t_n, 0.12, -0.15)
            elif style == "forge":
                ga.mix_at(buf, ga.synth_ocarina(ga.note_freq(nn), db * beat, 0.007), t_n, 0.32, 0.05)
                ga.mix_at(buf, ga.synth_harp(ga.note_freq(nn) * 0.5, db * beat + 0.2, 0.92, rng), t_n, 0.22, -0.2)
            elif style == "ossuary":
                ga.mix_at(buf, ga.synth_ocarina(ga.note_freq(nn), db * beat, 0.012), t_n, 0.28, 0.0)
            else:
                ga.mix_at(buf, ga.synth_ocarina(ga.note_freq(nn), db * beat, 0.0085), t_n, 0.33, 0.06)

    loop = render_seamless_loop(loop_dur, fill, wet=wet, decay=decay)
    save_ogg(f"bgm_floor_{idx}", loop)


def build_journal_theme() -> None:
    """Peaceful, hushed solo Celtic harp + soft distant chime for reading Journal/Bestiary."""
    bpm = 74.0
    beat = 60.0 / bpm
    chords = [
        ["D3", "A3", "E4", "F4", "A4", "E4", "D4", "A3"],
        ["Bb2", "F3", "C4", "D4", "F4", "C4", "A3", "F3"],
        ["C3", "G3", "D4", "E4", "G4", "E4", "D4", "G3"],
        ["A2", "E3", "A3", "C4", "E4", "C4", "A3", "E3"],
        ["F2", "C3", "A3", "C4", "F4", "C4", "A3", "C3"],
        ["G2", "D3", "A3", "B3", "D4", "B3", "A3", "D3"],
        ["Bb2", "F3", "A3", "D4", "F4", "D4", "A3", "F3"],
        ["A2", "E3", "A3", "D4", "E4", "C4", "A3", "E3"],
    ]
    loop_dur = len(chords) * 4.0 * beat
    rng = np.random.default_rng(777)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, arp in enumerate(chords):
            tb = base_t + bi * 4.0 * beat
            for si, nn in enumerate(arp):
                pan = -0.4 + 0.8 * (si / 7.0)
                ga.mix_at(buf, ga.synth_harp(ga.note_freq(nn), 2.1, 0.58, rng), tb + si * 0.5 * beat, 0.28, pan)
            if bi % 2 == 0:
                ga.mix_at(buf, synth_bell(ga.note_freq(arp[4]) * 2.0, 2.2), tb, 0.08, 0.3)

    loop = render_seamless_loop(loop_dur, fill, wet=0.42, decay=0.72)
    save_ogg("bgm_journal", loop, peak_db=-5.0)


def main() -> None:
    # Floor 1: Amethyst Crypt — D Dorian (Mysterious Temple)
    build_floor_track(
        1, 104.0,
        [
            ("D2", ["D3", "A3", "E4", "F4", "A4", "F4", "E4", "A3"]),
            ("D2", ["D3", "G3", "B3", "D4", "G4", "D4", "B3", "G3"]),
            ("C2", ["C3", "G3", "D4", "E4", "G4", "E4", "D4", "G3"]),
            ("A1", ["A2", "E3", "G3", "C4", "E4", "C4", "G3", "E3"]),
            ("F2", ["F3", "C4", "E4", "A4", "C5", "A4", "E4", "C4"]),
            ("G2", ["G3", "D4", "B4", "D5", "B4", "G4", "D4", "B3"]),
            ("C2", ["C3", "G3", "E4", "G4", "A3", "E4", "C4", "E3"]),
            ("D2", ["D3", "A3", "D4", "E4", "F4", "A4", "E4", "A3"]),
        ],
        [
            (0.0, 1.5, "A4"), (1.5, 0.5, "D5"), (2.0, 1.0, "F5"), (3.0, 1.0, "E5"),
            (4.0, 1.5, "D5"), (5.5, 0.5, "B4"), (6.0, 2.0, "G4"),
            (8.0, 1.0, "E5"), (9.0, 1.0, "D5"), (10.0, 1.0, "C5"), (11.0, 1.0, "D5"),
            (12.0, 3.0, "A4"),
            (16.0, 1.5, "C5"), (17.5, 0.5, "E5"), (18.0, 1.0, "F5"), (19.0, 1.0, "E5"),
            (20.0, 1.5, "D5"), (21.5, 0.5, "B4"), (22.0, 2.0, "G4"),
            (24.0, 1.5, "C5"), (25.5, 0.5, "B4"), (26.0, 1.0, "A4"), (27.0, 1.0, "G4"),
            (28.0, 3.5, "D5"),
        ],
        "crypt", wet=0.30, decay=0.55,
    )

    # Floor 2: Mossy Catacomb — A Aeolian (Playful Lost Woods / Kokiri vibe!)
    build_floor_track(
        2, 114.0,
        [
            ("A2", ["A3", "C4", "E4", "A4", "E4", "C4"]),
            ("G2", ["G3", "B3", "D4", "G4", "D4", "B3"]),
            ("F2", ["F3", "A3", "C4", "F4", "C4", "A3"]),
            ("E2", ["E3", "G3", "B3", "E4", "B3", "G3"]),
            ("F2", ["F3", "A3", "C4", "E4", "C4", "A3"]),
            ("G2", ["G3", "B3", "D4", "F4", "D4", "B3"]),
            ("C2", ["C3", "E3", "G3", "C4", "G3", "E3"]),
            ("E2", ["E3", "G#3", "B3", "E4", "B3", "G#3"]),
        ],
        [
            (0.0, 0.5, "E5"), (0.5, 0.5, "A5"), (1.0, 1.0, "C6"), (2.0, 1.0, "B5"), (3.0, 1.0, "A5"),
            (4.0, 0.5, "G5"), (4.5, 0.5, "A5"), (5.0, 1.0, "B5"), (6.0, 2.0, "G5"),
            (8.0, 0.5, "F5"), (8.5, 0.5, "G5"), (9.0, 1.0, "A5"), (10.0, 1.0, "G5"), (11.0, 1.0, "F5"),
            (12.0, 3.0, "E5"),
            (16.0, 1.0, "A5"), (17.0, 0.5, "B5"), (17.5, 0.5, "C6"), (18.0, 1.0, "A5"), (19.0, 1.0, "F5"),
            (20.0, 1.0, "G5"), (21.0, 0.5, "A5"), (21.5, 0.5, "B5"), (22.0, 2.0, "D5"),
            (24.0, 1.0, "E5"), (25.0, 1.0, "G5"), (26.0, 1.0, "C6"), (27.0, 1.0, "B5"),
            (28.0, 3.0, "A5"),
        ],
        "catacomb", wet=0.22, decay=0.40,
    )

    # Floor 3: Flooded Vaults — E Dorian (Shimmering Zora's Domain / Water Temple!)
    build_floor_track(
        3, 90.0,
        [
            ("E2", ["E3", "B3", "F#4", "G4", "B4", "G4", "F#4", "B3"]),
            ("A2", ["A3", "C#4", "E4", "A4", "E4", "C#4", "A3", "E3"]),
            ("D2", ["D3", "A3", "E4", "F#4", "A4", "F#4", "E4", "A3"]),
            ("B1", ["B2", "F#3", "A3", "D4", "F#4", "D4", "A3", "F#3"]),
            ("C2", ["C3", "G3", "D4", "E4", "G4", "E4", "D4", "G3"]),
            ("A2", ["A3", "E4", "G4", "C#5", "G4", "E4", "C#4", "E3"]),
            ("B1", ["B2", "F#3", "B3", "D4", "F#4", "D4", "B3", "F#3"]),
            ("E2", ["E3", "B3", "E4", "F#4", "G4", "B4", "F#4", "B3"]),
        ],
        [
            (0.0, 2.0, "B4"), (2.0, 1.0, "E5"), (3.0, 1.0, "F#5"),
            (4.0, 1.5, "G5"), (5.5, 0.5, "F#5"), (6.0, 2.0, "C#5"),
            (8.0, 2.0, "D5"), (10.0, 1.0, "E5"), (11.0, 1.0, "F#5"),
            (12.0, 3.0, "B4"),
            (16.0, 1.5, "G5"), (17.5, 0.5, "F#5"), (18.0, 1.0, "E5"), (19.0, 1.0, "D5"),
            (20.0, 2.0, "C#5"), (22.0, 2.0, "E5"),
            (24.0, 1.5, "D5"), (25.5, 0.5, "B4"), (26.0, 2.0, "F#4"),
            (28.0, 3.5, "E5"),
        ],
        "water", wet=0.42, decay=0.72,
    )

    # Floor 4: Fungal Warren — F# Lydian-Quirk (Deku Palace bounce!)
    build_floor_track(
        4, 120.0,
        [
            ("F#2", ["F#3", "A3", "C#4", "F#4", "C#4", "A3", "E4", "C#4"]),
            ("G#2", ["G#3", "B3", "D#4", "G#4", "D#4", "B3", "F#4", "D#4"]),
            ("A2", ["A3", "C#4", "E4", "A4", "E4", "C#4", "G#4", "E4"]),
            ("C#2", ["C#3", "F3", "G#3", "C#4", "G#3", "F3", "B3", "G#3"]),
            ("D2", ["D3", "F#3", "A3", "D4", "A3", "F#3", "C#4", "A3"]),
            ("B1", ["B2", "D3", "F#3", "B3", "F#3", "D3", "A3", "F#3"]),
            ("C#2", ["C#3", "G#3", "B3", "F4", "B3", "G#3", "F3", "C#3"]),
            ("F#2", ["F#3", "C#4", "F#4", "A4", "F#4", "C#4", "A3", "C#4"]),
        ],
        [
            (0.0, 0.5, "C#5"), (0.5, 0.5, "F#5"), (1.0, 0.5, "A5"), (1.5, 0.5, "G#5"), (2.0, 1.0, "F#5"), (3.0, 1.0, "C#5"),
            (4.0, 0.5, "D#5"), (4.5, 0.5, "G#5"), (5.0, 1.0, "B5"), (6.0, 1.5, "A5"),
            (8.0, 1.0, "E5"), (9.0, 0.5, "F#5"), (9.5, 0.5, "G#5"), (10.0, 1.0, "A5"), (11.0, 1.0, "E5"),
            (12.0, 2.5, "F5"),
            (16.0, 1.0, "F#5"), (17.0, 0.5, "E5"), (17.5, 0.5, "D5"), (18.0, 1.0, "A4"), (19.0, 1.0, "D5"),
            (20.0, 1.0, "B4"), (21.0, 1.0, "D5"), (22.0, 1.5, "F#5"),
            (24.0, 1.0, "G#5"), (25.0, 0.5, "F#5"), (25.5, 0.5, "F5"), (26.0, 1.0, "C#5"), (27.0, 1.0, "G#5"),
            (28.0, 3.0, "F#5"),
        ],
        "warren", wet=0.22, decay=0.38,
    )

    # Floor 5: Cinder Forge — E Phrygian (Fierce Fire Temple & Anvils!)
    build_floor_track(
        5, 122.0,
        [
            ("E2", ["E3", "B3", "E4", "F4", "E4", "B3", "G3", "B3"]),
            ("F2", ["F3", "C4", "F4", "G4", "F4", "C4", "A3", "C4"]),
            ("E2", ["E3", "B3", "E4", "G4", "F4", "E4", "B3", "G3"]),
            ("D2", ["D3", "A3", "D4", "F4", "D4", "A3", "F3", "A3"]),
            ("F2", ["F3", "C4", "E4", "A4", "E4", "C4", "A3", "C4"]),
            ("G2", ["G3", "D4", "F4", "B4", "F4", "D4", "B3", "D4"]),
            ("F2", ["F3", "C4", "F4", "A4", "F4", "C4", "E4", "C4"]),
            ("E2", ["E3", "B3", "E4", "G#4", "E4", "B3", "G#3", "B3"]),
        ],
        [
            (0.0, 1.0, "E5"), (1.0, 0.5, "F5"), (1.5, 0.5, "E5"), (2.0, 1.0, "B4"), (3.0, 1.0, "E5"),
            (4.0, 1.5, "F5"), (5.5, 0.5, "G5"), (6.0, 2.0, "A5"),
            (8.0, 1.0, "G5"), (9.0, 1.0, "F5"), (10.0, 1.0, "E5"), (11.0, 1.0, "B4"),
            (12.0, 2.5, "D5"), (15.0, 1.0, "E5"),
            (16.0, 1.5, "A5"), (17.5, 0.5, "G5"), (18.0, 1.0, "F5"), (19.0, 1.0, "E5"),
            (20.0, 1.5, "B5"), (21.5, 0.5, "A5"), (22.0, 2.0, "G5"),
            (24.0, 1.0, "F5"), (25.0, 1.0, "E5"), (26.0, 1.0, "F5"), (27.0, 1.0, "D5"),
            (28.0, 3.5, "E5"),
        ],
        "forge", wet=0.25, decay=0.45,
    )

    # Floor 6: Sunken Ossuary — B Harmonic Minor (Gothic Shadow Temple!)
    build_floor_track(
        6, 96.0,
        [
            ("B1", ["B2", "F#3", "B3", "D4", "F#4", "D4", "B3", "F#3"]),
            ("G2", ["G3", "B3", "D4", "F#4", "D4", "B3", "G3", "B3"]),
            ("E2", ["E3", "G3", "B3", "E4", "B3", "G3", "E3", "G3"]),
            ("F#2", ["F#3", "A#3", "C#4", "F#4", "C#4", "A#3", "F#3", "A#3"]),
            ("B1", ["B2", "D3", "F#3", "B3", "D4", "B3", "F#3", "D3"]),
            ("C#2", ["C#3", "E3", "G3", "B3", "G3", "E3", "C#3", "E3"]),
            ("F#2", ["F#3", "A#3", "C#4", "E4", "C#4", "A#3", "F#3", "C#4"]),
            ("B1", ["B2", "F#3", "B3", "D4", "F#4", "D4", "B3", "F#3"]),
        ],
        [
            (0.0, 1.5, "F#5"), (1.5, 0.5, "D5"), (2.0, 1.5, "B4"), (3.5, 0.5, "C#5"),
            (4.0, 2.0, "D5"), (6.0, 2.0, "B4"),
            (8.0, 1.5, "G5"), (9.5, 0.5, "F#5"), (10.0, 1.0, "E5"), (11.0, 1.0, "D5"),
            (12.0, 3.0, "C#5"),
            (16.0, 1.5, "B4"), (17.5, 0.5, "D5"), (18.0, 1.0, "F#5"), (19.0, 1.0, "B5"),
            (20.0, 1.5, "G5"), (21.5, 0.5, "E5"), (22.0, 2.0, "C#5"),
            (24.0, 1.5, "A#4"), (25.5, 0.5, "C#5"), (26.0, 1.0, "F#5"), (27.0, 1.0, "E5"),
            (28.0, 3.5, "B4"),
        ],
        "ossuary", wet=0.38, decay=0.68,
    )

    # Floor 7: Eclipse Gallery — C# Phrygian Dominant (Otherworldly Twilit Palace!)
    build_floor_track(
        7, 126.0,
        [
            ("C#2", ["C#3", "G#3", "C#4", "D4", "F4", "D4", "C#4", "G#3"]),
            ("D2", ["D3", "A3", "D4", "F#4", "A4", "F#4", "D4", "A3"]),
            ("C#2", ["C#3", "G#3", "B3", "F4", "G#4", "F4", "B3", "G#3"]),
            ("B1", ["B2", "F#3", "B3", "D4", "F#4", "D4", "B3", "F#3"]),
            ("D2", ["D3", "F#3", "A3", "C#4", "A3", "F#3", "D3", "A3"]),
            ("E2", ["E3", "G#3", "B3", "D4", "B3", "G#3", "E3", "B3"]),
            ("D2", ["D3", "A3", "D4", "F4", "D4", "A3", "F3", "A3"]),
            ("C#2", ["C#3", "G#3", "C#4", "F4", "G#4", "F4", "C#4", "G#3"]),
        ],
        [
            (0.0, 1.0, "G#5"), (1.0, 0.5, "F5"), (1.5, 0.5, "D5"), (2.0, 1.0, "C#5"), (3.0, 1.0, "G#5"),
            (4.0, 1.5, "A5"), (5.5, 0.5, "G#5"), (6.0, 2.0, "F#5"),
            (8.0, 1.0, "F5"), (9.0, 1.0, "G#5"), (10.0, 1.0, "B5"), (11.0, 1.0, "G#5"),
            (12.0, 3.0, "F#5"),
            (16.0, 1.5, "A5"), (17.5, 0.5, "G#5"), (18.0, 1.0, "F5"), (19.0, 1.0, "D5"),
            (20.0, 1.5, "B5"), (21.5, 0.5, "A5"), (22.0, 2.0, "G#5"),
            (24.0, 1.0, "F5"), (25.0, 1.0, "D5"), (26.0, 1.0, "C#5"), (27.0, 1.0, "D5"),
            (28.0, 3.5, "C#5"),
        ],
        "eclipse", wet=0.34, decay=0.58,
    )

    # Floor 8: Hollow Sanctum — Driving Heroic D Dorian Climax!
    build_floor_track(
        8, 132.0,
        [
            ("D2", ["D3", "A3", "D4", "F4", "A4", "F4", "D4", "A3"]),
            ("C2", ["C3", "G3", "C4", "E4", "G4", "E4", "C4", "G3"]),
            ("Bb1", ["Bb2", "F3", "Bb3", "D4", "F4", "D4", "Bb3", "F3"]),
            ("A1", ["A2", "E3", "A3", "C#4", "E4", "C#4", "A3", "E3"]),
            ("G2", ["G3", "B3", "D4", "G4", "B4", "G4", "D4", "B3"]),
            ("F2", ["F3", "A3", "C4", "F4", "A4", "F4", "C4", "A3"]),
            ("G2", ["G3", "B3", "D4", "G4", "A3", "E4", "C#4", "A3"]),
            ("D2", ["D3", "A3", "D4", "F#4", "A4", "F#4", "D4", "A3"]),
        ],
        [
            (0.0, 1.0, "D5"), (1.0, 0.5, "F5"), (1.5, 0.5, "G5"), (2.0, 1.0, "A5"), (3.0, 1.0, "D6"),
            (4.0, 1.5, "C6"), (5.5, 0.5, "A5"), (6.0, 2.0, "G5"),
            (8.0, 1.0, "F5"), (9.0, 0.5, "G5"), (9.5, 0.5, "A5"), (10.0, 1.0, "Bb5"), (11.0, 1.0, "F5"),
            (12.0, 2.5, "E5"), (15.0, 1.0, "A5"),
            (16.0, 1.0, "B5"), (17.0, 1.0, "D6"), (18.0, 1.0, "B5"), (19.0, 1.0, "G5"),
            (20.0, 1.0, "A5"), (21.0, 1.0, "C6"), (22.0, 1.0, "A5"), (23.0, 1.0, "F5"),
            (24.0, 1.0, "G5"), (25.0, 1.0, "B5"), (26.0, 1.0, "A5"), (27.0, 1.0, "C#6"),
            (28.0, 3.5, "D6"),
        ],
        "sanctum", wet=0.30, decay=0.55,
    )

    # Quiet Journal & Bestiary Study Theme
    build_journal_theme()

    # Convert existing bgm_shop.wav & bgm_cutscene.wav to lightweight .ogg too!
    for base in ("bgm_shop", "bgm_cutscene"):
        wav_p = os.path.join(OUT_DIR, base + ".wav")
        ogg_p = os.path.join(OUT_DIR, base + ".ogg")
        if os.path.exists(wav_p):
            subprocess.run(["oggenc", "-Q", "-q", "4", "-o", ogg_p, wav_p], check=True)
            os.remove(wav_p)
            imp = wav_p + ".import"
            if os.path.exists(imp):
                os.remove(imp)
    # Remove old repetitive bgm_dungeon.wav
    old_dun = os.path.join(OUT_DIR, "bgm_dungeon.wav")
    for p in (old_dun, old_dun + ".import"):
        if os.path.exists(p):
            os.remove(p)

    oggs = sorted(f for f in os.listdir(OUT_DIR) if f.endswith(".ogg"))
    print(f"Composed & encoded {len(oggs)} OGG OST tracks: {', '.join(oggs)}")


if __name__ == "__main__":
    main()
