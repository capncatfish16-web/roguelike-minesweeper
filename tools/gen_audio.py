#!/usr/bin/env python3
"""Studio-grade selective audio overhaul synthesizer for Delvesweeper.

Regenerates ONLY the explicitly overhauled tracks (2 BGM + 17 SFX) without
touching any of the kept tracks in assets/audio/.

Usage:
    python3 tools/gen_audio.py                  # regenerate all 19 overhaul tracks
    python3 tools/gen_audio.py --only bgm_floor_1.ogg sfx_mine_boom.wav
    python3 tools/gen_audio.py --verify         # run QA audit on all 19 tracks
"""

import argparse
import os
import subprocess
import sys
import tempfile
import wave
from typing import Callable

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import generate_audio as ga

SR = 44100
OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "audio"))
ARCHIVE_MINE_BOOM = os.path.join(OUT_DIR, "archive", "sfx_mine_boom_funny_classic.wav")


# =============================================================================
# Core DSP & Mastering Utilities (pure NumPy, zero external dependencies)
# =============================================================================

def note_freq(name: str) -> float:
    return ga.note_freq(name)


def soft_clip(x: np.ndarray, drive: float = 1.4) -> np.ndarray:
    return np.tanh(x * drive) / np.tanh(drive)


def asym_saturate(x: np.ndarray, drive: float = 1.8) -> np.ndarray:
    """Warm tube-style asymmetric saturation (adds musical even harmonics)."""
    y = np.tanh((x + 0.12) * drive) - np.tanh(0.12 * drive)
    return y / max(np.tanh(drive), 1e-6)


def pan_stereo(mono: np.ndarray, pan: float = 0.0) -> np.ndarray:
    pan = float(np.clip(pan, -1.0, 1.0))
    angle = (pan + 1.0) * 0.25 * np.pi
    return np.stack([mono * np.cos(angle), mono * np.sin(angle)], axis=-1)


def mix_at(buf: np.ndarray, sig: np.ndarray, start_sec: float, gain: float = 1.0, pan: float = 0.0) -> None:
    s = int(round(start_sec * SR))
    if s >= len(buf):
        return
    st = pan_stereo(sig, pan) if sig.ndim == 1 else sig
    src_s = 0
    if s < 0:
        src_s = -s
        s = 0
    avail = min(len(buf) - s, len(st) - src_s)
    if avail <= 0:
        return
    buf[s : s + avail] += st[src_s : src_s + avail] * gain


def fft_filter(x: np.ndarray, lo_hz: float = 0.0, hi_hz: float = SR * 0.5, order: int = 4) -> np.ndarray:
    n = len(x)
    if n == 0:
        return x
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec = np.fft.rfft(x)
    mask = np.ones_like(freqs)
    if lo_hz > 0.0:
        mask *= 1.0 / np.sqrt(1.0 + (lo_hz / np.maximum(freqs, 1e-3)) ** order)
    if hi_hz < SR * 0.5:
        mask *= 1.0 / np.sqrt(1.0 + (freqs / hi_hz) ** order)
    return np.fft.irfft(spec * mask, n=n)


def fft_formant_bank(x: np.ndarray, formants: list[tuple[float, float, float]]) -> np.ndarray:
    """Parallel resonant formant filter bank in frequency domain.
    formants: list of (center_hz, q_factor, gain).
    """
    n = len(x)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec = np.fft.rfft(x)
    resp = np.zeros_like(freqs)
    for fc, q, g in formants:
        bw = max(fc / max(q, 0.5), 15.0)
        # 2nd-order resonant bandpass magnitude response
        resp += g / np.sqrt(1.0 + ((freqs - fc) / (0.5 * bw)) ** 2)
    # Gentle DC cut
    resp *= 1.0 / np.sqrt(1.0 + (85.0 / np.maximum(freqs, 1e-3)) ** 4)
    return np.fft.irfft(spec * resp, n=n)


def svf_filter_sweep(x: np.ndarray, cutoff_arr: np.ndarray, q: float = 1.2, mode: str = "lp") -> np.ndarray:
    """Time-varying Chamberlin State-Variable Filter (block-safe stable for sweeps)."""
    n = len(x)
    y = np.zeros(n, dtype=np.float64)
    low = 0.0
    band = 0.0
    damp = 1.0 / max(q, 0.5)
    # Clamp cutoff to stable SVF range (< SR/4.5)
    f_arr = 2.0 * np.sin(np.pi * np.clip(cutoff_arr, 30.0, SR * 0.22) / SR)
    for i in range(n):
        f = f_arr[i]
        low = low + f * band
        high = x[i] - low - damp * band
        band = f * high + band
        if mode == "lp":
            y[i] = low
        elif mode == "bp":
            y[i] = band
        else:
            y[i] = high
    return y


def dc_block(stereo: np.ndarray, hp_hz: float = 22.0) -> np.ndarray:
    if stereo.ndim == 1:
        return fft_filter(stereo, lo_hz=hp_hz, hi_hz=SR * 0.5, order=2)
    out = np.empty_like(stereo)
    for ch in range(stereo.shape[1]):
        out[:, ch] = fft_filter(stereo[:, ch], lo_hz=hp_hz, hi_hz=SR * 0.5, order=2)
    return out


def fade_edges(stereo: np.ndarray, fade_in_s: float = 0.002, fade_out_s: float = 0.015) -> np.ndarray:
    out = stereo.copy()
    n = len(out)
    fi = min(int(fade_in_s * SR), n // 4)
    fo = min(int(fade_out_s * SR), n // 3)
    if fi > 1:
        ramp = np.linspace(0.0, 1.0, fi)
        out[:fi] *= ramp[:, None] if out.ndim == 2 else ramp
    if fo > 1:
        ramp = np.linspace(1.0, 0.0, fo)
        out[-fo:] *= ramp[:, None] if out.ndim == 2 else ramp
    return out


def peak_soft_limit(stereo: np.ndarray, drive: float = 1.25) -> np.ndarray:
    """Peak-aware gentle tape/tube limiter (prevents accidental brickwall crushing)."""
    peak = float(np.max(np.abs(stereo)))
    if peak <= 1e-9:
        return stereo
    normed = stereo / peak
    return np.tanh(normed * drive) / np.tanh(drive)


def stereo_reverb_custom(
    stereo: np.ndarray,
    wet: float = 0.28,
    decay: float = 0.55,
    ir_sec: float = 1.85,
    lp_hz: float = 3600.0,
    hp_hz: float = 140.0,
    seed: int = 77,
    predelay_ms: float = 12.0,
) -> np.ndarray:
    """Lush stereo multi-tap cavern/cathedral convolution reverb with unit L2 energy."""
    if stereo.ndim == 1:
        stereo = np.stack([stereo, stereo], axis=-1)
    ir_len = int(SR * ir_sec)
    rng = np.random.default_rng(seed)
    t = np.arange(ir_len) / SR
    ir = np.zeros((ir_len, 2), dtype=np.float64)
    pd = predelay_ms / 1000.0
    taps = [
        (0.015 + pd, 0.44, -0.58), (0.027 + pd, 0.39, 0.60),
        (0.041 + pd, 0.33, -0.40), (0.059 + pd, 0.29, 0.44),
        (0.081 + pd, 0.23, -0.28), (0.111 + pd, 0.18, 0.32),
        (0.149 + pd, 0.13, -0.50), (0.193 + pd, 0.10, 0.50),
    ]
    for dt, amp, p in taps:
        idx = int(dt * SR)
        if idx < ir_len:
            ir[idx, 0] += amp * np.cos((p + 1.0) * 0.25 * np.pi)
            ir[idx, 1] += amp * np.sin((p + 1.0) * 0.25 * np.pi)
    t_pd = np.maximum(0.0, t - pd)
    tau = 0.22 + decay * 0.52
    env = np.where(t >= pd, np.exp(-t_pd / tau) * (1.0 - np.exp(-t_pd / 0.028)), 0.0)
    for ch in range(2):
        tail = rng.standard_normal(ir_len) * env
        tail = fft_filter(tail, lo_hz=hp_hz, hi_hz=lp_hz, order=4)
        # Scale diffuse tail relative to early reflections
        tail_l2 = float(np.sqrt(np.sum(tail ** 2)))
        if tail_l2 > 1e-9:
            tail *= 0.85 / tail_l2
        ir[:, ch] += tail
        # Normalize total channel IR to ~1.15 L2 energy so wet ratio is clean & transparent
        ch_l2 = float(np.sqrt(np.sum(ir[:, ch] ** 2)))
        if ch_l2 > 1e-9:
            ir[:, ch] *= 1.15 / ch_l2

    n_fft = 1 << int(np.ceil(np.log2(len(stereo) + ir_len)))
    out = np.zeros_like(stereo)
    for ch in range(2):
        conv = np.fft.irfft(
            np.fft.rfft(stereo[:, ch], n_fft) * np.fft.rfft(ir[:, ch], n_fft),
            n_fft,
        )[: len(stereo)]
        out[:, ch] = stereo[:, ch] * (1.0 - wet * 0.25) + conv * wet
    return out


def save_wav(filename: str, stereo: np.ndarray, peak_db: float = -1.0, do_dc_block: bool = True) -> None:
    if stereo.ndim == 1:
        stereo = np.stack([stereo, stereo], axis=-1)
    if do_dc_block and len(stereo) > 256:
        stereo = dc_block(stereo, hp_hz=18.0)
    peak = float(np.max(np.abs(stereo)))
    if peak > 1e-9:
        target = 10.0 ** (peak_db / 20.0)
        stereo = stereo * (target / peak)
    stereo = np.clip(stereo, -0.999, 0.999)
    pcm = (stereo * 32767.0).astype(np.int16)
    path = os.path.join(OUT_DIR, filename)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def save_ogg(name_base: str, stereo: np.ndarray, peak_db: float = -2.8) -> None:
    if stereo.ndim == 1:
        stereo = np.stack([stereo, stereo], axis=-1)
    stereo = dc_block(stereo, hp_hz=24.0)
    peak = float(np.max(np.abs(stereo)))
    if peak > 1e-9:
        stereo = stereo * ((10.0 ** (peak_db / 20.0)) / peak)
    stereo = np.clip(stereo, -0.999, 0.999)
    pcm = (stereo * 32767.0).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp_wav = tf.name
    try:
        with wave.open(tmp_wav, "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(pcm.tobytes())
        out_ogg = os.path.join(OUT_DIR, f"{name_base}.ogg")
        subprocess.run(["oggenc", "-Q", "-q", "5", "-o", out_ogg, tmp_wav], check=True)
    finally:
        if os.path.exists(tmp_wav):
            os.remove(tmp_wav)


def render_seamless_loop(
    loop_dur: float,
    builder: Callable[[np.ndarray, float], None],
    wet: float = 0.36,
    decay: float = 0.65,
    lp_hz: float = 3400.0,
    seed: int = 77,
    post_mix: Callable[[np.ndarray, float], None] | None = None,
) -> np.ndarray:
    """Renders 2 full cycles + reverb tail and slices cycle 2 for clickless seamless looping."""
    total = loop_dur * 2.0 + 2.2
    buf = np.zeros((int(SR * total), 2), dtype=np.float64)
    for cyc in range(2):
        builder(buf, cyc * loop_dur)
    rv = stereo_reverb_custom(buf, wet=wet, decay=decay, ir_sec=2.0, lp_hz=lp_hz, seed=seed)
    if post_mix is not None:
        post_mix(rv, loop_dur)
    si = int(round(loop_dur * SR))
    ll = int(round(loop_dur * SR))
    loop = rv[si : si + ll].copy()
    # 20ms equal-power crossfade from post-cycle-2 continuation into cycle-2 start
    # so loop[-1] -> loop[0] is phase-continuous with virtually zero seam click.
    cf = int(0.020 * SR)
    theta = np.linspace(0.0, 0.5 * np.pi, cf)[:, None]
    loop[:cf] = loop[:cf] * np.sin(theta) + rv[si + ll : si + ll + cf] * np.cos(theta)
    return loop


# =============================================================================
# Upgraded Studio Instrument Synthesizers
# =============================================================================

def synth_nylon_harp(freq: float, dur: float, warmth: float = 0.65, rng: np.random.Generator | None = None) -> np.ndarray:
    """Warm plucked nylon / Celtic harp with wooden body resonance & zero harsh zip."""
    if rng is None:
        rng = np.random.default_rng(int(freq * 100) + 7)
    n = int(SR * dur)
    delay = max(2, int(round(SR / freq)))
    # Smooth plucked string excitation (triangular + warmly filtered noise)
    raw = rng.standard_normal(delay)
    raw -= np.mean(raw)
    # Multi-pass smoothing removes raw Karplus-Strong high-frequency hiss
    passes = max(2, int(round(3 + warmth * 7)))
    buf = raw.copy()
    for _ in range(passes):
        buf = 0.25 * np.roll(buf, -1) + 0.50 * buf + 0.25 * np.roll(buf, 1)
    # Add pure plucked fundamental seed for warmth & pitch stability
    ph_init = np.linspace(0.0, 2.0 * np.pi, delay, endpoint=False)
    buf = buf * 0.62 + np.sin(ph_init) * 0.42 + np.sin(2.0 * ph_init) * 0.14

    out = np.zeros(n, dtype=np.float64)
    damp = 0.9968 if freq < 350 else (0.9956 if freq < 700 else 0.9935)
    ring = buf.copy()
    idx = 0
    for i in range(n):
        nxt = (idx + 1) % delay
        val = ring[idx]
        out[i] = val
        ring[idx] = damp * (0.50 * val + 0.50 * ring[nxt])
        idx = nxt

    t = np.arange(n) / SR
    atk = np.clip(t / 0.004, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.06, 0.0, 1.0)
    sig = out * atk * rel
    # Warm wooden harp soundbox low-pass
    return fft_filter(sig, lo_hz=70.0, hi_hz=min(4200.0, freq * 7.5), order=4)


def synth_warm_ocarina(freq: float, dur: float, vibrato: float = 0.0075, seed: int = 0) -> np.ndarray:
    """Velvety hollow wooden ocarina / alto recorder — zero shrillness or continuous hiss."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    rng = np.random.default_rng(int(freq * 19) + seed)
    # Subtle expressive pitch scoop on note onset (+ warm vibrato after 180ms)
    scoop = 1.0 - 0.012 * np.exp(-t / 0.025)
    vib_env = np.clip((t - 0.18) / 0.28, 0.0, 1.0)
    inst_freq = freq * scoop * (1.0 + vibrato * vib_env * np.sin(2.0 * np.pi * 4.9 * t))
    phase = 2.0 * np.pi * np.cumsum(inst_freq) / SR
    # Warm hollow woodwind harmonics (dominant fundamental, gentle 2nd, whisper 3rd)
    tone = (
        1.00 * np.sin(phase)
        + 0.13 * np.sin(2.0 * phase + 0.25)
        + 0.03 * np.sin(3.0 * phase)
    )
    # Gentle wooden breath onset chiff ONLY (decays in 28ms, no nagging continuous noise!)
    breath = fft_filter(rng.standard_normal(n), lo_hz=max(500.0, freq * 1.1), hi_hz=min(2800.0, freq * 3.5), order=4)
    chiff = breath * np.exp(-t / 0.026) * 0.11
    # Smooth lyrical envelope
    atk = np.clip(t / 0.065, 0.0, 1.0) ** 1.3
    rel = np.clip((dur - t) / 0.11, 0.0, 1.0) ** 1.2
    swell = 0.88 + 0.12 * np.sin(np.minimum(t / max(dur, 0.12), 1.0) * np.pi)
    sig = (tone + chiff) * atk * rel * swell
    return fft_filter(sig, lo_hz=120.0, hi_hz=3400.0, order=4)


def synth_warm_strings(freq: float, dur: float, bright_hz: float = 1500.0) -> np.ndarray:
    """Velvety 3-voice detuned bowed cello / strings pad (stereo!)."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), dtype=np.float64)
    voices = [(-0.0022, -0.35, 0.0), (0.0, 0.0, 1.1), (0.0024, 0.35, 2.4)]
    for det, pan, ph0 in voices:
        vib = 1.0 + 0.003 * np.clip((t - 0.3) / 0.4, 0.0, 1.0) * np.sin(2.0 * np.pi * (4.3 + det * 100) * t + ph0)
        ph = 2.0 * np.pi * np.cumsum(freq * (1.0 + det) * vib) / SR + ph0
        v = (
            0.85 * np.sin(ph)
            + 0.44 * np.sin(2.0 * ph)
            + 0.22 * np.sin(3.0 * ph)
            + 0.11 * np.sin(4.0 * ph)
            + 0.05 * np.sin(5.0 * ph)
        )
        out += pan_stereo(v, pan) * 0.36
    atk = np.clip(t / 0.32, 0.0, 1.0) ** 1.3
    rel = np.clip((dur - t) / 0.36, 0.0, 1.0) ** 1.2
    out *= (atk * rel)[:, None]
    for ch in range(2):
        out[:, ch] = fft_filter(out[:, ch], lo_hz=45.0, hi_hz=bright_hz, order=4)
    return out


def synth_deep_frame_drum(accent: bool = True) -> np.ndarray:
    """Warm, deep, muffled bodhran heartbeat (zero harsh skin slap)."""
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n) / SR
    rng = np.random.default_rng(101 if accent else 202)
    f0 = 96.0 if accent else 118.0
    f_end = 52.0 if accent else 66.0
    freq = f_end + (f0 - f_end) * np.exp(-t / 0.048)
    body = np.sin(2.0 * np.pi * np.cumsum(freq) / SR) * np.exp(-t / 0.12)
    skin = fft_filter(rng.standard_normal(n), lo_hz=120.0, hi_hz=520.0, order=4) * np.exp(-t / 0.018) * 0.22
    atk = np.clip(t / 0.005, 0.0, 1.0)
    return fft_filter((body + skin) * atk, lo_hz=38.0, hi_hz=480.0, order=4) * (0.85 if accent else 0.48)


def synth_celesta(freq: float, dur: float, shimmer: float = 0.35) -> np.ndarray:
    """Warm crystalline celesta / glass-bar chime — soothing, zero piercing buzz."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Smooth mallet attack (6ms) + warm celesta bar partials
    atk = np.clip(t / 0.006, 0.0, 1.0)
    sig = (
        0.92 * np.sin(2.0 * np.pi * freq * t) * np.exp(-t / (dur * 0.46))
        + 0.24 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.26))
        + shimmer * 0.12 * np.sin(2.0 * np.pi * freq * 3.0 * t) * np.exp(-t / (dur * 0.14))
        + 0.14 * np.sin(2.0 * np.pi * freq * 0.5 * t) * np.exp(-t / (dur * 0.50))  # warm octave body
    )
    rel = np.clip((dur - t) / 0.05, 0.0, 1.0)
    return sig * atk * rel


def synth_brass_horn(
    freq: float,
    dur: float,
    brightness: float = 1.0,
    scoop_cents: float = -35.0,
    section: bool = True,
) -> np.ndarray:
    """Rich expressive orchestral brass / herald horn with lip-reed harmonic bloom."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    voices = [(-0.0025, -0.22, 0.0), (0.0, 0.0, 0.7), (0.0028, 0.22, 1.9)] if section else [(0.0, 0.0, 0.0)]
    out = np.zeros((n, 2), dtype=np.float64)
    scoop_ratio = 2.0 ** (scoop_cents / 1200.0)
    pitch_env = 1.0 + (scoop_ratio - 1.0) * np.exp(-t / 0.032)
    vib_env = np.clip((t - 0.16) / 0.22, 0.0, 1.0)
    # Brass harmonic bloom: upper harmonics rise slower than fundamental
    bloom = np.clip(t / 0.055, 0.0, 1.0) ** 1.4
    atk = np.clip(t / 0.022, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.09, 0.0, 1.0)
    amp_env = atk * rel * (0.90 + 0.10 * np.exp(-t / 0.18))

    max_h = min(11, int((SR * 0.40) / max(freq, 40.0)))
    for det, pan, ph0 in voices:
        vib = 1.0 + 0.0045 * vib_env * np.sin(2.0 * np.pi * (5.2 + det * 80) * t + ph0)
        ph = 2.0 * np.pi * np.cumsum(freq * (1.0 + det) * pitch_env * vib) / SR + ph0
        v = np.zeros(n, dtype=np.float64)
        for h in range(1, max_h + 1):
            # Brass spectral envelope peaks around harmonics 2-4 and rolls off smoothly
            w = (1.0 / (h ** 0.75)) * (1.15 if 2 <= h <= 4 else 1.0)
            h_env = 1.0 if h <= 2 else (0.25 + 0.75 * bloom * brightness)
            v += w * h_env * np.sin(h * ph)
        out += pan_stereo(v * amp_env, pan) * (1.0 / len(voices))

    for ch in range(2):
        out[:, ch] = fft_filter(out[:, ch], lo_hz=65.0, hi_hz=2600.0 + 1800.0 * brightness, order=4)
    return peak_soft_limit(out, 1.15)


def synth_choir_pad(freqs: list[float], dur: float) -> np.ndarray:
    """Lush ethereal 'Ah/Ooh' vocal choir chord pad via formant-filtered ensemble."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), dtype=np.float64)
    formants = [(540.0, 5.5, 1.0), (1180.0, 6.5, 0.65), (2550.0, 8.0, 0.28)]
    for fi, f0 in enumerate(freqs):
        for di, det in enumerate([-0.0035, 0.0035]):
            ph0 = fi * 1.3 + di * 2.1
            vib = 1.0 + 0.005 * np.sin(2.0 * np.pi * (4.6 + fi * 0.17) * t + ph0)
            ph = 2.0 * np.pi * np.cumsum(f0 * (1.0 + det) * vib) / SR + ph0
            # Band-limited saw-like vocal excitation
            v = np.zeros(n, dtype=np.float64)
            for h in range(1, min(14, int(3600.0 / max(f0, 80.0)))):
                v += (1.0 / h) * np.sin(h * ph)
            pan = -0.45 + 0.90 * ((fi + 0.5 * di) / max(len(freqs), 1))
            out += pan_stereo(v, pan) * (0.28 / len(freqs))
    for ch in range(2):
        out[:, ch] = fft_formant_bank(out[:, ch], formants)
    atk = np.clip(t / 0.28, 0.0, 1.0) ** 1.3
    rel = np.clip((dur - t) / 0.45, 0.0, 1.0) ** 1.2
    return out * (atk * rel)[:, None]


def synth_coin_hit(f0: float, dur: float, rng: np.random.Generator, brightness: float = 1.0) -> np.ndarray:
    """Realistic metallic gold coin clink with inharmonic coin modes & impact click."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Gold coin vibrational modes (circular plate / disc partial ratios)
    modes = [
        (1.000, 0.85, 0.095),
        (1.482, 0.58, 0.068),
        (2.085, 0.42 * brightness, 0.045),
        (2.740, 0.26 * brightness, 0.028),
        (3.490, 0.14 * brightness, 0.016),
    ]
    sig = np.zeros(n, dtype=np.float64)
    for ratio, amp, tau in modes:
        f = f0 * ratio
        if f < SR * 0.44:
            # Slight shimmer beating on primary modes
            sig += amp * np.sin(2.0 * np.pi * f * t + rng.uniform(0, 2 * np.pi)) * np.exp(-t / tau)
    # Crisp metallic edge impact transient (2ms)
    click = fft_filter(rng.standard_normal(n), lo_hz=3200.0, hi_hz=11500.0, order=4) * np.exp(-t / 0.0022) * 0.55
    atk = np.clip(t / 0.0008, 0.0, 1.0)
    return (sig + click) * atk


def synth_goblin_syllable(
    f_start: float,
    f_end: float,
    dur: float,
    rng: np.random.Generator,
    formants: list[tuple[float, float, float]] | None = None,
    rasp: float = 0.28,
) -> np.ndarray:
    """Synthesizes a mischievous raspy goblin vocal syllable via formant-filtered glottal pulses."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Cheeky curved pitch contour + gritty vocal-fry jitter
    u = t / max(dur, 1e-4)
    pitch = f_start + (f_end - f_start) * (u ** 1.35)
    pitch *= 1.0 + 0.045 * np.sin(2.0 * np.pi * 34.0 * t) + 0.018 * np.sin(2.0 * np.pi * 61.0 * t)
    ph = 2.0 * np.pi * np.cumsum(pitch) / SR

    # Glottal buzz (rich sawtooth harmonics + raspy throat amplitude modulation)
    glottal = np.zeros(n, dtype=np.float64)
    for h in range(1, 15):
        glottal += (1.0 / (h ** 0.72)) * np.sin(h * ph)
    # Gritty vocal fry / subharmonic rasp
    glottal *= 1.0 - rasp * 0.45 * (0.5 + 0.5 * np.sin(2.0 * np.pi * 42.0 * t))
    glottal = asym_saturate(glottal * 0.55, drive=1.9)
    # Add breathy throat aspiration before vocal tract filter
    breath = fft_filter(rng.standard_normal(n), lo_hz=900.0, hi_hz=4800.0, order=2) * (0.20 + rasp * 0.35)
    source = glottal + breath

    if formants is None:
        # Nasal sneaky goblin "heh" vowel formants
        formants = [(680.0, 5.5, 1.0), (1920.0, 6.8, 0.92), (3050.0, 7.5, 0.52)]
    vocal = fft_formant_bank(source, formants)

    atk = np.clip(t / 0.011, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.028, 0.0, 1.0)
    env = atk * rel * (0.65 + 0.35 * np.sin(np.pi * u))
    return peak_soft_limit(vocal * env, 1.25)


def synth_water_droplet(f_start: float, sweep_ratio: float, dur: float, rng: np.random.Generator) -> np.ndarray:
    """Physically accurate underground cavern water drop (Minnaert upward bubble bloop)."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Upward exponential pitch sweep characteristic of collapsing air bubble on water surface
    f_end = f_start * sweep_ratio
    freq = f_start + (f_end - f_start) * (1.0 - np.exp(-t / (dur * 0.42)))
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    # Pure liquid resonance + whisper of 2nd harmonic
    drop = (np.sin(phase) + 0.10 * np.sin(2.0 * phase)) * np.exp(-t / (dur * 0.32))
    # Tiny 2ms liquid surface tension plip
    plip = fft_filter(rng.standard_normal(n), lo_hz=1800.0, hi_hz=5500.0, order=4) * np.exp(-t / 0.002) * 0.12
    atk = np.clip(t / 0.0025, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.008, 0.0, 1.0)
    return (drop + plip) * atk * rel


def synth_cathedral_bell(prime_hz: float, dur: float, rng: np.random.Generator) -> np.ndarray:
    """Authentic dark bronze cathedral funeral bell (hum, prime, minor-3rd tierce, quint, nominal)."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Classic European church bell modal ratios
    partials = [
        (0.500, 0.52, dur * 0.72),  # Hum (octave below)
        (1.000, 0.75, dur * 0.52),  # Prime
        (1.183, 0.46, dur * 0.40),  # Minor third (tierce — gives solemn funeral color!)
        (1.500, 0.30, dur * 0.32),  # Quint
        (2.000, 0.42, dur * 0.25),  # Nominal
        (2.514, 0.18, dur * 0.16),  # Decime
        (3.011, 0.12, dur * 0.11),  # Twelfth
    ]
    out = np.zeros((n, 2), dtype=np.float64)
    for ratio, amp, tau in partials:
        f = prime_hz * ratio
        # Slight stereo beating between L/R modes like real cast bronze bells
        beat_hz = 0.55 + ratio * 0.22
        l_sig = np.sin(2.0 * np.pi * f * t) * (1.0 + 0.14 * np.cos(2.0 * np.pi * beat_hz * t))
        r_sig = np.sin(2.0 * np.pi * (f + 0.35) * t + 0.4) * (1.0 + 0.14 * np.sin(2.0 * np.pi * beat_hz * t))
        env = np.exp(-t / tau)
        out[:, 0] += l_sig * env * amp
        out[:, 1] += r_sig * env * amp
    # Heavy bronze clapper impact
    clapper = fft_filter(rng.standard_normal(n), lo_hz=300.0, hi_hz=2600.0, order=4) * np.exp(-t / 0.014) * 0.42
    out += pan_stereo(clapper, 0.0)
    atk = np.clip(t / 0.004, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.12, 0.0, 1.0)
    return out * (atk * rel)[:, None]


def synth_anvil_strike(dur: float, rng: np.random.Generator, pitch_scale: float = 1.0, velocity: float = 1.0) -> np.ndarray:
    """Authentic heavy blacksmith hammer-on-anvil THUNG with iron body & bell partials."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    # 1. Steel-on-steel crisp hammer impact click
    click = fft_filter(rng.standard_normal(n), lo_hz=1800.0, hi_hz=9200.0, order=4) * np.exp(-t / 0.0055) * 0.80
    # 2. Heavy iron anvil mass thump (chest weight!)
    thump_f = 195.0 * np.exp(-t / 0.022) + 78.0
    thump = np.sin(2.0 * np.pi * np.cumsum(thump_f) / SR) * np.exp(-t / 0.065) * 0.72
    # 3. Authentic inharmonic iron-anvil ringing bell partials (~680, 1420, 2380, 3910, 5600 Hz)
    partials = [
        (345.0,  0.42, 0.24),
        (680.0,  0.76, 0.34),
        (1420.0, 0.62, 0.26),
        (2380.0, 0.44, 0.18),
        (3910.0, 0.26, 0.10),
        (5600.0, 0.14, 0.055),
    ]
    out = np.zeros((n, 2), dtype=np.float64)
    # Physical slight pitch sag on impact
    flex = 1.0 + 0.018 * np.exp(-t / 0.009)
    for f_base, amp, tau in partials:
        f = f_base * pitch_scale
        ph_l = 2.0 * np.pi * np.cumsum(f * flex) / SR
        ph_r = 2.0 * np.pi * np.cumsum((f + 1.8) * flex) / SR + 0.5
        env = np.exp(-t / (tau * (0.85 + 0.25 * velocity)))
        out[:, 0] += np.sin(ph_l) * env * amp
        out[:, 1] += np.sin(ph_r) * env * amp
    out += pan_stereo(click + thump, 0.0)
    atk = np.clip(t / 0.0012, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.06, 0.0, 1.0)
    return peak_soft_limit(out * (atk * rel)[:, None], 1.2) * velocity


def synth_pipe_organ(
    freqs: list[float],
    dur: float,
    bright_hz: float = 2500.0,
    rng: np.random.Generator | None = None,
) -> np.ndarray:
    """Towering gothic cathedral pipe organ chord (16' sub-bourdon + 8' principal + 4' + 2-2/3' + 2')."""
    if rng is None:
        rng = np.random.default_rng(7001)
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), dtype=np.float64)
    # Pipe stops: (harmonic_ratio, amplitude, pan_spread)
    stops = [
        (0.5, 0.42, 0.0),   # 16' Sub-bourdon foundation
        (1.0, 0.85, -0.15), # 8' Principal
        (2.0, 0.48,  0.18), # 4' Octave
        (3.0, 0.22, -0.28), # 2-2/3' Nazard (classic cathedral shimmer)
        (4.0, 0.16,  0.28), # 2' Superoctave
        (6.0, 0.07,  0.0),  # Mixture sparkle (kept warm!)
    ]
    for fi, f0 in enumerate(freqs):
        base_pan = -0.42 + 0.84 * (fi / max(len(freqs) - 1, 1)) if len(freqs) > 1 else 0.0
        for ratio, amp, sp in stops:
            f = f0 * ratio
            if f > SR * 0.40 or f < 28.0:
                continue
            # Real organ pipes have gentle natural pitch micro-detune between left/right chests
            ph_l = 2.0 * np.pi * (f * 0.9992) * t + fi * 0.7
            ph_r = 2.0 * np.pi * (f * 1.0008) * t + fi * 1.3 + 0.5
            pan = float(np.clip(base_pan + sp * 0.45, -0.85, 0.85))
            angle = (pan + 1.0) * 0.25 * np.pi
            w = amp / max(len(freqs), 1)
            out[:, 0] += np.sin(ph_l) * w * np.cos(angle)
            out[:, 1] += np.sin(ph_r) * w * np.sin(angle)
    # Authentic gentle organ pipe wind-chiff onset (decays in 45ms)
    chiff_l = fft_filter(rng.standard_normal(n), lo_hz=600.0, hi_hz=2600.0, order=4) * np.exp(-t / 0.045) * 0.08
    chiff_r = fft_filter(rng.standard_normal(n), lo_hz=600.0, hi_hz=2600.0, order=4) * np.exp(-t / 0.045) * 0.08
    out[:, 0] += chiff_l
    out[:, 1] += chiff_r
    atk = np.clip(t / 0.065, 0.0, 1.0) ** 1.15
    rel = np.clip((dur - t) / 0.16, 0.0, 1.0) ** 1.15
    out *= (atk * rel)[:, None]
    for ch in range(2):
        out[:, ch] = fft_filter(out[:, ch], lo_hz=36.0, hi_hz=bright_hz, order=4)
    return peak_soft_limit(out, 1.15)


def synth_war_timpani(
    freq: float,
    dur: float = 0.65,
    accent: float = 1.0,
    rng: np.random.Generator | None = None,
) -> np.ndarray:
    """Thunderous orchestral war-timpani with pitched kettle flex & felt mallet thump."""
    if rng is None:
        rng = np.random.default_rng(int(freq * 31) + 9)
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Kettlehead tension flex on strike
    f_inst = freq * (1.0 + 0.20 * np.exp(-t / 0.022))
    ph = 2.0 * np.pi * np.cumsum(f_inst) / SR
    # Kettle drum modal partials (1.00 fundamental, 1.50 fifth, 1.98 octave)
    body = (
        1.00 * np.sin(ph) * np.exp(-t / (dur * 0.44))
        + 0.36 * np.sin(1.50 * ph + 0.3) * np.exp(-t / (dur * 0.22))
        + 0.20 * np.sin(1.98 * ph + 0.7) * np.exp(-t / (dur * 0.12))
    )
    mallet = fft_filter(rng.standard_normal(n), lo_hz=70.0, hi_hz=680.0, order=4) * np.exp(-t / 0.018) * 0.55
    atk = np.clip(t / 0.003, 0.0, 1.0)
    rel = np.clip((dur - t) / 0.08, 0.0, 1.0)
    sig = peak_soft_limit((body + mallet) * atk * rel, 1.30)
    return fft_filter(sig, lo_hz=32.0, hi_hz=900.0, order=4) * accent


def synth_spiccato_string(
    freq: float,
    dur: float,
    bright_hz: float = 2200.0,
    rng: np.random.Generator | None = None,
) -> np.ndarray:
    """Urgent articulate orchestral spiccato cello/viola/violin ostinato stroke (stereo)."""
    if rng is None:
        rng = np.random.default_rng(int(freq * 17) + 3)
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), dtype=np.float64)
    voices = [(-0.0028, -0.28, 0.0), (0.0026, 0.28, 1.4)]
    max_h = min(9, int((SR * 0.38) / max(freq, 45.0)))
    for det, pan, ph0 in voices:
        ph = 2.0 * np.pi * freq * (1.0 + det) * t + ph0
        v = np.zeros(n, dtype=np.float64)
        for h in range(1, max_h + 1):
            v += (1.0 / (h ** 0.92)) * np.sin(h * ph)
        out += pan_stereo(v, pan) * 0.48
    # Rosin bow-bite attack transient
    rosin = fft_filter(rng.standard_normal(n), lo_hz=900.0, hi_hz=3400.0, order=4) * np.exp(-t / 0.014) * 0.22
    out += pan_stereo(rosin, 0.0)
    atk = np.clip(t / 0.012, 0.0, 1.0)
    env = atk * np.exp(-t / max(dur * 0.48, 0.055)) * np.clip((dur - t) / 0.025, 0.0, 1.0)
    out *= env[:, None]
    for ch in range(2):
        out[:, ch] = fft_filter(out[:, ch], lo_hz=50.0, hi_hz=bright_hz, order=4)
    return out


def synth_legato_violin(
    freq: float,
    dur: float,
    vibrato: float = 0.0085,
    bright_hz: float = 2900.0,
    seed: int = 0,
) -> np.ndarray:
    """Soaring expressive orchestral legato violin/cello lead — warm woody body, zero harsh fizz."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    rng = np.random.default_rng(int(freq * 23) + seed)
    # Expressive bow scoop & delayed lyrical vibrato
    scoop = 1.0 - 0.010 * np.exp(-t / 0.040)
    vib_env = np.clip((t - 0.14) / 0.26, 0.0, 1.0)
    out = np.zeros((n, 2), dtype=np.float64)
    voices = [(-0.0018, -0.22, 0.0), (0.0019, 0.22, 1.7)]
    max_h = min(10, int((SR * 0.36) / max(freq, 65.0)))
    for det, pan, ph0 in voices:
        vib = 1.0 + vibrato * vib_env * np.sin(2.0 * np.pi * (5.3 + det * 90) * t + ph0)
        ph = 2.0 * np.pi * np.cumsum(freq * (1.0 + det) * scoop * vib) / SR + ph0
        v = np.zeros(n, dtype=np.float64)
        for h in range(1, max_h + 1):
            w = 1.0 / (h ** 1.05)
            v += w * np.sin(h * ph)
        out += pan_stereo(v, pan) * 0.45
    # Subtle wooden violin resonance formants mixed smoothly with warm low-passed tone
    body_fmts = [(460.0, 3.2, 0.85), (1080.0, 4.0, 0.65), (2250.0, 4.8, 0.35)]
    for ch in range(2):
        warm = fft_filter(out[:, ch], lo_hz=85.0, hi_hz=bright_hz, order=4)
        res = fft_formant_bank(out[:, ch], body_fmts)
        out[:, ch] = warm * 0.65 + res * 0.35
    # Whisper of soft bow onset
    bow = fft_filter(rng.standard_normal(n), lo_hz=1100.0, hi_hz=3200.0, order=4) * np.exp(-t / 0.032) * 0.07
    out += pan_stereo(bow, 0.0)
    atk = np.clip(t / 0.085, 0.0, 1.0) ** 1.25
    rel = np.clip((dur - t) / 0.14, 0.0, 1.0) ** 1.2
    swell = 0.86 + 0.14 * np.sin(np.minimum(t / max(dur, 0.15), 1.0) * np.pi)
    return out * (atk * rel * swell)[:, None]


def synth_clockwork_tick(accent: bool = True, rng: np.random.Generator | None = None) -> np.ndarray:
    """Crisp mechanical quarry clockwork escapement tick-tock (brass gear snap + hollow click)."""
    if rng is None:
        rng = np.random.default_rng(811 if accent else 812)
    dur = 0.055
    n = int(SR * dur)
    t = np.arange(n) / SR
    f1 = 2480.0 if accent else 1920.0
    f2 = 4120.0 if accent else 3260.0
    snap = fft_filter(rng.standard_normal(n), lo_hz=1800.0, hi_hz=7200.0, order=4) * np.exp(-t / 0.0032) * 0.72
    gear = (
        0.75 * np.sin(2.0 * np.pi * f1 * t) * np.exp(-t / 0.009)
        + 0.45 * np.sin(2.0 * np.pi * f2 * t) * np.exp(-t / 0.0055)
        + 0.30 * np.sin(2.0 * np.pi * (f1 * 0.38) * t) * np.exp(-t / 0.014)
    )
    atk = np.clip(t / 0.0007, 0.0, 1.0)
    return peak_soft_limit((snap + gear) * atk, 1.2) * (0.72 if accent else 0.52)


def synth_crystal_marimba(
    freq: float,
    dur: float,
    rng: np.random.Generator | None = None,
    metallic: float = 0.38,
) -> np.ndarray:
    """Resonant pyrite/crystal stone-marimba bar with warm mallet thock & crystalline overtones."""
    if rng is None:
        rng = np.random.default_rng(int(freq * 13) + 5)
    n = int(SR * dur)
    t = np.arange(n) / SR
    atk = np.clip(t / 0.0025, 0.0, 1.0)
    # Marimba + crystalline mineral bar partials (1.0, 2.756 bar mode, 4.0 octave-2)
    sig = (
        0.95 * np.sin(2.0 * np.pi * freq * t) * np.exp(-t / (dur * 0.38))
        + metallic * 0.42 * np.sin(2.0 * np.pi * freq * 2.756 * t) * np.exp(-t / (dur * 0.16))
        + 0.28 * np.sin(2.0 * np.pi * freq * 4.0 * t) * np.exp(-t / (dur * 0.11))
        + 0.18 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.24))
    )
    mallet = fft_filter(rng.standard_normal(n), lo_hz=900.0, hi_hz=4200.0, order=4) * np.exp(-t / 0.005) * 0.28
    rel = np.clip((dur - t) / 0.04, 0.0, 1.0)
    return fft_filter((sig + mallet) * atk * rel, lo_hz=90.0, hi_hz=4800.0, order=4)


def synth_lute_pluck(
    freq: float,
    dur: float,
    rng: np.random.Generator | None = None,
) -> np.ndarray:
    """Somber medieval wooden lute pluck (warmer, tighter body than Celtic harp)."""
    sig = synth_nylon_harp(freq, dur, warmth=0.78, rng=rng)
    n = len(sig)
    t = np.arange(n) / SR
    # Faster acoustic lute body damping + warm mid-wood box focus
    sig = sig * np.exp(-t / max(dur * 0.52, 0.18))
    return fft_filter(sig, lo_hz=85.0, hi_hz=min(2800.0, freq * 5.8), order=4)


def synth_chain_clank(rng: np.random.Generator) -> np.ndarray:
    """Heavy dark-fantasy iron chain rattle/clank accent for Vaelkor, the Chained Colossus."""
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), dtype=np.float64)
    links = [(0.00, 1180.0, -0.35, 0.65), (0.032, 1640.0, 0.30, 0.85), (0.068, 920.0, -0.18, 0.55)]
    for st, f0, pan, g in links:
        tl = np.arange(int(SR * 0.14)) / SR
        link = (
            np.sin(2.0 * np.pi * f0 * tl) * np.exp(-tl / 0.038) * 0.65
            + np.sin(2.0 * np.pi * (f0 * 1.73) * tl) * np.exp(-tl / 0.024) * 0.45
            + np.sin(2.0 * np.pi * (f0 * 2.89) * tl) * np.exp(-tl / 0.015) * 0.28
            + fft_filter(rng.standard_normal(len(tl)), lo_hz=1600.0, hi_hz=6200.0, order=4) * np.exp(-tl / 0.008) * 0.45
        ) * np.clip(tl / 0.001, 0.0, 1.0)
        mix_at(out, link, st, g, pan)
    return peak_soft_limit(out, 1.2)


# =============================================================================
# BGM OVERHAULS (2 Tracks)
# =============================================================================

def build_bgm_floor_1() -> None:
    """1. bgm_floor_1.ogg [REDO] — Atmospheric, inviting D Dorian Zelda-temple theme.
    Modeled after the tonal warmth, stereo lushness, reverb, and unhurried grace of Floor 6.
    """
    bpm = 92.0
    beat = 60.0 / bpm
    # 8 bars in 4/4 -> 20.87s seamless loop (sweet spot 18-24s!)
    chords = [
        ("D2", "A2", ["D3", "A3", "E4", "F4", "A4", "F4", "E4", "A3"]),  # Dm9
        ("G2", "D3", ["G3", "D4", "B3", "D4", "G4", "E4", "D4", "B3"]),  # G6
        ("C2", "G2", ["C3", "G3", "D4", "E4", "G4", "E4", "D4", "G3"]),  # Cadd9
        ("A1", "E2", ["A2", "E3", "G3", "C4", "E4", "C4", "G3", "E3"]),  # Am7
        ("F2", "C3", ["F3", "C4", "E4", "A4", "C5", "A4", "E4", "C4"]),  # Fmaj7
        ("G2", "D3", ["G3", "D4", "E4", "B4", "G4", "E4", "D4", "B3"]),  # G6
        ("E2", "B2", ["E3", "B3", "D4", "G4", "B4", "G4", "D4", "B3"]),  # Em7
        ("D2", "A2", ["D3", "A3", "E4", "F4", "A4", "E4", "D4", "A3"]),  # Dm9 home
    ]

    # Lyrical, singing hollow wooden ocarina melody in warm mid-register (A4-F5)
    # with generous rests so the temple harp & cello breathe naturally (ZERO nagging!)
    melody = [
        # Bars 1-2: Inviting Dorian call
        (0.5, 1.5, "A4"), (2.0, 1.0, "C5"), (3.0, 1.0, "D5"),
        (4.0, 2.0, "B4"), (6.0, 1.5, "G4"),
        # Bars 3-4: Gentle reflective answer (rest on beat 7.5-8.5)
        (8.5, 1.5, "E5"), (10.0, 1.0, "D5"), (11.0, 1.0, "C5"),
        (12.0, 2.75, "A4"),
        # Bars 5-6: Warm wondering lift
        (16.5, 1.5, "C5"), (18.0, 1.0, "E5"), (19.0, 1.0, "F5"),
        (20.0, 1.5, "E5"), (21.5, 0.5, "D5"), (22.0, 1.75, "B4"),
        # Bars 7-8: Peaceful Dorian resolution home
        (24.5, 1.5, "G4"), (26.0, 1.0, "A4"), (27.0, 1.0, "B4"),
        (28.0, 3.25, "D5"),
    ]

    loop_dur = len(chords) * 4.0 * beat
    rng = np.random.default_rng(1010)
    drum_hi = synth_deep_frame_drum(True)
    drum_lo = synth_deep_frame_drum(False)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, fifth, arp) in enumerate(chords):
            tb = base_t + bi * 4.0 * beat
            # Velvety low bowed cello / warm strings ensemble pad
            mix_at(buf, synth_warm_strings(note_freq(bass), 4.0 * beat + 0.35, bright_hz=1350.0), tb, 0.27, 0.0)
            mix_at(buf, synth_warm_strings(note_freq(fifth), 4.0 * beat + 0.30, bright_hz=1250.0), tb, 0.12, 0.0)

            # Warm plucked nylon/Celtic harp arpeggios (gentle stereo weave with Celtic shimmer)
            for si, nn in enumerate(arp):
                ts = tb + si * 0.5 * beat
                pan = -0.44 + 0.88 * (si / 7.0)
                vel = 0.27 if si in (0, 4) else 0.21
                mix_at(buf, synth_nylon_harp(note_freq(nn), 1.65, warmth=0.45, rng=rng), ts, vel, pan)

            # Subtle warm temple celesta harmonic every 2 bars (echoes Floor 6's magic!)
            if bi % 2 == 0:
                mix_at(buf, synth_celesta(note_freq(arp[4]) * 2.0, 1.9, shimmer=0.25), tb, 0.11, 0.34 if bi % 4 == 0 else -0.34)

            # Subtle deep muffled frame-drum pulse (warm heartbeat, NO shrill tambourine!)
            mix_at(buf, drum_hi, tb, 0.14, -0.06)
            mix_at(buf, drum_lo, tb + 2.5 * beat, 0.09, 0.06)
            if bi % 2 == 1:
                mix_at(buf, drum_lo, tb + 3.5 * beat, 0.07, -0.04)

        # Mellow hollow wooden ocarina lead
        for i, (sb, db, nn) in enumerate(melody):
            t_n = base_t + sb * beat
            mix_at(buf, synth_warm_ocarina(note_freq(nn), db * beat * 0.96, vibrato=0.008, seed=i), t_n, 0.31, 0.05)

    loop = render_seamless_loop(loop_dur, fill, wet=0.40, decay=0.68, lp_hz=3600.0, seed=106)
    save_ogg("bgm_floor_1", loop, peak_db=-3.0)


def build_bgm_floor_3() -> None:
    """2. bgm_floor_3.ogg [TWEAK] — Flooded Vaults (keeps exact Floor 3 E Dorian music +
    adds realistic stereo underground cavern water droplets with wet echo tails +
    gentle subterranean water ripple/lapping ambiance!).
    """
    bpm = 90.0
    beat = 60.0 / bpm
    chords = [
        ("E2", ["E3", "B3", "F#4", "G4", "B4", "G4", "F#4", "B3"]),
        ("A2", ["A3", "C#4", "E4", "A4", "E4", "C#4", "A3", "E3"]),
        ("D2", ["D3", "A3", "E4", "F#4", "A4", "F#4", "E4", "A3"]),
        ("B1", ["B2", "F#3", "A3", "D4", "F#4", "D4", "A3", "F#3"]),
        ("C2", ["C3", "G3", "D4", "E4", "G4", "E4", "D4", "G3"]),
        ("A2", ["A3", "E4", "G4", "C#5", "G4", "E4", "C#4", "E3"]),
        ("B1", ["B2", "F#3", "B3", "D4", "F#4", "D4", "B3", "F#3"]),
        ("E2", ["E3", "B3", "E4", "F#4", "G4", "B4", "F#4", "B3"]),
    ]
    melody = [
        (0.0, 2.0, "B4"), (2.0, 1.0, "E5"), (3.0, 1.0, "F#5"),
        (4.0, 1.5, "G5"), (5.5, 0.5, "F#5"), (6.0, 2.0, "C#5"),
        (8.0, 2.0, "D5"), (10.0, 1.0, "E5"), (11.0, 1.0, "F#5"),
        (12.0, 3.0, "B4"),
        (16.0, 1.5, "G5"), (17.5, 0.5, "F#5"), (18.0, 1.0, "E5"), (19.0, 1.0, "D5"),
        (20.0, 2.0, "C#5"), (22.0, 2.0, "E5"),
        (24.0, 1.5, "D5"), (25.5, 0.5, "B4"), (26.0, 2.0, "F#4"),
        (28.0, 3.5, "E5"),
    ]
    loop_dur = len(chords) * 4.0 * beat  # 21.3333s exact match!
    rng_music = np.random.default_rng(1000 + 3 * 77)
    rng_water = np.random.default_rng(3033)

    # Organic irregular underground cavern water droplet schedule:
    # (time_sec, f_start_hz, sweep_ratio, dur_s, gain, pan)
    droplets = [
        (0.85,  1120.0, 1.85, 0.044, 0.36, -0.68),
        (1.62,  1480.0, 1.72, 0.036, 0.24,  0.55),
        (3.45,   880.0, 2.05, 0.054, 0.40,  0.72),
        (4.18,  1340.0, 1.78, 0.038, 0.22, -0.35),
        (5.90,  1020.0, 1.92, 0.046, 0.34, -0.75),
        (6.42,  1620.0, 1.65, 0.032, 0.26, -0.52),
        (8.15,   940.0, 2.00, 0.050, 0.38,  0.64),
        (9.75,  1260.0, 1.82, 0.040, 0.28, -0.42),
        (10.30, 1540.0, 1.70, 0.034, 0.22,  0.30),
        (12.25,  840.0, 2.10, 0.056, 0.42, -0.62),
        (13.80, 1390.0, 1.75, 0.038, 0.28,  0.76),
        (14.35, 1180.0, 1.88, 0.044, 0.23,  0.48),
        (16.10,  990.0, 1.95, 0.048, 0.37, -0.70),
        (17.55, 1510.0, 1.68, 0.035, 0.26,  0.42),
        (18.95,  910.0, 2.02, 0.052, 0.35, -0.28),
        (20.15, 1320.0, 1.80, 0.040, 0.30,  0.68),
        (20.68, 1680.0, 1.62, 0.030, 0.20,  0.52),
    ]

    def synth_bell_orig(freq: float, dur: float) -> np.ndarray:
        n = int(SR * dur)
        t = np.arange(n) / SR
        sig = (
            0.75 * np.sin(2 * np.pi * freq * t) * np.exp(-t / (dur * 0.45))
            + 0.35 * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.25))
            + 0.18 * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t / (dur * 0.15))
        )
        return sig * np.clip(t / 0.005, 0.0, 1.0)

    # Pre-synthesize a seamlessly loopable distant subterranean water ripple/lapping bed
    n_loop = int(round(loop_dur * SR))
    t_loop = np.arange(n_loop) / SR
    ripple_bed = np.zeros((n_loop, 2), dtype=np.float64)
    for ch in range(2):
        # Strictly periodic noise bed via circular FFT filtering (zero seam!)
        w_noise = rng_water.standard_normal(n_loop)
        low_lap = fft_filter(w_noise, lo_hz=180.0, hi_hz=920.0, order=4)
        hi_shimmer = fft_filter(rng_water.standard_normal(n_loop), lo_hz=1400.0, hi_hz=3800.0, order=4)
        # Slow organic lapping waves locked to integer cycles per loop_dur!
        ph_off = ch * 1.6
        lfo1 = 0.65 + 0.35 * np.sin(2.0 * np.pi * (3.0 / loop_dur) * t_loop + ph_off)
        lfo2 = 0.70 + 0.30 * np.sin(2.0 * np.pi * (5.0 / loop_dur) * t_loop + ph_off * 1.7 + 0.9)
        lfo3 = 0.60 + 0.40 * np.sin(2.0 * np.pi * (7.0 / loop_dur) * t_loop - ph_off)
        ripple_bed[:, ch] = low_lap * lfo1 * lfo2 * 0.036 + hi_shimmer * lfo2 * lfo3 * 0.011

    def fill(buf: np.ndarray, base_t: float) -> None:
        # 1. Exact original Floor 3 musical composition
        for bi, (bass, arp) in enumerate(chords):
            tb = base_t + bi * 4.0 * beat
            ga.mix_at(buf, ga.synth_cello(note_freq(bass), 4.0 * beat + 0.15), tb, 0.24, -0.15)
            step_len = 4.0 / len(arp)
            for si, nn in enumerate(arp):
                ts = tb + si * step_len * beat
                pan = -0.45 + 0.9 * (si / max(1, len(arp) - 1))
                ga.mix_at(buf, ga.synth_harp(note_freq(nn), 1.25, 0.70, rng_music), ts, 0.25, pan)
                if si % 2 == 0:
                    ga.mix_at(buf, synth_bell_orig(note_freq(nn) * 2.0, 0.9), ts, 0.11, -pan)
        for sb, db, nn in melody:
            t_n = base_t + sb * beat
            ga.mix_at(buf, ga.synth_ocarina(note_freq(nn), db * beat, 0.011), t_n, 0.30, 0.08)
            ga.mix_at(buf, synth_bell_orig(note_freq(nn), db * beat + 0.3), t_n, 0.12, -0.15)

        # 2. Underground cavern water droplets + stereo cavern ping-pong echo taps!
        for t_drop, f0, ratio, dur_d, g, pan in droplets:
            drop_sig = synth_water_droplet(f0, ratio, dur_d, rng_water)
            # Direct drop
            mix_at(buf, drop_sig, base_t + t_drop, g, pan)
            # Cavern stone-wall stereo echo taps (wet spatial depth!)
            mix_at(buf, fft_filter(drop_sig, lo_hz=300.0, hi_hz=3400.0), base_t + t_drop + 0.165, g * 0.40, -pan * 0.85)
            mix_at(buf, fft_filter(drop_sig, lo_hz=250.0, hi_hz=2400.0), base_t + t_drop + 0.340, g * 0.19, pan * 0.65)
            mix_at(buf, fft_filter(drop_sig, lo_hz=200.0, hi_hz=1800.0), base_t + t_drop + 0.530, g * 0.09, -pan * 0.40)

        # 3. Gentle subterranean water ripple/lapping ambiance
        mix_at(buf, ripple_bed, base_t, 1.0, 0.0)

    loop = render_seamless_loop(loop_dur, fill, wet=0.44, decay=0.74, lp_hz=3800.0, seed=303)
    save_ogg("bgm_floor_3", loop, peak_db=-3.0)


# =============================================================================
# SFX OVERHAULS (17 Tracks)
# =============================================================================

def build_sfx_mine_boom() -> None:
    """3. sfx_mine_boom.wav [REDO] — Seismic Black-Iron Mine explosion (~0.86s).
    Crisp 12ms metallic trigger click -> massive chest-thumping sub-bass shockwave
    (110Hz -> 28Hz) + wide crunchy bandpassed iron-shrapnel crackle + stone dungeon rumble.
    """
    if not os.path.exists(ARCHIVE_MINE_BOOM):
        raise RuntimeError(f"Safety abort: {ARCHIVE_MINE_BOOM} must exist before overwriting sfx_mine_boom.wav!")
    rng = np.random.default_rng(301)
    dur = 0.86
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Crisp 12ms metallic iron trigger click (t=0.000..0.012s)
    t_clk = np.arange(int(SR * 0.018)) / SR
    clk = (
        fft_filter(rng.standard_normal(len(t_clk)), lo_hz=2800.0, hi_hz=8500.0, order=4) * np.exp(-t_clk / 0.0032) * 0.72
        + np.sin(2.0 * np.pi * 1720.0 * t_clk) * np.exp(-t_clk / 0.0045) * 0.48
        + np.sin(2.0 * np.pi * 3490.0 * t_clk) * np.exp(-t_clk / 0.0030) * 0.30
    )
    mix_at(buf, soft_clip(clk, 1.4), 0.0, 0.78, 0.0)

    # 2. Massive chest-thumping sub-bass shockwave (starts at t=0.012s: 110Hz -> 28Hz)
    tb = np.maximum(0.0, t - 0.012)
    mb = (t >= 0.012).astype(np.float64)
    atk_b = np.clip(tb / 0.004, 0.0, 1.0)
    f_sub = 28.0 + 82.0 * np.exp(-tb / 0.085)
    ph_sub = 2.0 * np.pi * np.cumsum(f_sub * mb) / SR
    sub = mb * atk_b * (
        1.15 * np.sin(ph_sub) * np.exp(-tb / 0.28)
        + 0.38 * np.sin(2.0 * ph_sub) * np.exp(-tb / 0.14)
    )
    sub = soft_clip(sub, 1.85)
    mix_at(buf, sub, 0.0, 1.05, 0.0)

    # 3. Initial detonation pressure punch & mid-low roar (wide stereo)
    for ch in range(2):
        roar_n = rng.standard_normal(n)
        punch_mid = fft_filter(roar_n, lo_hz=85.0, hi_hz=1250.0, order=4) * mb * atk_b * np.exp(-tb / 0.14) * 0.92
        rumble = fft_filter(rng.standard_normal(n), lo_hz=32.0, hi_hz=240.0, order=4) * mb * np.clip(tb / 0.03, 0.0, 1.0) * np.exp(-tb / 0.34) * 0.88
        buf[:, ch] += soft_clip(punch_mid + rumble, 1.6) * 0.75

    # 4. Wide crunchy bandpassed iron-shrapnel crackle (genuine metallic debris bursts, zero aliasing!)
    for ch in range(2):
        shrap_n = fft_filter(rng.standard_normal(n), lo_hz=900.0, hi_hz=5600.0, order=4)
        # Irregular crisp crackle envelope (bursty micro-impacts)
        burst_env = np.exp(-tb / 0.16) * (0.45 + 0.55 * np.abs(fft_filter(rng.standard_normal(n), lo_hz=18.0, hi_hz=95.0, order=2)) * 3.2)
        buf[:, ch] += shrap_n * mb * np.clip(burst_env, 0.0, 1.6) * 0.42

    # Scattered iron shrapnel pings bouncing off stone walls
    for st, f_ping, p in [(0.025, 2240.0, -0.55), (0.048, 3180.0, 0.62), (0.095, 1890.0, -0.40), (0.155, 2760.0, 0.50), (0.230, 1540.0, -0.35)]:
        tp = np.arange(int(SR * 0.08)) / SR
        ping = (np.sin(2.0 * np.pi * f_ping * tp) + 0.5 * np.sin(2.0 * np.pi * f_ping * 1.61 * tp)) * np.exp(-tp / 0.018)
        mix_at(buf, ping, st, 0.22, p)

    out = stereo_reverb_custom(buf, wet=0.26, decay=0.52, ir_sec=1.2, lp_hz=2600.0, seed=302)
    out = fade_edges(peak_soft_limit(out, 1.30), 0.001, 0.08)
    save_wav("sfx_mine_boom.wav", out, peak_db=-0.6)


def build_sfx_slime_hit() -> None:
    """4. sfx_slime_hit.wav [REDO] — Satisfying, punchy melee strike on jelly (~0.24s).
    Crisp clean sword-thwack transient + juicy rounded low-mid wet squelch/thump
    (260Hz -> 95Hz) with gentle bubbly filter sweep, warm & tactile, zero harsh buzz!
    """
    rng = np.random.default_rng(401)
    dur = 0.24
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Crisp, clean melee sword-thwack transient (tight, warm, zero shrill hiss)
    thwack_n = fft_filter(rng.standard_normal(n), lo_hz=800.0, hi_hz=3200.0, order=4) * np.exp(-t / 0.010) * 0.58
    blade_zip = np.sin(2.0 * np.pi * np.cumsum(1450.0 * np.exp(-t / 0.011) + 380.0) / SR) * np.exp(-t / 0.013) * 0.24
    mix_at(buf, (thwack_n + blade_zip) * np.clip(t / 0.0015, 0.0, 1.0), 0.0, 0.78, -0.08)

    # 2. Juicy rounded low-mid jelly body thump (260Hz -> 95Hz warm pitch drop)
    f_body = 95.0 + 165.0 * np.exp(-t / 0.045)
    ph_body = 2.0 * np.pi * np.cumsum(f_body) / SR
    body = (np.sin(ph_body) + 0.22 * np.sin(2.0 * ph_body) * np.exp(-t / 0.048)) * np.exp(-t / 0.078) * np.clip(t / 0.003, 0.0, 1.0)
    mix_at(buf, peak_soft_limit(body, 1.20), 0.004, 1.15, 0.0)

    # 3. Gentle bubbly wet gelatinous squelch (resonant low-mid filter sweep + 3 juicy micro-bubbles)
    wet_noise = rng.standard_normal(n) * np.exp(-t / 0.068) * np.clip((t - 0.006) / 0.015, 0.0, 1.0)
    cutoff = 1250.0 * np.exp(-t / 0.055) + 320.0 + 200.0 * np.sin(2.0 * np.pi * 18.0 * t) * np.exp(-t / 0.08)
    squelch_l = svf_filter_sweep(wet_noise, cutoff, q=2.6, mode="bp")
    squelch_r = svf_filter_sweep(rng.standard_normal(n) * np.exp(-t / 0.068) * np.clip((t - 0.006) / 0.015, 0.0, 1.0), cutoff * 1.06, q=2.6, mode="bp")
    buf[:, 0] += squelch_l * 0.55
    buf[:, 1] += squelch_r * 0.55

    # Juicy wet bubble pops
    for st, f0, f1, pan in [(0.022, 240.0, 520.0, -0.25), (0.058, 310.0, 660.0, 0.28), (0.102, 210.0, 440.0, -0.15)]:
        tb = np.arange(int(SR * 0.055)) / SR
        fb = f0 + (f1 - f0) * (1.0 - np.exp(-tb / 0.024))
        bub = np.sin(2.0 * np.pi * np.cumsum(fb) / SR) * np.exp(-tb / 0.022) * np.clip(tb / 0.003, 0.0, 1.0)
        mix_at(buf, bub, st, 0.44, pan)

    out = fade_edges(peak_soft_limit(buf, 1.25), 0.001, 0.03)
    save_wav("sfx_slime_hit.wav", out, peak_db=-1.0)


def build_sfx_shield_block() -> None:
    """5. sfx_shield_block.wav [TWEAK / UPGRADE] — Hilarious unmistakable metallic BONK
    upgraded with massive deep sub-bass impact oomph + richer hollow cast-iron/frying-pan
    bell modes + longer resonant BOOONKKK decay (~0.54s)!
    """
    rng = np.random.default_rng(501)
    dur = 0.54
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. MASSIVE deep sub-bass impact OOMPH (155Hz -> 52Hz chesty punch)
    f_sub = 52.0 + 103.0 * np.exp(-t / 0.032)
    sub = np.sin(2.0 * np.pi * np.cumsum(f_sub) / SR) * np.exp(-t / 0.145) * np.clip(t / 0.002, 0.0, 1.0)
    chest = np.sin(2.0 * np.pi * 118.0 * t) * np.exp(-t / 0.095) * 0.55
    mix_at(buf, peak_soft_limit(sub * 1.1 + chest, 1.35), 0.0, 1.15, 0.0)

    # 2. Iconic hollow cast-iron / frying-pan BONK modes (preserving original 520/830/1390/2210 DNA
    #    + adding hollow 275Hz pan cavity resonance + slight impact pitch flex + long BOOONKKK ring!)
    flex = 1.0 + 0.042 * np.exp(-t / 0.014)
    modes = [
        (275.0,  0.62, 0.27),  # Deep hollow cast-iron cavity BONK
        (520.0,  0.88, 0.29),  # Signature original BONK fundamental (longer decay!)
        (830.0,  0.68, 0.23),  # Frying-pan comedic metallic overtone
        (1390.0, 0.44, 0.15),  # Forged steel shimmer
        (2210.0, 0.24, 0.09),  # Crisp metallic ping
    ]
    ring = np.zeros((n, 2), dtype=np.float64)
    for f0, amp, tau in modes:
        ph_l = 2.0 * np.pi * np.cumsum(f0 * flex) / SR
        ph_r = 2.0 * np.pi * np.cumsum((f0 * 1.0045) * flex) / SR + 0.35  # subtle comedic wobble beat
        env = np.exp(-t / tau) * np.clip(t / 0.0018, 0.0, 1.0)
        ring[:, 0] += np.sin(ph_l) * env * amp
        ring[:, 1] += np.sin(ph_r) * env * amp

    # 3. Crisp heavy iron strike transient
    strike = fft_filter(rng.standard_normal(n), lo_hz=1200.0, hi_hz=6800.0, order=4) * np.exp(-t / 0.009) * 0.65
    buf += ring + pan_stereo(strike, 0.0)

    out = stereo_reverb_custom(buf, wet=0.22, decay=0.45, ir_sec=0.95, lp_hz=3200.0, seed=502)
    out = fade_edges(peak_soft_limit(out, 1.30), 0.001, 0.06)
    save_wav("sfx_shield_block.wav", out, peak_db=-0.8)


def build_sfx_heal() -> None:
    """6. sfx_heal.wav [REDO] — Warm, soothing Zelda-style healing chime (~0.80s).
    Soft crystalline celesta/harp ascending major-9th arpeggio (C5-E5-G5-B5-D6-G6)
    with gentle shimmer reverb & velvet breath pad — zero piercing synth whistle!
    """
    rng = np.random.default_rng(601)
    dur = 0.80
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Velvet warm breath pad underneath (Cmaj9: C4, G4, B4, D5)
    t = np.arange(n) / SR
    pad_notes = ["C4", "G4", "B4", "D5"]
    pad = np.zeros((n, 2), dtype=np.float64)
    for i, nn in enumerate(pad_notes):
        f = note_freq(nn)
        ph = 2.0 * np.pi * f * t + i * 0.8
        v = np.sin(ph) + 0.14 * np.sin(2.0 * ph)
        pad += pan_stereo(v, -0.35 + i * 0.23) * 0.13
    pad_env = np.clip(t / 0.18, 0.0, 1.0) ** 1.3 * np.exp(-np.maximum(0.0, t - 0.16) / 0.34)
    buf += pad * pad_env[:, None]

    # 2. Ascending C major-9th celesta + warm nylon harp arpeggio (C5-E5-G5-B5-D6-G6)
    arp = ["C5", "E5", "G5", "B5", "D6", "G6"]
    for i, nn in enumerate(arp):
        f = note_freq(nn)
        st = i * 0.064
        pan = -0.42 + 0.84 * (i / (len(arp) - 1))
        # Pure warm celesta bar tone (attenuate top note gently so G6 is glassy, never shrill)
        g_cel = 0.52 if i < 4 else (0.42 if i == 4 else 0.32)
        mix_at(buf, synth_celesta(f, 0.48, shimmer=0.22), st, g_cel, pan)
        # Warm nylon harp doubling an octave lower on lower notes for organic body
        if i < 4:
            mix_at(buf, synth_nylon_harp(f * 0.5, 0.50, warmth=0.78, rng=rng), st, 0.22, -pan * 0.5)

    out = stereo_reverb_custom(buf, wet=0.38, decay=0.62, ir_sec=1.35, lp_hz=3600.0, seed=602)
    out = fade_edges(out, 0.004, 0.08)
    save_wav("sfx_heal.wav", out, peak_db=-1.2)


def build_sfx_goblin_wake() -> None:
    """7. sfx_goblin_wake.wav [REDO] — Mischievous raspy goblin cackle ('he-he-heh!',
    4 quick staccato bursts ~0.58s) using nasal formant-filtered glottal vocal pulses +
    tiny sneaky blade glint!
    """
    rng = np.random.default_rng(701)
    dur = 0.58
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 4 cheeky staccato goblin cackle syllables: "he - he - he - heeeh!"
    syllables = [
        # (start_s, f_start, f_end, dur_s, gain, pan, formants)
        (0.00, 495.0, 395.0, 0.088, 0.92, -0.14, [(650.0, 5.5, 1.0), (1850.0, 6.5, 0.95), (2900.0, 7.5, 0.50)]),
        (0.105, 535.0, 410.0, 0.088, 0.98,  0.10, [(690.0, 5.8, 1.0), (1950.0, 6.8, 0.95), (3020.0, 7.5, 0.55)]),
        (0.210, 575.0, 430.0, 0.090, 1.02, -0.08, [(720.0, 6.0, 1.0), (2040.0, 7.0, 0.95), (3120.0, 7.5, 0.58)]),
        (0.320, 520.0, 305.0, 0.165, 1.05,  0.06, [(640.0, 5.2, 1.0), (1800.0, 6.2, 0.90), (2850.0, 7.2, 0.45)]),
    ]
    for st, fs, fe, sd, g, pan, fmts in syllables:
        syl = synth_goblin_syllable(fs, fe, sd, rng, formants=fmts, rasp=0.34)
        mix_at(buf, syl, st, g, pan)

    # Tiny sneaky dagger glint at the tail of the laugh (t=0.41s)
    tg = np.arange(int(SR * 0.14)) / SR
    glint = (
        np.sin(2.0 * np.pi * 3480.0 * tg) * np.exp(-tg / 0.042) * 0.18
        + np.sin(2.0 * np.pi * 5240.0 * tg) * np.exp(-tg / 0.025) * 0.12
        + fft_filter(rng.standard_normal(len(tg)), lo_hz=3600.0, hi_hz=9200.0, order=4) * np.exp(-tg / 0.016) * 0.22
    )
    mix_at(buf, glint * np.clip(tg / 0.004, 0.0, 1.0), 0.41, 0.65, 0.35)

    out = stereo_reverb_custom(buf, wet=0.18, decay=0.32, ir_sec=0.85, lp_hz=3800.0, seed=702)
    out = fade_edges(peak_soft_limit(out, 1.15), 0.002, 0.04)
    save_wav("sfx_goblin_wake.wav", out, peak_db=-1.0)


def build_sfx_goblin_steal() -> None:
    """8. sfx_goblin_steal.wav [REDO] — Leather pouch yank + cascading shower of 13
    metallic gold coins clinking, ringing, and bouncing on stone (~0.70s)!
    """
    rng = np.random.default_rng(801)
    dur = 0.70
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Leather pouch yank + quick sneaky cloth rustle (t=0.00..0.12s)
    tl = np.arange(int(SR * 0.13)) / SR
    leather_rustle = fft_filter(rng.standard_normal(len(tl)), lo_hz=420.0, hi_hz=2800.0, order=4) * np.sin(np.pi * tl / 0.13) ** 0.8 * 0.55
    pouch_yank = np.sin(2.0 * np.pi * np.cumsum(165.0 * np.exp(-tl / 0.025) + 75.0) / SR) * np.exp(-tl / 0.045) * 0.48
    mix_at(buf, leather_rustle + pouch_yank, 0.0, 0.85, -0.22)

    # 2. Cascading shower of 13 gold coins spilling from pouch & bouncing on dungeon stone!
    coin_events = [
        # (start_s, base_hz, gain, pan, bounces)
        (0.038, 2840.0, 0.58, -0.45, True),
        (0.068, 3420.0, 0.65,  0.32, True),
        (0.095, 2560.0, 0.52, -0.18, False),
        (0.118, 3890.0, 0.72,  0.54, True),
        (0.148, 3120.0, 0.60, -0.58, True),
        (0.175, 4210.0, 0.56,  0.12, False),
        (0.205, 2710.0, 0.64,  0.42, True),
        (0.238, 3580.0, 0.58, -0.34, True),
        (0.275, 3040.0, 0.50,  0.60, False),
        (0.312, 3980.0, 0.55, -0.48, True),
        (0.355, 2920.0, 0.48,  0.22, True),
        (0.405, 3690.0, 0.44, -0.15, True),
        (0.462, 3310.0, 0.38,  0.38, False),
    ]
    for st, f0, g, pan, do_bounce in coin_events:
        mix_at(buf, synth_coin_hit(f0, 0.22, rng, brightness=1.0), st, g, pan)
        if do_bounce:
            b1 = st + 0.048 + rng.uniform(-0.006, 0.008)
            b2 = b1 + 0.029 + rng.uniform(-0.004, 0.005)
            mix_at(buf, synth_coin_hit(f0 * 1.03, 0.14, rng, brightness=0.85), b1, g * 0.48, pan * 0.85)
            mix_at(buf, synth_coin_hit(f0 * 1.06, 0.10, rng, brightness=0.70), b2, g * 0.24, pan * 0.70)

    out = stereo_reverb_custom(buf, wet=0.22, decay=0.38, ir_sec=0.95, lp_hz=6800.0, seed=802)
    out = fade_edges(out, 0.001, 0.05)
    save_wav("sfx_goblin_steal.wav", out, peak_db=-1.0)


def build_sfx_goblin_die() -> None:
    """9. sfx_goblin_die.wav [TWEAK] — Crisp, snappy high-pitched comic goblin 'yek!'
    squeak (clean high-formant 1150Hz -> 680Hz, 95ms, ZERO low-frequency buzz/sawtooth
    rasp!) immediately bursting into a bright, crystalline waterfall of 12 metallic
    gold coins bouncing & ringing on stone (2.8k-7.4kHz)!
    """
    rng = np.random.default_rng(909)
    dur = 0.78
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Crisp, snappy high-pitched comic goblin "yek!" squeak (0.000..0.095s)
    #    Clean high harmonic voice (NO sawtooth rasp, NO vocal-fry buzz, NO low thump!)
    n_sq = int(SR * 0.095)
    tsq = np.arange(n_sq) / SR
    u = tsq / 0.095
    # Cheeky little upward flip then crisp downward squeak: 1150Hz -> 1210Hz -> 680Hz
    f_sq = 1150.0 + 70.0 * np.sin(np.pi * np.minimum(u * 2.2, 1.0)) - 470.0 * (u ** 1.35)
    ph_sq = 2.0 * np.pi * np.cumsum(f_sq) / SR
    # Pure clean high squeak harmonics (zero low-mid sawtooth buzz!)
    raw_sq = (
        1.00 * np.sin(ph_sq)
        + 0.34 * np.sin(2.0 * ph_sq + 0.3)
        + 0.14 * np.sin(3.0 * ph_sq + 0.7)
    )
    # Crisp bright high vowel formants ("ye-") + clean high-pass at 560Hz
    sq_fmts = [(1180.0, 4.8, 1.00), (2420.0, 6.0, 0.88), (3650.0, 6.8, 0.42)]
    squeak = fft_formant_bank(raw_sq, sq_fmts)
    squeak = fft_filter(squeak, lo_hz=560.0, hi_hz=6800.0, order=4)
    # Snappy envelope with crisp comic "-k!" consonant pop at t=0.072s
    sq_env = np.clip(tsq / 0.005, 0.0, 1.0) * np.clip((0.088 - tsq) / 0.018, 0.0, 1.0)
    k_t = np.maximum(0.0, tsq - 0.072)
    k_m = (tsq >= 0.072).astype(np.float64)
    k_pop = k_m * fft_filter(rng.standard_normal(n_sq), lo_hz=2600.0, hi_hz=7600.0, order=4) * np.exp(-k_t / 0.0045) * 0.42
    mix_at(buf, peak_soft_limit(squeak * sq_env * 1.15 + k_pop, 1.15), 0.0, 0.82, -0.06)

    # 2. Bright, crystalline waterfall of 12 metallic gold coins bouncing & ringing on stone (2.8k-7.4kHz!)
    #    12 distinct high-sparkle coin fundamentals spanning 2820Hz .. 5180Hz whose bright
    #    disc overtones (1.0x, 1.48x, 2.08x) fill the entire 2.8k-7.4kHz crystalline band!
    coin_waterfall = [
        # (start_s, base_hz, gain, pan)
        (0.072, 2860.0, 0.64, -0.58),
        (0.102, 3420.0, 0.72,  0.48),
        (0.132, 3980.0, 0.68, -0.30),
        (0.160, 3140.0, 0.70,  0.62),
        (0.190, 4480.0, 0.66, -0.64),
        (0.222, 3690.0, 0.74,  0.22),
        (0.256, 4860.0, 0.62, -0.18),
        (0.292, 3290.0, 0.66,  0.54),
        (0.332, 4210.0, 0.60, -0.46),
        (0.376, 5140.0, 0.54,  0.34),
        (0.424, 3840.0, 0.50, -0.24),
        (0.478, 4620.0, 0.44,  0.42),
    ]
    for i, (st, f0, g, pan) in enumerate(coin_waterfall):
        # Main stone strike
        c_main = fft_filter(synth_coin_hit(f0, 0.24, rng, brightness=1.18), lo_hz=2600.0, hi_hz=7800.0, order=4)
        mix_at(buf, c_main, st, g, pan)
        # Lively double stone bounces for super-satisfying waterfall rattle!
        b1 = st + 0.044 + rng.uniform(-0.004, 0.006)
        b2 = b1 + 0.026 + rng.uniform(-0.003, 0.004)
        c_b1 = fft_filter(synth_coin_hit(f0 * 1.045, 0.14, rng, brightness=1.0), lo_hz=2700.0, hi_hz=7600.0, order=4)
        mix_at(buf, c_b1, b1, g * 0.48, pan * 0.78)
        if i % 2 == 0:
            c_b2 = fft_filter(synth_coin_hit(f0 * 1.085, 0.095, rng, brightness=0.85), lo_hz=2800.0, hi_hz=7400.0, order=4)
            mix_at(buf, c_b2, b2, g * 0.25, pan * 0.55)

    # Tiny crystalline golden celesta sparkle crowning the loot spill
    mix_at(buf, synth_celesta(note_freq("D6"), 0.34, shimmer=0.32), 0.11, 0.22, -0.28)
    mix_at(buf, synth_celesta(note_freq("A6"), 0.36, shimmer=0.28), 0.19, 0.20,  0.28)

    # Clean high-pass at 320Hz to guarantee ZERO muddy low-end or fart-like artifacts
    for ch in range(2):
        buf[:, ch] = fft_filter(buf[:, ch], lo_hz=320.0, hi_hz=9200.0, order=4)

    out = stereo_reverb_custom(buf, wet=0.22, decay=0.40, ir_sec=0.95, lp_hz=7600.0, hp_hz=400.0, seed=910)
    out = fade_edges(out, 0.001, 0.055)
    save_wav("sfx_goblin_die.wav", out, peak_db=-1.0)



def build_sfx_goblin_bribe() -> None:
    """10. sfx_goblin_bribe.wav [REDO] — Unmistakable Gilded Herald brass war-horn /
    mischievous bugle call (warm brassy 2-note herald call with rich saw+filter brass
    envelope) layered with a heavy jingle of a full gold coin sack (~0.80s)!
    """
    rng = np.random.default_rng(1001)
    dur = 0.80
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Bold Gilded Herald brass war-horn / cheeky bugle call:
    horn1 = synth_brass_horn(note_freq("D4"), 0.21, brightness=0.95, scoop_cents=-45.0, section=True)
    horn2 = synth_brass_horn(note_freq("A4"), 0.50, brightness=1.12, scoop_cents=-30.0, section=True)
    horn2_low = synth_brass_horn(note_freq("D4"), 0.48, brightness=0.80, scoop_cents=-20.0, section=False)
    mix_at(buf, horn1, 0.00, 0.88, -0.08)
    mix_at(buf, horn2, 0.18, 1.00,  0.06)
    mix_at(buf, horn2_low, 0.18, 0.46, -0.18)

    # 2. Heavy jingle of a full gold coin sack tossed & shaking!
    for st_s, g_s in [(0.04, 0.55), (0.21, 0.42)]:
        ts = np.arange(int(SR * 0.09)) / SR
        sack = (
            np.sin(2.0 * np.pi * np.cumsum(135.0 * np.exp(-ts / 0.028) + 60.0) / SR) * np.exp(-ts / 0.045) * 0.72
            + fft_filter(rng.standard_normal(len(ts)), lo_hz=350.0, hi_hz=2100.0, order=4) * np.exp(-ts / 0.030) * 0.40
        )
        mix_at(buf, sack, st_s, g_s, -0.25)

    sack_coins = [
        (0.05, 2920.0, 0.36, -0.42), (0.075, 3450.0, 0.40, 0.35), (0.105, 2680.0, 0.34, -0.20),
        (0.140, 3820.0, 0.42, 0.48), (0.215, 3150.0, 0.50, -0.38), (0.242, 3640.0, 0.52, 0.28),
        (0.270, 2790.0, 0.46, -0.15), (0.302, 4060.0, 0.48, 0.45), (0.345, 3290.0, 0.40, -0.30),
        (0.395, 3550.0, 0.36, 0.22), (0.450, 2980.0, 0.30, -0.18), (0.515, 3780.0, 0.24, 0.30),
    ]
    for st, f0, g, pan in sack_coins:
        mix_at(buf, synth_coin_hit(f0, 0.19, rng, brightness=0.95), st, g, pan)

    out = stereo_reverb_custom(buf, wet=0.28, decay=0.48, ir_sec=1.15, lp_hz=4500.0, seed=1002)
    out = fade_edges(peak_soft_limit(out, 1.15), 0.002, 0.06)
    save_wav("sfx_goblin_bribe.wav", out, peak_db=-0.9)


def build_sfx_relic_pilfer() -> None:
    """11. sfx_relic_pilfer.wav [REDO] — High-urgency alarm stinger (~0.92s)!
    Metallic vault-latch snap + sharp double-hit dissonant brass/bell danger alarm +
    eerie downward theft swoosh so the player IMMEDIATELY freezes in alarm!
    """
    rng = np.random.default_rng(1101)
    dur = 0.92
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Metallic vault-latch SNAP (t=0.000s)
    tl = np.arange(int(SR * 0.065)) / SR
    latch = (
        fft_filter(rng.standard_normal(len(tl)), lo_hz=1800.0, hi_hz=9500.0, order=4) * np.exp(-tl / 0.008) * 0.95
        + np.sin(2.0 * np.pi * 1240.0 * tl) * np.exp(-tl / 0.018) * 0.72
        + np.sin(2.0 * np.pi * 2680.0 * tl) * np.exp(-tl / 0.012) * 0.55
        + np.sin(2.0 * np.pi * 180.0 * tl) * np.exp(-tl / 0.022) * 0.60
    )
    mix_at(buf, peak_soft_limit(latch, 1.4), 0.0, 0.95, 0.0)

    # 2. Sharp DOUBLE-HIT dissonant brass + alarm bell danger stinger (t=0.025s & t=0.215s!)
    for hit_i, (st, d_hit, pitch_mul) in enumerate([(0.025, 0.19, 1.00), (0.215, 0.34, 0.944)]):
        mix_at(buf, synth_brass_horn(note_freq("F4") * pitch_mul, d_hit, brightness=1.35, scoop_cents=-15.0), st, 0.78, -0.25)
        mix_at(buf, synth_brass_horn(note_freq("B4") * pitch_mul, d_hit, brightness=1.40, scoop_cents=15.0), st, 0.80,  0.25)
        tb = np.arange(int(SR * (d_hit + 0.18))) / SR
        f1 = note_freq("B5") * pitch_mul
        f2 = note_freq("F5") * pitch_mul
        bell = (
            0.70 * np.sin(2.0 * np.pi * f1 * tb) * np.exp(-tb / 0.16)
            + 0.60 * np.sin(2.0 * np.pi * f2 * tb) * np.exp(-tb / 0.18)
            + 0.42 * np.sin(2.0 * np.pi * f1 * 2.12 * tb) * np.exp(-tb / 0.08)
            + 0.32 * np.sin(2.0 * np.pi * (f1 * 1.059) * tb) * np.exp(-tb / 0.12)
        ) * np.clip(tb / 0.002, 0.0, 1.0)
        mix_at(buf, peak_soft_limit(bell, 1.25), st, 0.65, 0.20 if hit_i == 0 else -0.20)
        ti = np.arange(int(SR * 0.14)) / SR
        imp = np.sin(2.0 * np.pi * np.cumsum(140.0 * np.exp(-ti / 0.03) + 50.0) / SR) * np.exp(-ti / 0.07)
        mix_at(buf, imp, st, 0.72, 0.0)

    # 3. Eerie downward theft swoosh (t=0.34..0.88s: phantom getaway sweep)
    tw = np.arange(int(SR * 0.54)) / SR
    swoosh_n = rng.standard_normal(len(tw)) * np.clip(tw / 0.04, 0.0, 1.0) * np.exp(-tw / 0.24)
    sw_cut = 3200.0 * np.exp(-tw / 0.16) + 210.0
    sw_l = svf_filter_sweep(swoosh_n, sw_cut, q=3.2, mode="bp")
    sw_r = svf_filter_sweep(rng.standard_normal(len(tw)) * np.clip(tw / 0.04, 0.0, 1.0) * np.exp(-tw / 0.24), sw_cut * 1.08, q=3.2, mode="bp")
    sw_tone = np.sin(2.0 * np.pi * np.cumsum(780.0 * np.exp(-tw / 0.18) + 125.0) / SR) * np.exp(-tw / 0.22) * 0.35
    mix_at(buf, np.stack([sw_l, sw_r], axis=-1) * 0.85 + pan_stereo(sw_tone, 0.15), 0.34, 0.90, 0.0)

    out = stereo_reverb_custom(buf, wet=0.28, decay=0.50, ir_sec=1.15, lp_hz=4400.0, seed=1102)
    out = fade_edges(peak_soft_limit(out, 1.25), 0.001, 0.06)
    save_wav("sfx_relic_pilfer.wav", out, peak_db=-0.7)


def build_sfx_shop_nope() -> None:
    """12. sfx_shop_nope.wav [TWEAK] — Clean medium-weight tactile rejection (~0.28s):
    Firm woody/brass double-knock descending tritone (D3 -> Ab2) — punchy and decisive
    without being annoying!
    """
    rng = np.random.default_rng(1201)
    dur = 0.28
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    knocks = [(0.00, note_freq("D3"), 0.105, -0.08), (0.105, note_freq("Ab2"), 0.165, 0.08)]
    for st, f0, kd, pan in knocks:
        tk = np.arange(int(SR * kd)) / SR
        atk = np.clip(tk / 0.003, 0.0, 1.0)
        env = atk * np.exp(-tk / (kd * 0.45)) * np.clip((kd - tk) / 0.018, 0.0, 1.0)
        ph = 2.0 * np.pi * np.cumsum(f0 * (1.0 + 0.04 * np.exp(-tk / 0.012))) / SR
        brass_body = (
            1.00 * np.sin(ph)
            + 0.62 * np.sin(2.0 * ph)
            + 0.36 * np.sin(3.0 * ph)
            + 0.18 * np.sin(4.0 * ph)
            + 0.09 * np.sin(5.0 * ph)
        )
        brass_body = fft_filter(brass_body, lo_hz=60.0, hi_hz=1550.0, order=4)
        wood_tap = (
            fft_filter(rng.standard_normal(len(tk)), lo_hz=500.0, hi_hz=2600.0, order=4) * np.exp(-tk / 0.007) * 0.65
            + np.sin(2.0 * np.pi * f0 * 3.1 * tk) * np.exp(-tk / 0.014) * 0.32
        )
        sig = peak_soft_limit(brass_body * env + wood_tap * atk, 1.30)
        mix_at(buf, sig, st, 0.95, pan)

    out = fade_edges(buf, 0.001, 0.025)
    save_wav("sfx_shop_nope.wav", out, peak_db=-1.0)


def build_sfx_anvil_forge() -> None:
    """13. sfx_anvil_forge.wav [REDO] — Authentic 3-strike blacksmith forging sequence
    (~1.40s): THUNG! (0.00) -> THUNG! (0.30) -> THUUUNG! (0.62) with realistic
    inharmonic iron-anvil partials + heavy hammer transients, finishing with a
    white-hot quench steam hiss (pssshhh) & shimmering Masterwork +1 chime!
    """
    rng = np.random.default_rng(1301)
    dur = 1.40
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 3 escalating blacksmith hammer strikes on glowing iron anvil
    mix_at(buf, synth_anvil_strike(0.45, rng, pitch_scale=0.985, velocity=0.88), 0.00, 0.92, -0.10)
    mix_at(buf, synth_anvil_strike(0.46, rng, pitch_scale=1.015, velocity=0.96), 0.30, 0.98,  0.10)
    mix_at(buf, synth_anvil_strike(0.74, rng, pitch_scale=1.045, velocity=1.15), 0.62, 1.12,  0.00)

    # White-hot quench steam hiss ("pssshhhhh") starting at t=0.84s
    tq = np.arange(int(SR * 0.54)) / SR
    steam_env = np.clip(tq / 0.035, 0.0, 1.0) * np.exp(-tq / 0.22) * np.clip((0.54 - tq) / 0.08, 0.0, 1.0)
    steam_l = fft_filter(rng.standard_normal(len(tq)), lo_hz=1350.0, hi_hz=6800.0, order=4) * steam_env
    steam_r = fft_filter(rng.standard_normal(len(tq)), lo_hz=1250.0, hi_hz=7200.0, order=4) * steam_env
    mix_at(buf, np.stack([steam_l, steam_r], axis=-1), 0.84, 0.44, 0.0)

    # Shimmering Masterwork +1 chime over the quench steam (D6 -> F#6 -> A6 gentle sparkle)
    for i, (st, nn, pan) in enumerate([(0.88, "D6", -0.30), (0.95, "F#6", 0.28), (1.03, "A6", 0.0)]):
        mix_at(buf, synth_celesta(note_freq(nn), 0.36, shimmer=0.30), st, 0.34 - i * 0.04, pan)

    out = stereo_reverb_custom(buf, wet=0.26, decay=0.46, ir_sec=1.15, lp_hz=4800.0, seed=1302)
    out = fade_edges(peak_soft_limit(out, 1.20), 0.001, 0.08)
    save_wav("sfx_anvil_forge.wav", out, peak_db=-0.8)


def build_sfx_legendary_buy() -> None:
    """14. sfx_legendary_buy.wav [TWEAK] — Epic ~2.28s mythic legendary acquisition fanfare:
    deep resonant sub-impact -> cascading golden harp glissando -> soaring heroic brass +
    warm choir-pad chord swell (D major 9) -> sparkling upper crystal chimes with lush
    cathedral decay!
    """
    rng = np.random.default_rng(1401)
    dur = 2.28
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Deep mythic sub-impact / timpani boom at t=0.00s (D2)
    ti = np.arange(int(SR * 0.65)) / SR
    f_imp = note_freq("D2") + 65.0 * np.exp(-ti / 0.045)
    imp = (
        np.sin(2.0 * np.pi * np.cumsum(f_imp) / SR) * np.exp(-ti / 0.28) * 0.95
        + fft_filter(rng.standard_normal(len(ti)), lo_hz=60.0, hi_hz=650.0, order=4) * np.exp(-ti / 0.04) * 0.45
    ) * np.clip(ti / 0.003, 0.0, 1.0)
    mix_at(buf, peak_soft_limit(imp, 1.25), 0.0, 0.95, 0.0)

    # 2. Cascading golden harp glissando sweeping across stereo (t=0.03..0.52s)
    gliss = ["D4", "E4", "F#4", "A4", "B4", "D5", "E5", "F#5", "A5", "D6"]
    for i, nn in enumerate(gliss):
        st = 0.03 + i * 0.046
        pan = -0.62 + 1.24 * (i / (len(gliss) - 1))
        mix_at(buf, synth_nylon_harp(note_freq(nn), 0.95, warmth=0.48, rng=rng), st, 0.44, pan)
        mix_at(buf, synth_celesta(note_freq(nn), 0.65, shimmer=0.25), st, 0.22, -pan * 0.5)

    # 3. Soaring heroic brass fanfare pickup + D major 9 chord swell!
    mix_at(buf, synth_brass_horn(note_freq("A4"), 0.24, brightness=1.05, scoop_cents=-25.0), 0.24, 0.56, -0.10)
    brass_chord = [("D3", 0.52, -0.35), ("A3", 0.48, 0.35), ("F#4", 0.50, -0.22), ("A4", 0.48, 0.22), ("D5", 0.62, 0.0), ("E5", 0.36, 0.15)]
    for nn, g, pan in brass_chord:
        mix_at(buf, synth_brass_horn(note_freq(nn), 1.45, brightness=1.15, scoop_cents=-18.0), 0.46, g, pan)

    # 4. Warm ethereal choir-pad Dmaj9 chord swell (t=0.38..2.15s)
    choir = synth_choir_pad([note_freq("D4"), note_freq("F#4"), note_freq("A4"), note_freq("C#5"), note_freq("E5")], 1.78)
    mix_at(buf, choir, 0.38, 0.68, 0.0)

    # 5. Deep orchestral cello/bass foundation D2
    mix_at(buf, synth_warm_strings(note_freq("D2"), 1.65, bright_hz=900.0), 0.44, 0.52, 0.0)

    # 6. Sparkling upper crystal chimes twinkling across stereo (t=0.58..1.85s)
    sparkles = [(0.56, "A5", -0.50), (0.68, "D6", 0.48), (0.80, "E6", -0.36), (0.94, "F#6", 0.40), (1.10, "A6", -0.22), (1.26, "D6", 0.25)]
    for st, nn, pan in sparkles:
        mix_at(buf, synth_celesta(note_freq(nn), 0.85, shimmer=0.32), st, 0.34, pan)

    out = stereo_reverb_custom(buf, wet=0.40, decay=0.72, ir_sec=1.95, lp_hz=4400.0, seed=1402)
    out = fade_edges(out, 0.002, 0.14)
    save_wav("sfx_legendary_buy.wav", out, peak_db=-0.8)


def build_sfx_ui_click() -> None:
    """15. sfx_ui_click.wav [TWEAK] — Addictive Balatro-inspired tactile carved-stone /
    wooden tile snap (~0.088s): crisp woody micro-transient + warm resonant pitched pop
    (~520Hz -> 780Hz) that feels super crunchy!
    """
    rng = np.random.default_rng(1501)
    dur = 0.088
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    snap = fft_filter(rng.standard_normal(n), lo_hz=1500.0, hi_hz=6400.0, order=4) * np.exp(-t / 0.0042) * 0.82
    f_pop = 520.0 + 260.0 * (1.0 - np.exp(-t / 0.011))
    ph_pop = 2.0 * np.pi * np.cumsum(f_pop) / SR
    pop = (
        0.92 * np.sin(ph_pop) * np.exp(-t / 0.020)
        + 0.36 * np.sin(2.0 * ph_pop) * np.exp(-t / 0.011)
        + 0.15 * np.sin(3.0 * ph_pop) * np.exp(-t / 0.007)
    )
    wood_body = np.sin(2.0 * np.pi * (245.0 * (1.0 + 0.15 * np.exp(-t / 0.005))) * t) * np.exp(-t / 0.016) * 0.50

    atk = np.clip(t / 0.0008, 0.0, 1.0)
    buf[:, 0] = (snap + pop + wood_body) * atk
    snap_r = fft_filter(rng.standard_normal(n), lo_hz=1500.0, hi_hz=6400.0, order=4) * np.exp(-t / 0.0042) * 0.82
    buf[:, 1] = (snap_r + pop + wood_body) * atk

    out = fade_edges(peak_soft_limit(buf, 1.30), 0.0005, 0.012)
    save_wav("sfx_ui_click.wav", out, peak_db=-1.5)


def build_sfx_typewriter_tick() -> None:
    """16. sfx_typewriter_tick.wav [REDO] — Crisp, clearly audible antique parchment
    quill / typewriter key clack (~0.075s) normalized to strong -4.5 dBFS peak!
    """
    rng = np.random.default_rng(1601)
    dur = 0.075
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    clack_l = fft_filter(rng.standard_normal(n), lo_hz=1900.0, hi_hz=7800.0, order=4) * np.exp(-t / 0.0048) * 0.92
    clack_r = fft_filter(rng.standard_normal(n), lo_hz=1900.0, hi_hz=7800.0, order=4) * np.exp(-t / 0.0048) * 0.92
    lever = (
        np.sin(2.0 * np.pi * 1520.0 * t) * np.exp(-t / 0.010) * 0.58
        + np.sin(2.0 * np.pi * 2940.0 * t) * np.exp(-t / 0.006) * 0.34
    )
    body = np.sin(2.0 * np.pi * np.cumsum(380.0 * np.exp(-t / 0.010) + 210.0) / SR) * np.exp(-t / 0.014) * 0.62

    t2 = np.maximum(0.0, t - 0.022)
    m2 = (t >= 0.022).astype(np.float64)
    rebound = m2 * (
        fft_filter(rng.standard_normal(n), lo_hz=2400.0, hi_hz=7200.0, order=4) * np.exp(-t2 / 0.003) * 0.34
        + np.sin(2.0 * np.pi * 2380.0 * t2) * np.exp(-t2 / 0.007) * 0.25
    )

    atk = np.clip(t / 0.0006, 0.0, 1.0)
    buf[:, 0] = (clack_l + lever + body + rebound) * atk
    buf[:, 1] = (clack_r + lever + body + rebound) * atk

    out = fade_edges(peak_soft_limit(buf, 1.25), 0.0005, 0.010)
    save_wav("sfx_typewriter_tick.wav", out, peak_db=-4.5)


def build_sfx_cutscene_ambush() -> None:
    """17. sfx_cutscene_ambush.wav [TWEAK] — Sukuna / Domain-Expansion tier terrifying
    menace (~2.48s)! Sudden eerie reverse-suction vacuum -> razor-sharp eclipse slash ->
    earth-shattering sub-bass drop (BWAAAAM, 62Hz -> 24Hz distorted brassy sub) +
    unsettling dissonant bowed metal screech (tritone + minor 2nd horror strings) +
    trembling dark cavern void tail!
    """
    rng = np.random.default_rng(1701)
    dur = 2.48
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Sudden eerie reverse-suction vacuum (t=0.00..0.28s) into 28ms eerie dead-drop!
    n_vac = int(SR * 0.275)
    tv = np.arange(n_vac) / SR
    u_vac = tv / 0.275
    vac_env = (u_vac ** 2.8) * np.clip((0.275 - tv) / 0.008, 0.0, 1.0)
    vac_cut = 280.0 + 3600.0 * (u_vac ** 2.4)
    vac_l = svf_filter_sweep(rng.standard_normal(n_vac), vac_cut, q=3.2, mode="bp") * vac_env
    vac_r = svf_filter_sweep(rng.standard_normal(n_vac), vac_cut * 1.07, q=3.2, mode="bp") * vac_env
    vac_hum = np.sin(2.0 * np.pi * np.cumsum(90.0 + 340.0 * (u_vac ** 3.0)) / SR) * vac_env * 0.45
    mix_at(buf, np.stack([vac_l, vac_r], axis=-1) * 0.90 + pan_stereo(vac_hum, 0.0), 0.0, 0.95, 0.0)

    # 2. RAZOR-SHARP ECLIPSE SLASH transient at t=0.300s (Malevolent Shrine sever!)
    tsl = np.arange(int(SR * 0.28)) / SR
    slash_steel = (
        fft_filter(rng.standard_normal(len(tsl)), lo_hz=2600.0, hi_hz=12000.0, order=4) * np.exp(-tsl / 0.022) * 1.15
        + np.sin(2.0 * np.pi * np.cumsum(4800.0 * np.exp(-tsl / 0.025) + 1450.0) / SR) * np.exp(-tsl / 0.045) * 0.58
        + np.sin(2.0 * np.pi * 3190.0 * tsl) * np.exp(-tsl / 0.060) * 0.35
    )
    mix_at(buf, peak_soft_limit(slash_steel, 1.45), 0.300, 0.95, 0.08)

    # 3. EARTH-SHATTERING SUB-BASS DROP ("BWAAAAM!", 62Hz -> 24Hz distorted brassy sub)
    tb = np.maximum(0.0, t - 0.305)
    mb = (t >= 0.305).astype(np.float64)
    atk_b = np.clip(tb / 0.008, 0.0, 1.0)
    f_bwaam = 24.0 + 38.0 * np.exp(-tb / 0.28)
    ph_b = 2.0 * np.pi * np.cumsum(f_bwaam * mb) / SR
    trem = 1.0 + 0.12 * np.sin(2.0 * np.pi * 7.5 * tb) * np.clip((tb - 0.35) / 0.4, 0.0, 1.0)
    bwaam_raw = mb * atk_b * trem * (
        1.20 * np.sin(ph_b) * np.exp(-tb / 1.05)
        + 0.72 * np.sin(2.0 * ph_b) * np.exp(-tb / 0.85)
        + 0.48 * np.sin(3.0 * ph_b) * np.exp(-tb / 0.65)
        + 0.32 * np.sin(4.0 * ph_b) * np.exp(-tb / 0.48)
        + 0.20 * np.sin(5.0 * ph_b) * np.exp(-tb / 0.36)
    )
    bwaam = asym_saturate(bwaam_raw, drive=2.2)
    bwaam = fft_filter(bwaam, lo_hz=22.0, hi_hz=920.0, order=4)
    mix_at(buf, bwaam, 0.0, 1.25, 0.0)

    # Tectonic dark cavern rumble shockwave
    for ch in range(2):
        rumble = fft_filter(rng.standard_normal(n), lo_hz=28.0, hi_hz=260.0, order=4) * mb * atk_b * np.exp(-tb / 0.78) * 0.78
        buf[:, ch] += rumble

    # 4. Unsettling dissonant bowed-metal screech & horror strings (tritone + minor 2nd cluster!)
    th = np.maximum(0.0, t - 0.34)
    mh = (t >= 0.34).astype(np.float64)
    horror_env = mh * np.clip(th / 0.26, 0.0, 1.0) ** 1.4 * np.exp(-th / 1.25)
    dissonant_freqs = [
        (note_freq("D4"),  0.22, -0.52, 0.008),
        (note_freq("Eb4"), 0.24,  0.52, 0.011),
        (note_freq("Ab4"), 0.26, -0.35, 0.013),
        (note_freq("D5"),  0.20,  0.38, 0.009),
        (1415.0,           0.16, -0.68, 0.016),
        (2185.0,           0.12,  0.68, 0.018),
    ]
    for f0, g, pan, vib_d in dissonant_freqs:
        f_inst = f0 * (1.0 + 0.025 * np.sin(2.0 * np.pi * (0.65 + vib_d * 40) * th) + vib_d * np.sin(2.0 * np.pi * 6.8 * th))
        ph_h = 2.0 * np.pi * np.cumsum(f_inst * mh) / SR
        screech = (np.sin(ph_h) + 0.45 * np.sin(2.0 * ph_h) + 0.28 * np.sin(3.0 * ph_h)) * horror_env
        mix_at(buf, peak_soft_limit(screech, 1.35), 0.0, g, pan)

    # 5. Bowed iron/waterphone eerie metallic scrape texture
    scrape_l = fft_formant_bank(rng.standard_normal(n) * horror_env, [(980.0, 14.0, 0.55), (1790.0, 18.0, 0.48), (2890.0, 20.0, 0.35)])
    scrape_r = fft_formant_bank(rng.standard_normal(n) * horror_env, [(1045.0, 14.0, 0.55), (1910.0, 18.0, 0.48), (3050.0, 20.0, 0.35)])
    buf[:, 0] += scrape_l * 0.32
    buf[:, 1] += scrape_r * 0.32

    out = stereo_reverb_custom(buf, wet=0.38, decay=0.72, ir_sec=1.95, lp_hz=3600.0, seed=1702)
    out = fade_edges(peak_soft_limit(out, 1.30), 0.002, 0.14)
    save_wav("sfx_cutscene_ambush.wav", out, peak_db=-0.5)


def build_sfx_victory() -> None:
    """18. sfx_victory.wav [TWEAK] — Grand ~3.08s triumphant orchestral victory fanfare:
    crisp snare/timpani roll pickup -> glorious bold brass fanfare melody
    (C5-C5-C5-C5-G4-A4-C5-G5!) -> lush full-spectrum major chord resolution with
    shimmering cymbal swell & glittering golden harp cascade!
    """
    rng = np.random.default_rng(1801)
    dur = 3.08
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Crisp orchestral snare + timpani roll pickup (t=0.00..0.34s)
    for i in range(11):
        st_hit = i * 0.030
        vel = 0.22 + 0.78 * ((i / 10.0) ** 1.6)
        ts = np.arange(int(SR * 0.065)) / SR
        snare = (
            fft_filter(rng.standard_normal(len(ts)), lo_hz=900.0, hi_hz=6800.0, order=4) * np.exp(-ts / 0.022) * 0.75
            + np.sin(2.0 * np.pi * 215.0 * ts) * np.exp(-ts / 0.018) * 0.45
        )
        timp = np.sin(2.0 * np.pi * np.cumsum(note_freq("G2") * (1.0 + 0.18 * np.exp(-ts / 0.012))) / SR) * np.exp(-ts / 0.045) * 0.65
        mix_at(buf, snare, st_hit, 0.36 * vel, -0.18 if i % 2 == 0 else 0.18)
        mix_at(buf, timp, st_hit, 0.34 * vel, 0.0)

    # 2. Glorious bold brass fanfare melody: C5-C5-C5-C5 - G4 - A4 - C5 - G5!
    fanfare_mel = [
        (0.32, 0.11, "C5", "G4", "C3"),
        (0.44, 0.11, "C5", "G4", None),
        (0.56, 0.11, "C5", "E4", None),
        (0.68, 0.28, "C5", "G4", "C2"),
        (0.96, 0.22, "G4", "E4", "G2"),
        (1.18, 0.22, "A4", "F4", "F2"),
        (1.40, 0.20, "C5", "G4", "G2"),
        (1.60, 1.32, "G5", "E5", "C2"),
    ]
    for st, d, lead, harm, bass in fanfare_mel:
        mix_at(buf, synth_brass_horn(note_freq(lead), d, brightness=1.22, scoop_cents=-18.0), st, 0.72, 0.04)
        mix_at(buf, synth_brass_horn(note_freq(harm), d, brightness=0.95, scoop_cents=-12.0), st, 0.45, -0.22)
        if bass is not None:
            mix_at(buf, synth_brass_horn(note_freq(bass) * 2.0, d + 0.10, brightness=0.85, scoop_cents=-10.0, section=False), st, 0.42, 0.18)
            tt = np.arange(int(SR * 0.36)) / SR
            timp_hit = np.sin(2.0 * np.pi * np.cumsum(note_freq(bass) * (1.0 + 0.25 * np.exp(-tt / 0.018))) / SR) * np.exp(-tt / 0.16)
            mix_at(buf, peak_soft_limit(timp_hit, 1.25), st, 0.58, 0.0)

    # 3. Lush full-spectrum C Major 9 orchestral chord resolution at t=1.60s!
    res_brass = [("C3", 0.48, -0.40), ("G3", 0.44, 0.38), ("C4", 0.46, -0.25), ("E4", 0.44, 0.25), ("G4", 0.42, -0.15), ("C5", 0.50, 0.15)]
    for nn, g, pan in res_brass:
        mix_at(buf, synth_brass_horn(note_freq(nn), 1.35, brightness=1.18, scoop_cents=-10.0), 1.60, g, pan)

    mix_at(buf, synth_choir_pad([note_freq("C4"), note_freq("E4"), note_freq("G4"), note_freq("D5"), note_freq("G5")], 1.42), 1.56, 0.58, 0.0)
    mix_at(buf, synth_warm_strings(note_freq("C2"), 1.42, bright_hz=1100.0), 1.58, 0.52, 0.0)

    # 4. Shimmering orchestral cymbal swell into t=1.60s + crash tail!
    t_cym = np.arange(int(SR * 1.90)) / SR
    swell_env = np.where(t_cym < 0.46, (t_cym / 0.46) ** 2.4 * 0.42, np.exp(-(t_cym - 0.46) / 0.52))
    cym_l = fft_filter(rng.standard_normal(len(t_cym)), lo_hz=3200.0, hi_hz=12500.0, order=4) * swell_env
    cym_r = fft_filter(rng.standard_normal(len(t_cym)), lo_hz=3000.0, hi_hz=12800.0, order=4) * swell_env
    mix_at(buf, np.stack([cym_l, cym_r], axis=-1), 1.14, 0.30, 0.0)

    # 5. Glittering golden harp + celesta cascade across stereo (t=1.62..2.40s)
    cascade = ["C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6", "G6"]
    for i, nn in enumerate(cascade):
        st = 1.62 + i * 0.048
        pan = -0.60 + 1.20 * (i / (len(cascade) - 1))
        mix_at(buf, synth_nylon_harp(note_freq(nn), 0.95, warmth=0.46, rng=rng), st, 0.40, pan)
        mix_at(buf, synth_celesta(note_freq(nn), 0.72, shimmer=0.30), st, 0.26, -pan * 0.5)

    out = stereo_reverb_custom(buf, wet=0.36, decay=0.68, ir_sec=1.95, lp_hz=4800.0, seed=1802)
    out = fade_edges(out, 0.002, 0.16)
    save_wav("sfx_victory.wav", out, peak_db=-0.7)


def build_sfx_gameover() -> None:
    """19. sfx_gameover.wav [TWEAK] — Keep the solemn descending D Dorian dirge mood,
    elevated with a deep tolling cathedral funeral bell (D2/A2 bronze bell partials),
    warm mournful cello chord swell, and chilling reverberant dungeon fade (~2.48s)!
    """
    rng = np.random.default_rng(1901)
    dur = 2.48
    n = int(SR * dur)
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Deep tolling cathedral funeral bell (A2 solemn warning toll -> D2 final death toll!)
    mix_at(buf, synth_cathedral_bell(note_freq("A2"), 1.50, rng), 0.00, 0.46, -0.18)
    mix_at(buf, synth_cathedral_bell(note_freq("D2") * 2.0, 1.55, rng), 0.96, 0.64,  0.12)

    # 2. Beloved solemn descending D Dorian cadence (A4 -> G4 -> F4 -> D4)
    cadence = [(0.04, 0.34, "A4"), (0.36, 0.34, "G4"), (0.68, 0.38, "F4"), (1.02, 1.05, "D4")]
    for i, (st, d, nn) in enumerate(cadence):
        mix_at(buf, synth_warm_ocarina(note_freq(nn), d, vibrato=0.009, seed=i + 40), st, 0.42, 0.04)
        mix_at(buf, synth_nylon_harp(note_freq(nn), d + 0.45, warmth=0.68, rng=rng), st, 0.42, -0.25 + i * 0.16)

    # 3. Warm mournful cello / low strings chord swell (Dm: D2, A2, F3)
    mix_at(buf, synth_warm_strings(note_freq("D2"), 1.65, bright_hz=1100.0), 0.72, 0.56, 0.0)
    mix_at(buf, synth_warm_strings(note_freq("A2"), 1.55, bright_hz=1050.0), 0.85, 0.34, -0.22)
    mix_at(buf, synth_warm_strings(note_freq("F3"), 1.48, bright_hz=1000.0), 0.96, 0.28,  0.24)

    # 4. Chilling dark cavern wind sigh on the tail (t=1.22..2.37s)
    tw = np.arange(int(SR * 1.15)) / SR
    wind_env = np.clip(tw / 0.30, 0.0, 1.0) * np.exp(-tw / 0.52)
    wind_l = fft_filter(rng.standard_normal(len(tw)), lo_hz=160.0, hi_hz=680.0, order=4) * wind_env * 0.16
    wind_r = fft_filter(rng.standard_normal(len(tw)), lo_hz=140.0, hi_hz=640.0, order=4) * wind_env * 0.16
    mix_at(buf, np.stack([wind_l, wind_r], axis=-1), 1.22, 0.75, 0.0)

    out = stereo_reverb_custom(buf, wet=0.40, decay=0.74, ir_sec=2.05, lp_hz=3200.0, seed=1902)
    out = fade_edges(out, 0.002, 0.18)
    save_wav("sfx_gameover.wav", out, peak_db=-1.2)


# =============================================================================
# NEW FLOOR BGMs (Floors 9-11), 3 BOSS OSTs, & ENDING THEME (7 Tracks)
# =============================================================================

def build_bgm_floor_9() -> None:
    """bgm_floor_9.ogg — Eclipse Gallery (108 BPM, G Minor, 12 bars in 3/4 = 20.00s).
    Mysterious celestial harp & glassy celesta floating over velvety G-minor strings.
    """
    bpm = 108.0
    beat = 60.0 / bpm
    # 12 bars of graceful 3/4 celestial waltz -> 36 beats -> exact 20.00s seamless loop!
    chords = [
        ("G2", "D3", ["G3", "D4", "A4", "Bb4", "D5", "A4"]),   # Gm9
        ("Eb2", "Bb2", ["Eb3", "Bb3", "F4", "G4", "Bb4", "G4"]),  # Ebmaj9
        ("C2", "G2", ["C3", "G3", "D4", "Eb4", "G4", "D4"]),   # Cm9
        ("D2", "A2", ["D3", "A3", "C4", "F#4", "A4", "C4"]),   # D7
        ("G2", "D3", ["G3", "Bb3", "D4", "G4", "Bb4", "D4"]),  # Gm
        ("F2", "C3", ["F3", "C4", "G4", "A4", "C5", "A4"]),    # Fadd9
        ("Eb2", "Bb2", ["Eb3", "G3", "Bb3", "D4", "G4", "D4"]),  # Ebmaj7
        ("D2", "A2", ["D3", "A3", "D4", "F#4", "A4", "F#4"]),  # D
        ("C2", "G2", ["C3", "Eb3", "G3", "Bb3", "D4", "G3"]),  # Cm9
        ("G2", "D3", ["D3", "G3", "Bb3", "D4", "A4", "D4"]),   # Gm9/D
        ("Eb2", "Bb2", ["Eb3", "Bb3", "D4", "G4", "Bb4", "G4"]),  # Ebmaj7
        ("D2", "A2", ["D3", "A3", "C4", "G4", "F#4", "A3"]),   # D7sus4 -> D7
    ]

    # Haunting starlight melody (warm ocarina + doubled glassy celesta glints)
    melody = [
        (0.0, 2.0, "D5"), (2.0, 1.0, "F5"),
        (3.0, 2.0, "G5"), (5.0, 1.0, "D5"),
        (6.0, 1.5, "Eb5"), (7.5, 0.5, "D5"), (8.0, 1.0, "C5"),
        (9.0, 2.5, "A4"),
        (12.0, 2.0, "Bb4"), (14.0, 1.0, "D5"),
        (15.0, 2.0, "C5"), (17.0, 1.0, "A4"),
        (18.0, 2.0, "Bb4"), (20.0, 1.0, "G4"),
        (21.0, 2.5, "A4"),
        (24.0, 1.5, "G5"), (25.5, 0.5, "F5"), (26.0, 1.0, "Eb5"),
        (27.0, 2.0, "D5"), (29.0, 1.0, "Bb4"),
        (30.0, 2.0, "C5"), (32.0, 1.0, "Bb4"),
        (33.0, 2.6, "A4"),
    ]

    loop_dur = len(chords) * 3.0 * beat
    rng = np.random.default_rng(9001)
    drum_lo = synth_deep_frame_drum(False)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, fifth, arp) in enumerate(chords):
            tb = base_t + bi * 3.0 * beat
            # Velvety celestial strings pad
            mix_at(buf, synth_warm_strings(note_freq(bass), 3.0 * beat + 0.35, bright_hz=1300.0), tb, 0.25, 0.0)
            mix_at(buf, synth_warm_strings(note_freq(fifth), 3.0 * beat + 0.30, bright_hz=1200.0), tb, 0.11, 0.10)

            # Rolling 6-note celestial harp arpeggio
            for si, nn in enumerate(arp):
                ts = tb + si * 0.5 * beat
                pan = -0.50 + 1.00 * (si / 5.0)
                vel = 0.28 if si in (0, 3) else 0.21
                mix_at(buf, synth_nylon_harp(note_freq(nn), 1.55, warmth=0.42, rng=rng), ts, vel, pan)
                # Glassy celesta starlight pings on alternating celestial steps
                if si in (0, 4):
                    mix_at(buf, synth_celesta(note_freq(nn) * 2.0, 1.45, shimmer=0.30), ts, 0.13, -pan * 0.85)

            # Subtle glassy crystal marimba echo on odd bars
            if bi % 2 == 1:
                mix_at(buf, synth_crystal_marimba(note_freq(arp[2]) * 2.0, 1.2, rng=rng, metallic=0.45), tb + 1.5 * beat, 0.11, 0.42 if bi % 4 == 1 else -0.42)

            # Very gentle heartbeat frame drum on beat 1 of alternate bars
            if bi % 2 == 0:
                mix_at(buf, drum_lo, tb, 0.10, 0.0)

        for i, (sb, db, nn) in enumerate(melody):
            t_n = base_t + sb * beat
            mix_at(buf, synth_warm_ocarina(note_freq(nn), db * beat * 0.96, vibrato=0.0085, seed=i + 90), t_n, 0.28, 0.06)
            mix_at(buf, synth_celesta(note_freq(nn), db * beat + 0.35, shimmer=0.25), t_n, 0.14, -0.18)

    loop = render_seamless_loop(loop_dur, fill, wet=0.44, decay=0.72, lp_hz=3800.0, seed=909)
    save_ogg("bgm_floor_9", loop, peak_db=-3.0)


def build_bgm_floor_10() -> None:
    """bgm_floor_10.ogg — Shattered Bastion (116 BPM, B Minor, 12 bars in 4/4 = 24.83s).
    Martial somber lute, velvety low strings, distant bastion march drums, & solemn horn lament.
    """
    bpm = 116.0
    beat = 60.0 / bpm
    # 12 bars in 4/4 = 48 beats -> 24.83s seamless loop!
    chords = [
        ("B1", "F#2", ["B2", "F#3", "B3", "D4", "F#4", "D4", "B3", "F#3"]),   # Bm
        ("G2", "D3",  ["G3", "B3", "D4", "G4", "D4", "B3", "G3", "D3"]),      # G
        ("E2", "B2",  ["E3", "G3", "B3", "E4", "B3", "G3", "E3", "B2"]),      # Em
        ("F#2", "C#3", ["F#3", "A#3", "C#4", "F#4", "C#4", "A#3", "F#3", "C#3"]),  # F#
        ("B1", "F#2", ["B2", "D3", "F#3", "B3", "D4", "B3", "F#3", "D3"]),    # Bm
        ("A1", "E2",  ["A2", "E3", "A3", "C#4", "E4", "C#4", "A3", "E3"]),    # A
        ("G2", "D3",  ["G3", "D4", "G4", "B4", "G4", "D4", "B3", "D4"]),      # G
        ("F#2", "C#3", ["F#3", "C#4", "F#4", "A#4", "F#4", "C#4", "A#3", "C#4"]),  # F#
        ("E2", "B2",  ["E3", "B3", "E4", "G4", "B4", "G4", "E4", "B3"]),      # Em
        ("D2", "A2",  ["D3", "A3", "D4", "F#4", "A4", "F#4", "D4", "A3"]),    # D
        ("C#2", "G2", ["C#3", "G3", "B3", "E4", "B3", "G3", "E3", "G3"]),     # C#m7b5
        ("F#2", "C#3", ["F#3", "C#4", "E4", "A#4", "F#4", "C#4", "A#3", "F#3"]),   # F#7
    ]

    # Martial noble lament melody (French horn & somber legato violin alternating/blending)
    melody = [
        (0.0, 1.5, "F#4"), (1.5, 0.5, "G4"), (2.0, 1.0, "A4"), (3.0, 1.0, "B4"),
        (4.0, 2.0, "D5"), (6.0, 1.5, "B4"), (7.5, 0.5, "A4"),
        (8.0, 2.0, "G4"), (10.0, 1.0, "F#4"), (11.0, 1.0, "E4"),
        (12.0, 3.0, "F#4"),
        (16.0, 1.5, "B4"), (17.5, 0.5, "C#5"), (18.0, 1.0, "D5"), (19.0, 1.0, "F#5"),
        (20.0, 2.0, "E5"), (22.0, 1.5, "C#5"), (23.5, 0.5, "A4"),
        (24.0, 2.0, "B4"), (26.0, 1.0, "D5"), (27.0, 1.0, "B4"),
        (28.0, 3.0, "A#4"),
        (32.0, 1.5, "G4"), (33.5, 0.5, "A4"), (34.0, 1.0, "B4"), (35.0, 1.0, "E5"),
        (36.0, 2.0, "D5"), (38.0, 1.5, "A4"), (39.5, 0.5, "F#4"),
        (40.0, 2.0, "G4"), (42.0, 1.0, "E4"), (43.0, 1.0, "G4"),
        (44.0, 3.2, "F#4"),
    ]

    loop_dur = len(chords) * 4.0 * beat
    rng = np.random.default_rng(10010)
    drum_hi = synth_deep_frame_drum(True)
    drum_lo = synth_deep_frame_drum(False)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, fifth, arp) in enumerate(chords):
            tb = base_t + bi * 4.0 * beat
            # Somber low strings foundation
            mix_at(buf, synth_warm_strings(note_freq(bass), 4.0 * beat + 0.30, bright_hz=1250.0), tb, 0.28, -0.08)
            mix_at(buf, synth_warm_strings(note_freq(fifth), 4.0 * beat + 0.25, bright_hz=1100.0), tb, 0.13, 0.12)

            # Martial somber lute arpeggios
            for si, nn in enumerate(arp):
                ts = tb + si * 0.5 * beat
                pan = -0.42 + 0.84 * (si / 7.0)
                vel = 0.30 if si in (0, 4) else 0.21
                mix_at(buf, synth_lute_pluck(note_freq(nn), 1.15, rng=rng), ts, vel, pan)

            # Distant martial drum cadence (steady bastion watch march)
            mix_at(buf, drum_hi, tb, 0.22, -0.08)
            mix_at(buf, drum_lo, tb + 1.5 * beat, 0.13, 0.10)
            mix_at(buf, drum_hi, tb + 2.0 * beat, 0.18, 0.06)
            mix_at(buf, drum_lo, tb + 3.0 * beat, 0.14, -0.08)
            if bi % 4 == 3:
                mix_at(buf, synth_war_timpani(note_freq(bass), 0.55, accent=0.65, rng=rng), tb + 3.5 * beat, 0.22, 0.0)

        # Solemn noble horn + legato strings lament
        for i, (sb, db, nn) in enumerate(melody):
            t_n = base_t + sb * beat
            if sb < 16.0 or sb >= 32.0:
                mix_at(buf, synth_brass_horn(note_freq(nn), db * beat * 0.94, brightness=0.72, scoop_cents=-16.0, section=True), t_n, 0.30, -0.06)
                mix_at(buf, synth_warm_ocarina(note_freq(nn) * 2.0, db * beat * 0.92, vibrato=0.007, seed=i), t_n, 0.11, 0.16)
            else:
                mix_at(buf, synth_legato_violin(note_freq(nn), db * beat * 0.96, vibrato=0.0085, bright_hz=2600.0, seed=i + 10), t_n, 0.34, 0.08)
                mix_at(buf, synth_brass_horn(note_freq(nn) * 0.5, db * beat * 0.92, brightness=0.62, scoop_cents=-12.0, section=False), t_n, 0.18, -0.18)

    loop = render_seamless_loop(loop_dur, fill, wet=0.38, decay=0.66, lp_hz=3500.0, seed=1010)
    save_ogg("bgm_floor_10", loop, peak_db=-3.0)


def build_bgm_floor_11() -> None:
    """bgm_floor_11.ogg — Threshold of the Hollow (98 BPM, F# Phrygian, 8 bars = 19.59s).
    Ominous quiet tension, pulsing sub-strings, echoing cathedral bells & whispered choir
    building dread right before Floor 12!
    """
    bpm = 98.0
    beat = 60.0 / bpm
    # 8 bars in 4/4 = 32 beats -> 19.59s seamless loop!
    chords = [
        ("F#1", "C#2", ["F#2", "C#3", "F#3", "G3", "C#4", "G3", "F#3", "C#3"], ["F#3", "C#4", "G4"]),
        ("G1",  "D2",  ["G2", "D3", "G3", "B3", "D4", "B3", "G3", "D3"],       ["G3", "D4", "B4"]),
        ("F#1", "C#2", ["F#2", "C#3", "E3", "A3", "C#4", "A3", "E3", "C#3"],   ["F#3", "A3", "E4"]),
        ("E1",  "B1",  ["E2", "B2", "E3", "G3", "B3", "G3", "E3", "B2"],       ["E3", "G3", "B3"]),
        ("G1",  "D2",  ["G2", "D3", "F#3", "B3", "D4", "B3", "F#3", "D3"],     ["G3", "B3", "F#4"]),
        ("F#1", "C#2", ["F#2", "C#3", "F#3", "A3", "C#4", "A3", "F#3", "C#3"], ["F#3", "A3", "C#4"]),
        ("G1",  "C#2", ["G2", "C#3", "F#3", "G3", "B3", "G3", "F#3", "C#3"],   ["G3", "C#4", "F#4"]),
        ("F#1", "C#2", ["F#2", "C#3", "F#3", "G3", "A3", "G3", "F#3", "C#3"],  ["F#3", "C#4", "F#4"]),
    ]

    # Sparse echoing ominous bells & hushed dark violin sighs
    bell_events = [
        (0.0, "F#4", -0.45, 0.24),
        (4.0, "G4",   0.45, 0.22),
        (8.0, "A4",  -0.38, 0.20),
        (12.0, "E4",  0.38, 0.22),
        (16.0, "B4", -0.42, 0.20),
        (20.0, "C#5", 0.44, 0.18),
        (24.0, "G4", -0.48, 0.24),
        (28.0, "F#4", 0.00, 0.26),
    ]
    sigh_melody = [
        (2.0, 2.5, "C#5"), (6.0, 2.0, "D5"), (10.0, 2.5, "C#5"), (14.0, 2.0, "B4"),
        (18.0, 2.5, "D5"), (22.0, 2.0, "C#5"), (26.0, 2.0, "G4"), (28.5, 3.0, "F#4"),
    ]

    loop_dur = len(chords) * 4.0 * beat
    rng = np.random.default_rng(11011)
    drum_hi = synth_deep_frame_drum(True)
    drum_lo = synth_deep_frame_drum(False)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, fifth, arp, choir_notes) in enumerate(chords):
            tb = base_t + bi * 4.0 * beat
            # Deep ominous pulsing sub-strings
            mix_at(buf, synth_warm_strings(note_freq(bass) * 2.0, 4.0 * beat + 0.40, bright_hz=780.0), tb, 0.30, 0.0)
            mix_at(buf, synth_warm_strings(note_freq(fifth) * 2.0, 4.0 * beat + 0.35, bright_hz=920.0), tb, 0.15, -0.15)
            # Subtle ominous eighth-note pulsing low cello throb
            for p_step in range(4):
                tp = tb + p_step * beat
                mix_at(buf, synth_spiccato_string(note_freq(bass) * 2.0, 0.55 * beat, bright_hz=680.0, rng=rng), tp, 0.16 if p_step in (0, 2) else 0.11, 0.0)

            # Eerie spectral choir whispers on odd/tense bars
            if bi in (0, 2, 4, 6):
                choir = synth_choir_pad([note_freq(n) for n in choir_notes], 4.0 * beat + 0.5)
                mix_at(buf, choir, tb, 0.24, 0.0)

            # Hushed dark cavern harp motif
            for si, nn in enumerate(arp):
                ts = tb + si * 0.5 * beat
                pan = -0.52 + 1.04 * (si / 7.0)
                mix_at(buf, synth_nylon_harp(note_freq(nn), 1.65, warmth=0.72, rng=rng), ts, 0.20 if si % 2 == 0 else 0.14, pan)

            # Slow dread heartbeat drum pulse
            mix_at(buf, drum_hi, tb, 0.18, 0.0)
            mix_at(buf, drum_lo, tb + 0.5 * beat, 0.11, 0.0)
            mix_at(buf, drum_lo, tb + 2.5 * beat, 0.12, -0.06)

        # Echoing bronze cathedral bells tolling across the threshold
        for sb, nn, pan, g in bell_events:
            mix_at(buf, synth_cathedral_bell(note_freq(nn), 2.4, rng), base_t + sb * beat, g, pan)

        # Haunting slow Phrygian violin sighs
        for i, (sb, db, nn) in enumerate(sigh_melody):
            mix_at(buf, synth_legato_violin(note_freq(nn), db * beat, vibrato=0.009, bright_hz=2100.0, seed=i + 111), base_t + sb * beat, 0.24, 0.12 if i % 2 == 0 else -0.12)

    loop = render_seamless_loop(loop_dur, fill, wet=0.48, decay=0.78, lp_hz=3100.0, seed=1111)
    save_ogg("bgm_floor_11", loop, peak_db=-3.0)


def build_bgm_boss_vaelkor() -> None:
    """bgm_boss_vaelkor.ogg — Floor 4 Boss 1: Vaelkor, the Chained Colossus
    (132 BPM, D Minor / Phrygian, 12 bars = 21.82s).
    Heroic, high-stakes Zelda/Castlevania dragon-slayer duel: urgent driving low-string
    ostinato, thunderous war-timpani, soaring heroic brass/horn melody, shimmering
    amethyst harp arpeggios, & heavy iron chain accents!
    """
    bpm = 132.0
    beat = 60.0 / bpm
    # 12 bars in 4/4 = 48 beats -> 21.82s seamless loop!
    bars_spec = [
        # (bass, ostinato_notes, harp_arp)
        ("D2",  ["D2", "D2", "A2", "D2", "F2", "D2", "A2", "Eb2"], ["D4", "A4", "D5", "F5", "A4", "F5", "D5", "A4"]),
        ("Eb2", ["Eb2", "Eb2", "Bb2", "Eb2", "G2", "Eb2", "Bb2", "F2"], ["Eb4", "Bb4", "Eb5", "G5", "Bb4", "G5", "Eb5", "Bb4"]),
        ("C2",  ["C2", "C2", "G2", "C2", "Eb2", "C2", "G2", "Bb1"], ["C4", "G4", "C5", "Eb5", "G4", "Eb5", "C5", "G4"]),
        ("A1",  ["A1", "A1", "E2", "A1", "C#2", "A1", "E2", "G2"], ["A3", "E4", "A4", "C#5", "E5", "C#5", "A4", "E4"]),
        ("D2",  ["D2", "D2", "A2", "D2", "F2", "D2", "A2", "C2"], ["D4", "F4", "A4", "D5", "F5", "D5", "A4", "F4"]),
        ("Bb1", ["Bb1", "Bb1", "F2", "Bb1", "D2", "Bb1", "F2", "A1"], ["Bb3", "F4", "Bb4", "D5", "F5", "D5", "Bb4", "F4"]),
        ("G2",  ["G2", "G2", "D3", "G2", "Bb2", "G2", "D3", "F2"], ["G3", "D4", "G4", "Bb4", "D5", "Bb4", "G4", "D4"]),
        ("A1",  ["A1", "A1", "E2", "A1", "G2", "F2", "E2", "C#2"], ["A3", "E4", "A4", "C#5", "E5", "C#5", "A4", "E4"]),
        # Section B — heroic dragon-slayer lift!
        ("Bb1", ["Bb1", "Bb1", "F2", "Bb1", "D2", "Bb1", "F2", "D2"], ["Bb3", "F4", "Bb4", "D5", "F5", "D5", "Bb4", "F4"]),
        ("C2",  ["C2", "C2", "G2", "C2", "E2", "C2", "G2", "E2"], ["C4", "G4", "C5", "E5", "G5", "E5", "C5", "G4"]),
        ("Eb2", ["Eb2", "Eb2", "Bb2", "Eb2", "G2", "Eb2", "Bb2", "G2"], ["Eb4", "Bb4", "Eb5", "G5", "Bb5", "G5", "Eb5", "Bb4"]),
        ("A1",  ["A1", "A1", "E2", "A1", "C#2", "E2", "G2", "A2"], ["A3", "E4", "G4", "C#5", "E5", "C#5", "A4", "E4"]),
    ]

    # Soaring heroic brass/horn duel melody: (start_beat, dur_beats, lead_note, harm_note)
    brass_mel = [
        # Bars 1-4: Urgent Phrygian-tinged heroic call
        (0.0, 1.0, "D4", "A3"), (1.0, 0.5, "F4", "D4"), (1.5, 0.5, "G4", "D4"), (2.0, 1.5, "A4", "F4"), (3.5, 0.5, "Bb4", "G4"),
        (4.0, 1.5, "G4", "Eb4"), (5.5, 0.5, "F4", "D4"), (6.0, 1.5, "Eb4", "Bb3"), (7.5, 0.5, "F4", "D4"),
        (8.0, 1.0, "G4", "Eb4"), (9.0, 1.0, "Eb4", "C4"), (10.0, 1.0, "F4", "C4"), (11.0, 1.0, "G4", "Eb4"),
        (12.0, 3.0, "A4", "E4"), (15.0, 1.0, "G4", "E4"),
        # Bars 5-8: Answering dragon-slayer surge!
        (16.0, 1.0, "A4", "F4"), (17.0, 0.5, "Bb4", "F4"), (17.5, 0.5, "C5", "A4"), (18.0, 1.5, "D5", "A4"), (19.5, 0.5, "C5", "A4"),
        (20.0, 1.5, "Bb4", "F4"), (21.5, 0.5, "A4", "F4"), (22.0, 2.0, "F4", "D4"),
        (24.0, 1.0, "G4", "D4"), (25.0, 1.0, "A4", "F4"), (26.0, 1.0, "Bb4", "G4"), (27.0, 1.0, "D5", "Bb4"),
        (28.0, 3.0, "C#5", "A4"), (31.0, 1.0, "A4", "E4"),
        # Bars 9-12: Climactic soaring anthem!
        (32.0, 1.5, "D5", "Bb4"), (33.5, 0.5, "C5", "A4"), (34.0, 1.0, "Bb4", "F4"), (35.0, 1.0, "D5", "Bb4"),
        (36.0, 1.5, "E5", "C5"), (37.5, 0.5, "D5", "Bb4"), (38.0, 1.0, "C5", "G4"), (39.0, 1.0, "E5", "C5"),
        (40.0, 1.5, "Eb5", "Bb4"), (41.5, 0.5, "D5", "Bb4"), (42.0, 1.0, "Bb4", "G4"), (43.0, 1.0, "G4", "Eb4"),
        (44.0, 2.5, "A4", "E4"), (46.5, 1.2, "C#5", "A4"),
    ]

    loop_dur = len(bars_spec) * 4.0 * beat
    rng = np.random.default_rng(4040)
    drum_hi = synth_deep_frame_drum(True)
    drum_lo = synth_deep_frame_drum(False)
    chain = synth_chain_clank(rng)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, ost, arp) in enumerate(bars_spec):
            tb = base_t + bi * 4.0 * beat
            # Warm dark brass/cello sustain underneath for orchestral glue
            mix_at(buf, synth_warm_strings(note_freq(bass), 4.0 * beat + 0.25, bright_hz=1100.0), tb, 0.24, 0.0)

            # Urgent driving 8th-note low-string spiccato ostinato!
            for si, onn in enumerate(ost):
                ts = tb + si * 0.5 * beat
                accent = 0.34 if si in (0, 3, 6) else 0.22
                mix_at(buf, synth_spiccato_string(note_freq(onn) * 2.0, 0.48 * beat, bright_hz=1900.0, rng=rng), ts, accent, -0.22 if si % 2 == 0 else 0.22)

            # Shimmering amethyst harp arpeggios weaving wide stereo!
            for si, ann in enumerate(arp):
                ts = tb + si * 0.5 * beat
                pan = -0.58 + 1.16 * (si / 7.0)
                mix_at(buf, synth_nylon_harp(note_freq(ann), 1.10, warmth=0.44, rng=rng), ts, 0.20, pan)

            # Thunderous war-timpani & battle drums!
            mix_at(buf, synth_war_timpani(note_freq(bass), 0.62, accent=1.0, rng=rng), tb, 0.36, -0.10)
            mix_at(buf, drum_hi, tb, 0.26, 0.0)
            mix_at(buf, drum_lo, tb + 0.75 * beat, 0.18, 0.15)
            mix_at(buf, drum_hi, tb + 1.5 * beat, 0.22, -0.12)
            mix_at(buf, synth_war_timpani(note_freq(bass) * 1.5, 0.48, accent=0.78, rng=rng), tb + 2.0 * beat, 0.28, 0.12)
            mix_at(buf, drum_lo, tb + 2.5 * beat, 0.20, -0.10)
            mix_at(buf, drum_hi, tb + 3.0 * beat, 0.24, 0.08)
            mix_at(buf, drum_lo, tb + 3.5 * beat, 0.20, 0.0)
            if bi % 4 == 3:
                # Heroic bar-4 timpani roll turnaround
                for k in range(4):
                    mix_at(buf, synth_war_timpani(note_freq(bass), 0.32, accent=0.6 + 0.12 * k, rng=rng), tb + (3.0 + k * 0.25) * beat, 0.26, -0.18 + 0.12 * k)

            # Subtle Vaelkor iron chain-clank signature on bars 0, 4, 8
            if bi % 4 == 0:
                mix_at(buf, chain, tb + 2.0 * beat, 0.18, 0.35 if bi % 8 == 0 else -0.35)

        # Soaring heroic brass/horn melody & harmony
        for sb, db, lead, harm in brass_mel:
            t_n = base_t + sb * beat
            mix_at(buf, synth_brass_horn(note_freq(lead), db * beat * 0.94, brightness=1.08, scoop_cents=-20.0, section=True), t_n, 0.42, 0.06)
            mix_at(buf, synth_brass_horn(note_freq(harm), db * beat * 0.92, brightness=0.82, scoop_cents=-12.0, section=False), t_n, 0.22, -0.24)
            # Subtle soaring strings doubling the anthem on bars 9-12
            if sb >= 32.0:
                mix_at(buf, synth_legato_violin(note_freq(lead) * 2.0, db * beat * 0.94, vibrato=0.007, bright_hz=2600.0, seed=int(sb)), t_n, 0.16, -0.16)

    loop = render_seamless_loop(loop_dur, fill, wet=0.34, decay=0.60, lp_hz=3600.0, seed=4044)
    save_ogg("bgm_boss_vaelkor", loop, peak_db=-3.0)


def build_bgm_boss_kragmora() -> None:
    """bgm_boss_kragmora.ogg — Floor 8 Boss 2: Kragmora, the Pyrite Maw
    (126 BPM, E Phrygian Dominant, 12 bars = 22.86s).
    Relentless unstoppable ticking-clock quarry behemoth: rhythmic anvil-percussion pulse,
    ticking clockwork clicks on offbeats, brooding low brass & resonant crystalline
    pyrite marimba/bell accents!
    """
    bpm = 126.0
    beat = 60.0 / bpm
    # 12 bars in 4/4 = 48 beats -> 22.86s seamless loop!
    # E Phrygian Dominant: E - F - G# - A - B - C - D
    bars_spec = [
        ("E2", "B2",  ["E4", "F4", "G#4", "B4", "C5", "B4", "G#4", "F4"]),
        ("F2", "C3",  ["F4", "A4", "C5", "F5", "E5", "C5", "A4", "F4"]),
        ("E2", "B2",  ["E4", "G#4", "B4", "D5", "C5", "B4", "G#4", "E4"]),
        ("D2", "A2",  ["D4", "F4", "A4", "D5", "C5", "A4", "F4", "D4"]),
        ("E2", "B2",  ["E4", "F4", "G#4", "B4", "E5", "D5", "C5", "B4"]),
        ("C2", "G2",  ["C4", "E4", "G4", "C5", "B4", "G4", "E4", "C4"]),
        ("F2", "C3",  ["F4", "G#4", "C5", "F5", "C5", "G#4", "F4", "C4"]),
        ("E2", "B2",  ["E4", "G#4", "B4", "E5", "B4", "G#4", "F4", "E4"]),
        # Section B — grinding quarry engine climax!
        ("A1", "E2",  ["A3", "C4", "E4", "A4", "B4", "A4", "E4", "C4"]),
        ("F2", "C3",  ["F4", "A4", "C5", "E5", "D5", "C5", "A4", "F4"]),
        ("G2", "D3",  ["G4", "B4", "D5", "F5", "E5", "D5", "B4", "G4"]),
        ("E2", "B2",  ["E4", "G#4", "B4", "D5", "F5", "D5", "B4", "G#4"]),
    ]

    # Brooding menacing low brass statements (bar-anchored heavy quarry roars!)
    low_brass = [
        (0.0, 2.0, "E3", "B2"), (2.0, 1.5, "F3", "C3"), (3.5, 0.5, "E3", "B2"),
        (4.0, 2.0, "F3", "C3"), (6.0, 2.0, "G#3", "E3"),
        (8.0, 1.5, "B3", "E3"), (9.5, 0.5, "C4", "F3"), (10.0, 2.0, "G#3", "E3"),
        (12.0, 2.5, "F3", "D3"), (14.5, 1.5, "D3", "A2"),
        (16.0, 2.0, "E3", "B2"), (18.0, 1.0, "G#3", "E3"), (19.0, 1.0, "B3", "E3"),
        (20.0, 2.5, "C4", "G3"), (22.5, 1.5, "B3", "G3"),
        (24.0, 2.0, "A3", "F3"), (26.0, 1.0, "G#3", "F3"), (27.0, 1.0, "F3", "C3"),
        (28.0, 3.2, "E3", "B2"),
        (32.0, 2.0, "A3", "E3"), (34.0, 1.0, "C4", "A3"), (35.0, 1.0, "B3", "E3"),
        (36.0, 2.0, "C4", "F3"), (38.0, 2.0, "A3", "F3"),
        (40.0, 1.5, "B3", "G3"), (41.5, 0.5, "D4", "G3"), (42.0, 2.0, "F4", "B3"),
        (44.0, 2.0, "E4", "G#3"), (46.0, 1.5, "B3", "E3"),
    ]

    # Angular crystalline pyrite bell lead accents over the quarry machine
    bell_motifs = [
        (0.0, "E5"), (1.0, "F5"), (1.5, "G#5"), (2.5, "B5"),
        (4.0, "C6"), (5.0, "B5"), (6.0, "A5"), (7.0, "F5"),
        (8.0, "G#5"), (9.0, "B5"), (10.0, "C6"), (11.0, "G#5"),
        (12.0, "F5"), (13.0, "D5"), (14.0, "F5"), (15.0, "E5"),
        (16.0, "E5"), (17.0, "G#5"), (18.0, "B5"), (19.0, "E6"),
        (20.0, "C6"), (21.5, "B5"), (22.5, "G5"),
        (24.0, "F5"), (25.0, "G#5"), (26.0, "C6"), (27.0, "A5"),
        (28.0, "G#5"), (29.5, "F5"), (30.5, "E5"),
        (32.0, "A5"), (33.0, "C6"), (34.0, "E6"), (35.0, "C6"),
        (36.0, "F6"), (37.5, "E6"), (38.5, "C6"),
        (40.0, "D6"), (41.5, "B5"), (42.5, "G#5"),
        (44.0, "B5"), (45.0, "G#5"), (46.0, "F5"), (47.0, "E5"),
    ]

    loop_dur = len(bars_spec) * 4.0 * beat
    rng = np.random.default_rng(8080)
    tick_hi = synth_clockwork_tick(True, rng)
    tick_lo = synth_clockwork_tick(False, rng)
    drum_hi = synth_deep_frame_drum(True)
    anvil_1 = synth_anvil_strike(0.38, rng, pitch_scale=0.92, velocity=0.82)
    anvil_2 = synth_anvil_strike(0.34, rng, pitch_scale=1.08, velocity=0.68)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, fifth, marimba_seq) in enumerate(bars_spec):
            tb = base_t + bi * 4.0 * beat
            # Heavy brooding quarry sub-strings
            mix_at(buf, synth_warm_strings(note_freq(bass), 4.0 * beat + 0.25, bright_hz=900.0), tb, 0.26, 0.0)
            # Grinding spiccato bass pulse on beats 1, 2.5, 3
            for bo, vel in [(0.0, 0.34), (1.0, 0.22), (1.5, 0.26), (2.0, 0.30), (3.0, 0.24), (3.5, 0.28)]:
                mix_at(buf, synth_spiccato_string(note_freq(bass), 0.42 * beat, bright_hz=1150.0, rng=rng), tb + bo * beat, vel, -0.10)

            # Relentless anvil-percussion pulse + deep quarry war-timpani!
            mix_at(buf, synth_war_timpani(note_freq(bass), 0.56, accent=0.95, rng=rng), tb, 0.38, 0.0)
            mix_at(buf, drum_hi, tb, 0.24, -0.05)
            mix_at(buf, anvil_1, tb + 1.0 * beat, 0.22, -0.34)
            mix_at(buf, synth_war_timpani(note_freq(bass), 0.46, accent=0.80, rng=rng), tb + 2.0 * beat, 0.30, 0.08)
            mix_at(buf, anvil_2, tb + 3.0 * beat, 0.24,  0.34)
            if bi % 2 == 1:
                mix_at(buf, anvil_2, tb + 3.5 * beat, 0.16, -0.22)

            # UNSTOPPABLE TICKING CLOCKWORK CLICKS on offbeats (0.5, 1.5, 2.5, 3.5)!
            for k, off in enumerate((0.5, 1.5, 2.5, 3.5)):
                tk = tick_hi if k % 2 == 0 else tick_lo
                pan_tk = 0.46 if k % 2 == 0 else -0.46
                mix_at(buf, tk, tb + off * beat, 0.30, pan_tk)

            # Resonant crystalline pyrite marimba 8th-note quarry arpeggios!
            for si, mnn in enumerate(marimba_seq):
                ts = tb + si * 0.5 * beat
                pan = -0.48 + 0.96 * (si / 7.0)
                mix_at(buf, synth_crystal_marimba(note_freq(mnn), 0.52, rng=rng, metallic=0.48), ts, 0.24 if si in (0, 3, 6) else 0.17, pan)

        # Brooding menacing low brass statements
        for sb, db, n1, n2 in low_brass:
            t_n = base_t + sb * beat
            mix_at(buf, synth_brass_horn(note_freq(n1), db * beat * 0.94, brightness=0.88, scoop_cents=-24.0, section=True), t_n, 0.38, -0.06)
            mix_at(buf, synth_brass_horn(note_freq(n2), db * beat * 0.92, brightness=0.72, scoop_cents=-16.0, section=False), t_n, 0.24, 0.16)

        # Crystalline pyrite bell / celesta lead accents
        for sb, nn in bell_motifs:
            t_n = base_t + sb * beat
            pan = -0.28 if int(sb) % 2 == 0 else 0.28
            mix_at(buf, synth_celesta(note_freq(nn), 0.85, shimmer=0.32), t_n, 0.22, pan)
            mix_at(buf, synth_crystal_marimba(note_freq(nn) * 0.5, 0.65, rng=rng, metallic=0.52), t_n, 0.18, -pan * 0.6)

    loop = render_seamless_loop(loop_dur, fill, wet=0.32, decay=0.56, lp_hz=3800.0, seed=8088)
    save_ogg("bgm_boss_kragmora", loop, peak_db=-3.0)


def build_bgm_boss_sovereign() -> None:
    """bgm_boss_sovereign.ogg — Floor 12 Final Boss: The Hollow Sovereign
    (138 BPM, C# Minor, 12 bars = 20.87s).
    Monumental final-boss cathedral masterpiece: towering dark pipe-organ chords,
    haunted spectral choir pad, driving frantic violin/strings arpeggios, crushing
    war drums & cathedral bell tolls, unforgettable dark-fantasy climax!
    """
    bpm = 138.0
    beat = 60.0 / bpm
    # 12 bars in 4/4 = 48 beats -> 20.87s seamless loop!
    bars_spec = [
        # (bass, organ_chord, choir_chord, string_arp_8ths)
        ("C#2", ["C#3", "G#3", "C#4", "E4"],  ["C#4", "E4", "G#4", "C#5"], ["C#4", "E4", "G#4", "C#5", "G#4", "E4", "G#4", "C#5"]),
        ("A1",  ["A2", "E3", "A3", "C#4"],    ["A3", "C#4", "E4", "A4"],   ["A3", "C#4", "E4", "A4", "E4", "C#4", "E4", "A4"]),
        ("F#1", ["F#2", "C#3", "F#3", "A3"],  ["F#3", "A3", "C#4", "F#4"], ["F#3", "A3", "C#4", "F#4", "C#4", "A3", "C#4", "F#4"]),
        ("G#1", ["G#2", "D#3", "G#3", "C4"],  ["G#3", "C4", "D#4", "G#4"], ["G#3", "C4", "D#4", "G#4", "D#4", "C4", "D#4", "G#4"]),
        ("C#2", ["C#3", "E3", "G#3", "C#4"],  ["C#4", "E4", "G#4", "B4"],  ["C#4", "G#4", "E4", "C#5", "B4", "G#4", "E4", "G#4"]),
        ("B1",  ["B2", "F#3", "B3", "D#4"],   ["B3", "D#4", "F#4", "B4"],  ["B3", "D#4", "F#4", "B4", "F#4", "D#4", "F#4", "B4"]),
        ("A1",  ["A2", "E3", "A3", "C#4"],    ["A3", "C#4", "E4", "B4"],   ["A3", "E4", "C#4", "A4", "G#4", "E4", "C#4", "E4"]),
        ("G#1", ["G#2", "D#3", "F#3", "C4"],  ["G#3", "C4", "F#4", "G#4"], ["G#3", "D#4", "C4", "G#4", "F#4", "D#4", "C4", "D#4"]),
        # Section B — monumental tragic dark-fantasy cathedral climax!
        ("E2",  ["E3", "B3", "E4", "G#4"],    ["E4", "G#4", "B4", "E5"],   ["E4", "G#4", "B4", "E5", "B4", "G#4", "B4", "E5"]),
        ("B1",  ["B2", "D#3", "F#3", "B3"],   ["B3", "D#4", "F#4", "B4"],  ["D#4", "F#4", "B4", "D#5", "B4", "F#4", "B4", "D#5"]),
        ("A1",  ["A2", "C#3", "E3", "A3"],    ["A3", "C#4", "E4", "A4"],   ["C#4", "E4", "A4", "C#5", "A4", "E4", "A4", "C#5"]),
        ("G#1", ["G#2", "D#3", "G#3", "C4"],  ["G#3", "C4", "D#4", "G#4"], ["G#3", "C4", "D#4", "G#4", "C5", "G#4", "D#4", "C4"]),
    ]

    # Unforgettable tragic dark-fantasy cathedral melody (brass + soaring legato violin!)
    melody = [
        # Bars 1-4
        (0.0, 1.5, "G#4", "E4"), (1.5, 0.5, "A4", "E4"), (2.0, 1.0, "G#4", "E4"), (3.0, 1.0, "E4", "C#4"),
        (4.0, 1.5, "F#4", "C#4"), (5.5, 0.5, "G#4", "E4"), (6.0, 2.0, "E4", "C#4"),
        (8.0, 1.5, "D#4", "A3"), (9.5, 0.5, "E4", "C#4"), (10.0, 1.0, "F#4", "C#4"), (11.0, 1.0, "A4", "F#4"),
        (12.0, 3.0, "G#4", "D#4"), (15.0, 1.0, "C5", "G#4"),
        # Bars 5-8
        (16.0, 1.5, "C#5", "G#4"), (17.5, 0.5, "B4", "G#4"), (18.0, 1.0, "G#4", "E4"), (19.0, 1.0, "E4", "C#4"),
        (20.0, 1.5, "D#5", "B4"), (21.5, 0.5, "C#5", "F#4"), (22.0, 2.0, "B4", "F#4"),
        (24.0, 1.5, "A4", "E4"), (25.5, 0.5, "B4", "E4"), (26.0, 1.0, "C#5", "A4"), (27.0, 1.0, "E5", "C#5"),
        (28.0, 3.0, "D#5", "C5"), (31.0, 1.0, "C5", "G#4"),
        # Bars 9-12: Towering cathedral climax!
        (32.0, 1.5, "E5", "B4"), (33.5, 0.5, "F#5", "B4"), (34.0, 1.0, "G#5", "E5"), (35.0, 1.0, "E5", "B4"),
        (36.0, 1.5, "D#5", "B4"), (37.5, 0.5, "E5", "B4"), (38.0, 1.0, "F#5", "D#5"), (39.0, 1.0, "D#5", "B4"),
        (40.0, 1.5, "C#5", "A4"), (41.5, 0.5, "D#5", "A4"), (42.0, 1.0, "E5", "C#5"), (43.0, 1.0, "C#5", "A4"),
        (44.0, 2.5, "C5", "G#4"), (46.5, 1.2, "D#5", "C5"),
    ]

    loop_dur = len(bars_spec) * 4.0 * beat
    rng = np.random.default_rng(1212)
    drum_hi = synth_deep_frame_drum(True)
    drum_lo = synth_deep_frame_drum(False)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, organ_ch, choir_ch, str_arp) in enumerate(bars_spec):
            tb = base_t + bi * 4.0 * beat
            # 1. Towering dark cathedral pipe-organ chords!
            mix_at(buf, synth_pipe_organ([note_freq(n) for n in organ_ch], 4.0 * beat + 0.25, bright_hz=2350.0, rng=rng), tb, 0.34, 0.0)

            # 2. Haunted spectral choir cathedral swells
            mix_at(buf, synth_choir_pad([note_freq(n) for n in choir_ch], 4.0 * beat + 0.35), tb, 0.30, 0.0)

            # 3. Driving frantic violin/strings spiccato 8th-note arpeggios!
            for si, snn in enumerate(str_arp):
                ts = tb + si * 0.5 * beat
                pan = -0.55 + 1.10 * (si / 7.0)
                mix_at(buf, synth_spiccato_string(note_freq(snn), 0.46 * beat, bright_hz=2300.0, rng=rng), ts, 0.20 if si % 2 == 0 else 0.14, pan)
            # Driving bass cello 8th ostinato for relentless final-boss momentum
            for si in range(8):
                ts = tb + si * 0.5 * beat
                mix_at(buf, synth_spiccato_string(note_freq(bass) * 2.0, 0.42 * beat, bright_hz=1200.0, rng=rng), ts, 0.22 if si in (0, 3, 6) else 0.14, -0.14)

            # 4. Crushing war-timpani & battle drums!
            mix_at(buf, synth_war_timpani(note_freq(bass) * 2.0 if bass.endswith("1") else note_freq(bass), 0.60, accent=1.05, rng=rng), tb, 0.38, 0.0)
            mix_at(buf, drum_hi, tb, 0.26, -0.06)
            mix_at(buf, drum_lo, tb + 0.5 * beat, 0.16, 0.10)
            mix_at(buf, drum_hi, tb + 1.5 * beat, 0.22, -0.10)
            mix_at(buf, synth_war_timpani(note_freq(bass) * 2.0 if bass.endswith("1") else note_freq(bass), 0.48, accent=0.82, rng=rng), tb + 2.0 * beat, 0.30, 0.12)
            mix_at(buf, drum_lo, tb + 2.5 * beat, 0.20, -0.10)
            mix_at(buf, drum_hi, tb + 3.0 * beat, 0.24, 0.06)
            mix_at(buf, drum_lo, tb + 3.5 * beat, 0.20, 0.0)
            if bi in (3, 7, 11):
                for k in range(4):
                    mix_at(buf, synth_war_timpani(note_freq("G#2"), 0.28, accent=0.62 + 0.12 * k, rng=rng), tb + (3.0 + k * 0.25) * beat, 0.26, -0.16 + 0.11 * k)

            # 5. Monumental bronze cathedral bell tolls on section downbeats!
            if bi in (0, 4, 8):
                mix_at(buf, synth_cathedral_bell(note_freq("C#4") if bi != 8 else note_freq("E4"), 2.4, rng), tb, 0.22, 0.32 if bi == 4 else -0.32)

        # 6. Soaring tragic dark-fantasy brass + legato violin climax melody!
        for i, (sb, db, lead, harm) in enumerate(melody):
            t_n = base_t + sb * beat
            mix_at(buf, synth_brass_horn(note_freq(lead), db * beat * 0.94, brightness=1.06, scoop_cents=-18.0, section=True), t_n, 0.36, -0.08)
            mix_at(buf, synth_legato_violin(note_freq(lead), db * beat * 0.96, vibrato=0.009, bright_hz=2800.0, seed=i + 120), t_n, 0.30, 0.14)
            mix_at(buf, synth_brass_horn(note_freq(harm), db * beat * 0.90, brightness=0.78, scoop_cents=-10.0, section=False), t_n, 0.18, -0.24)

    loop = render_seamless_loop(loop_dur, fill, wet=0.40, decay=0.70, lp_hz=3500.0, seed=1212)
    loop = peak_soft_limit(loop, 1.32)
    save_ogg("bgm_boss_sovereign", loop, peak_db=-3.0)


def build_bgm_ending() -> None:
    """bgm_ending.ogg — Game Outro / Ending Theme (88 BPM, D Major, 8 bars = 21.82s).
    Emotional, triumphant, bittersweet anime ending credits theme: lush warm Celtic harp,
    soaring legato cello & violin resolution, gentle warm French horn swells, sunlit shimmer!
    """
    bpm = 88.0
    beat = 60.0 / bpm
    # 8 bars in 4/4 = 32 beats -> 21.82s seamless emotional credits loop!
    chords = [
        # (bass, horn_swell, harp_arp_8ths, shimmer_note)
        ("D2",  "A3",  ["D3", "A3", "E4", "F#4", "A4", "F#4", "E4", "A3"],  "F#5"),  # Dmaj9
        ("C#2", "A3",  ["C#3", "A3", "E4", "A4", "C#5", "A4", "E4", "A3"],  "E5"),   # A/C#
        ("B1",  "F#3", ["B2", "F#3", "A3", "D4", "F#4", "D4", "A3", "F#3"], "D5"),   # Bm7
        ("F#1", "C#3", ["F#2", "C#3", "A3", "C#4", "F#4", "C#4", "A3", "C#3"], "C#5"),  # F#m7
        ("G2",  "D3",  ["G3", "D4", "F#4", "B4", "D5", "B4", "F#4", "D4"],  "B5"),   # Gmaj7
        ("F#2", "D3",  ["F#3", "A3", "D4", "F#4", "A4", "F#4", "D4", "A3"], "A5"),   # D/F#
        ("E2",  "B2",  ["E3", "B3", "D4", "G4", "B4", "G4", "D4", "B3"],    "G5"),   # Em7
        ("A1",  "E3",  ["A2", "E3", "A3", "D4", "E4", "C#4", "A3", "E3"],   "A5"),   # A7sus4 -> A
    ]

    # Heartfelt soaring legato violin & cello anime-ending melody
    melody = [
        # Bars 1-2: Dawn sunlight breaking over the surface
        (0.0, 1.5, "F#4"), (1.5, 0.5, "G4"), (2.0, 1.0, "A4"), (3.0, 1.0, "D5"),
        (4.0, 2.0, "C#5"), (6.0, 1.5, "A4"), (7.5, 0.5, "B4"),
        # Bars 3-4: Bittersweet memory of the delve
        (8.0, 1.5, "D5"), (9.5, 0.5, "C#5"), (10.0, 1.0, "B4"), (11.0, 1.0, "A4"),
        (12.0, 3.0, "A4"), (15.0, 1.0, "F#4"),
        # Bars 5-6: Emotional soaring lift!
        (16.0, 1.5, "B4"), (17.5, 0.5, "C#5"), (18.0, 1.0, "D5"), (19.0, 1.0, "F#5"),
        (20.0, 2.0, "E5"), (22.0, 1.5, "D5"), (23.5, 0.5, "A4"),
        # Bars 7-8: Warm triumphant resolution home
        (24.0, 1.5, "B4"), (25.5, 0.5, "D5"), (26.0, 1.0, "G5"), (27.0, 1.0, "F#5"),
        (28.0, 2.0, "E5"), (30.0, 1.75, "C#5"),
    ]

    # Warm cello counter-voice on bars 5-8
    cello_counter = [
        (16.0, 3.6, "G3"), (20.0, 3.6, "F#3"), (24.0, 3.6, "G3"), (28.0, 3.6, "E3"),
    ]

    loop_dur = len(chords) * 4.0 * beat
    rng = np.random.default_rng(1313)

    def fill(buf: np.ndarray, base_t: float) -> None:
        for bi, (bass, horn_n, arp, shim_n) in enumerate(chords):
            tb = base_t + bi * 4.0 * beat
            # Lush warm bowed cello/strings ensemble cradle
            mix_at(buf, synth_warm_strings(note_freq(bass) * (2.0 if bass.endswith("1") else 1.0), 4.0 * beat + 0.45, bright_hz=1450.0), tb, 0.28, 0.0)

            # Gentle warm French horn swells cradling the harmonies
            mix_at(buf, synth_brass_horn(note_freq(horn_n), 3.6 * beat, brightness=0.58, scoop_cents=-10.0, section=True), tb + 0.25 * beat, 0.22, -0.24 if bi % 2 == 0 else 0.24)

            # Lush warm Celtic harp rolling arpeggios
            for si, nn in enumerate(arp):
                ts = tb + si * 0.5 * beat
                pan = -0.48 + 0.96 * (si / 7.0)
                vel = 0.27 if si in (0, 4) else 0.20
                mix_at(buf, synth_nylon_harp(note_freq(nn), 1.85, warmth=0.45, rng=rng), ts, vel, pan)

            # Sunlit celesta shimmer sparkles
            mix_at(buf, synth_celesta(note_freq(shim_n) * 2.0 if note_freq(shim_n) < 700.0 else note_freq(shim_n), 1.8, shimmer=0.30), tb, 0.12, 0.36 if bi % 2 == 0 else -0.36)
            mix_at(buf, synth_celesta(note_freq(arp[4]), 1.3, shimmer=0.22), tb + 2.0 * beat, 0.09, -0.28 if bi % 2 == 0 else 0.28)

        # Soaring emotional legato violin & warm cello lead!
        for i, (sb, db, nn) in enumerate(melody):
            t_n = base_t + sb * beat
            mix_at(buf, synth_legato_violin(note_freq(nn), db * beat * 0.98, vibrato=0.009, bright_hz=2850.0, seed=i + 130), t_n, 0.38, 0.06)
            # Subtle warm ocarina halo on bars 5-8 for sunlit anime nostalgia
            if sb >= 16.0:
                mix_at(buf, synth_warm_ocarina(note_freq(nn), db * beat * 0.94, vibrato=0.008, seed=i + 230), t_n, 0.14, -0.14)

        for i, (sb, db, nn) in enumerate(cello_counter):
            mix_at(buf, synth_legato_violin(note_freq(nn), db * beat, vibrato=0.006, bright_hz=1400.0, seed=i + 330), base_t + sb * beat, 0.22, -0.20)

    loop = render_seamless_loop(loop_dur, fill, wet=0.42, decay=0.72, lp_hz=3700.0, seed=1313)
    save_ogg("bgm_ending", loop, peak_db=-3.0)


# =============================================================================
# NEW CLEARED-TILE FLAG, BOSS, & M.E.G.A. SFX (8 Tracks)
# =============================================================================

def build_sfx_flag_cleared_place() -> None:
    """sfx_flag_cleared_place.wav (~0.16s) — Placing a marker flag on an ALREADY-CLEARED tile.
    Clearly distinct from sfx_flag_place.wav: crisp glassy slate-pin chime / silver tack tap
    on bare stone (clean resonant stone click + airy high fifth ping E5-B5)!
    """
    rng = np.random.default_rng(2101)
    dur = 0.16
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Clean resonant bare-stone silver-tack tap (0.000s, crisp & glassy)
    tap_l = fft_filter(rng.standard_normal(n), lo_hz=2600.0, hi_hz=8800.0, order=4) * np.exp(-t / 0.0045) * 0.72
    tap_r = fft_filter(rng.standard_normal(n), lo_hz=2600.0, hi_hz=8800.0, order=4) * np.exp(-t / 0.0045) * 0.72
    slate_click = np.sin(2.0 * np.pi * 1760.0 * t) * np.exp(-t / 0.009) * 0.42
    buf[:, 0] += tap_l + slate_click
    buf[:, 1] += tap_r + slate_click

    # 2. Airy glassy silver-pin fifth ping: E5 (659.25Hz) -> B5 (987.77Hz)
    f_e5 = note_freq("E5")
    f_b5 = note_freq("B5")
    ping1 = (
        0.75 * np.sin(2.0 * np.pi * f_e5 * t) * np.exp(-t / 0.045)
        + 0.48 * np.sin(2.0 * np.pi * f_e5 * 2.0 * t) * np.exp(-t / 0.032)
        + 0.22 * np.sin(2.0 * np.pi * f_e5 * 3.0 * t) * np.exp(-t / 0.018)
    ) * np.clip(t / 0.0012, 0.0, 1.0)
    mix_at(buf, ping1, 0.0, 0.78, -0.18)

    t2 = np.arange(int(SR * 0.13)) / SR
    ping2 = (
        0.82 * np.sin(2.0 * np.pi * f_b5 * t2) * np.exp(-t2 / 0.055)
        + 0.44 * np.sin(2.0 * np.pi * f_b5 * 2.0 * t2) * np.exp(-t2 / 0.035)
        + 0.20 * np.sin(2.0 * np.pi * f_b5 * 3.0 * t2) * np.exp(-t2 / 0.020)
    ) * np.clip(t2 / 0.0015, 0.0, 1.0)
    mix_at(buf, ping2, 0.028, 0.85, 0.20)

    out = stereo_reverb_custom(buf, wet=0.18, decay=0.28, ir_sec=0.55, lp_hz=7200.0, hp_hz=350.0, seed=2102)
    out = fade_edges(peak_soft_limit(out, 1.15), 0.0006, 0.022)
    save_wav("sfx_flag_cleared_place.wav", out, peak_db=-1.6)


def build_sfx_flag_cleared_remove() -> None:
    """sfx_flag_cleared_remove.wav (~0.14s) — Removing a marker flag from an ALREADY-CLEARED tile.
    Light metallic pin-lift sparkle (short descending delicate clink B5-E5 off bare tile).
    """
    rng = np.random.default_rng(2201)
    dur = 0.14
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Delicate metallic pin-lift off bare stone
    lift_l = fft_filter(rng.standard_normal(n), lo_hz=3200.0, hi_hz=9600.0, order=4) * np.exp(-t / 0.0038) * 0.52
    lift_r = fft_filter(rng.standard_normal(n), lo_hz=3200.0, hi_hz=9600.0, order=4) * np.exp(-t / 0.0038) * 0.52
    buf[:, 0] += lift_l
    buf[:, 1] += lift_r

    # 2. Descending delicate sparkle clink: B5 (987.77Hz) -> E5 (659.25Hz)
    f_b5 = note_freq("B5")
    f_e5 = note_freq("E5")
    clink1 = (
        0.78 * np.sin(2.0 * np.pi * f_b5 * t) * np.exp(-t / 0.036)
        + 0.42 * np.sin(2.0 * np.pi * f_b5 * 2.0 * t) * np.exp(-t / 0.024)
        + 0.18 * np.sin(2.0 * np.pi * f_b5 * 3.02 * t) * np.exp(-t / 0.014)
    ) * np.clip(t / 0.001, 0.0, 1.0)
    mix_at(buf, clink1, 0.0, 0.78, 0.20)

    t2 = np.arange(int(SR * 0.11)) / SR
    clink2 = (
        0.80 * np.sin(2.0 * np.pi * f_e5 * t2) * np.exp(-t2 / 0.044)
        + 0.36 * np.sin(2.0 * np.pi * f_e5 * 2.0 * t2) * np.exp(-t2 / 0.026)
        + 0.16 * np.sin(2.0 * np.pi * f_e5 * 3.0 * t2) * np.exp(-t2 / 0.015)
    ) * np.clip(t2 / 0.0012, 0.0, 1.0)
    mix_at(buf, clink2, 0.026, 0.76, -0.20)

    out = stereo_reverb_custom(buf, wet=0.16, decay=0.26, ir_sec=0.50, lp_hz=7200.0, hp_hz=380.0, seed=2202)
    out = fade_edges(peak_soft_limit(out, 1.15), 0.0006, 0.020)
    save_wav("sfx_flag_cleared_remove.wav", out, peak_db=-2.0)


def build_sfx_boss_alert() -> None:
    """sfx_boss_alert.wav (~1.45s) — Dramatic Boss Floor entry horn & warning bell:
    deep ominous cathedral brass horn blast + resonant iron war-bell toll +
    trembling sub-bass swell announcing a Boss Floor!
    """
    rng = np.random.default_rng(2301)
    dur = 1.45
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Trembling sub-bass ominous swell (55Hz -> 38Hz with dread pulse)
    f_sub = 38.0 + 17.0 * np.exp(-t / 0.25)
    ph_sub = 2.0 * np.pi * np.cumsum(f_sub) / SR
    trem = 1.0 + 0.16 * np.sin(2.0 * np.pi * 6.5 * t)
    sub = np.sin(ph_sub) * trem * np.clip(t / 0.04, 0.0, 1.0) * np.exp(-t / 0.72)
    mix_at(buf, peak_soft_limit(sub, 1.4), 0.0, 0.88, 0.0)

    # 2. Deep ominous cathedral brass horn blast (D2 + A2 + Eb3 dark Phrygian boss warning!)
    mix_at(buf, synth_brass_horn(note_freq("D2") * 2.0, 1.25, brightness=1.12, scoop_cents=-45.0, section=True), 0.02, 0.85, -0.18)
    mix_at(buf, synth_brass_horn(note_freq("A2") * 2.0, 1.22, brightness=1.05, scoop_cents=-30.0, section=True), 0.03, 0.65,  0.18)
    mix_at(buf, synth_brass_horn(note_freq("Eb3") * 2.0, 1.15, brightness=1.18, scoop_cents=-20.0, section=True), 0.08, 0.50,  0.00)

    # 3. Resonant iron war-bell toll + heavy metallic strike (t=0.00s & menacing echo toll t=0.44s)
    mix_at(buf, synth_cathedral_bell(note_freq("D3"), 1.42, rng), 0.00, 0.76, -0.12)
    mix_at(buf, synth_anvil_strike(0.55, rng, pitch_scale=0.68, velocity=0.72), 0.00, 0.45, 0.10)
    mix_at(buf, synth_cathedral_bell(note_freq("Eb3"), 1.00, rng), 0.44, 0.42,  0.22)

    # 4. Dark cavern rumble breath
    for ch in range(2):
        rumble = fft_filter(rng.standard_normal(n), lo_hz=35.0, hi_hz=280.0, order=4) * np.clip(t / 0.06, 0.0, 1.0) * np.exp(-t / 0.58) * 0.48
        buf[:, ch] += rumble

    out = stereo_reverb_custom(buf, wet=0.36, decay=0.68, ir_sec=1.65, lp_hz=3600.0, seed=2302)
    out = fade_edges(peak_soft_limit(out, 1.25), 0.002, 0.12)
    save_wav("sfx_boss_alert.wav", out, peak_db=-0.7)


def build_sfx_boss_spell() -> None:
    """sfx_boss_spell.wav (~0.78s) — Menacing dark spell cast chime for Shroud / Mirror / Tithe:
    reverse-whoosh crystal warp + dark arcane harmonic chime + menacing sub-pulse!
    """
    rng = np.random.default_rng(2401)
    dur = 0.78
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Reverse-whoosh crystal warp suction (0.00..0.24s)
    n_w = int(SR * 0.24)
    tw = np.arange(n_w) / SR
    uw = tw / 0.24
    w_env = (uw ** 2.3) * np.clip((0.24 - tw) / 0.010, 0.0, 1.0)
    w_cut = 320.0 + 3800.0 * (uw ** 2.1)
    wl = svf_filter_sweep(rng.standard_normal(n_w), w_cut, q=3.6, mode="bp") * w_env
    wr = svf_filter_sweep(rng.standard_normal(n_w), w_cut * 1.08, q=3.6, mode="bp") * w_env
    w_tone = np.sin(2.0 * np.pi * np.cumsum(380.0 + 960.0 * (uw ** 2.4)) / SR) * w_env * 0.42
    mix_at(buf, np.stack([wl, wr], axis=-1) * 0.85 + pan_stereo(w_tone, 0.0), 0.0, 0.88, 0.0)

    # 2. Menacing dark sub-pulse drop at spell release (t=0.21s: 105Hz -> 38Hz)
    ts = np.arange(int(SR * 0.52)) / SR
    f_sub = 38.0 + 67.0 * np.exp(-ts / 0.085)
    sub = np.sin(2.0 * np.pi * np.cumsum(f_sub) / SR) * np.exp(-ts / 0.22) * np.clip(ts / 0.004, 0.0, 1.0)
    mix_at(buf, peak_soft_limit(sub, 1.4), 0.21, 0.92, 0.0)

    # 3. Dark arcane harmonic chime (crystalline tritone/diminished cluster: F#5, C6, G#6, D#6)
    arcane_notes = [
        (0.21, "F#5", 0.62, -0.38),
        (0.23, "C6",  0.66,  0.38),
        (0.26, "D#6", 0.50, -0.22),
        (0.30, "G#6", 0.34,  0.26),
    ]
    for st, nn, g, pan in arcane_notes:
        mix_at(buf, synth_celesta(note_freq(nn), 0.48, shimmer=0.45), st, g, pan)
        # Subtle eerie detuned spectral ring
        tc = np.arange(int(SR * 0.42)) / SR
        f0 = note_freq(nn) * 1.008
        sh = np.sin(2.0 * np.pi * f0 * tc) * np.exp(-tc / 0.16) * (0.6 + 0.4 * np.cos(2.0 * np.pi * 11.0 * tc))
        mix_at(buf, sh, st, g * 0.32, -pan)

    out = stereo_reverb_custom(buf, wet=0.34, decay=0.60, ir_sec=1.30, lp_hz=4800.0, seed=2402)
    out = fade_edges(peak_soft_limit(out, 1.20), 0.002, 0.08)
    save_wav("sfx_boss_spell.wav", out, peak_db=-0.9)


def build_sfx_boss_defeat() -> None:
    """sfx_boss_defeat.wav (~2.80s) — Research-backed super-satisfying Boss-Slain celebration!
    Combines:
      1. Deep Elden Ring / Dark Souls resonant bass shockwave + shattering dark crystal burst (0.0-0.55s)
      2. Ethereal Hollow Knight ascending crystalline soul-release shimmer (0.35-1.25s)
      3. Triumphant Zelda soaring golden brass & lush harp major-9th resolution chord (0.65-2.80s)!
    """
    rng = np.random.default_rng(2501)
    dur = 2.80
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # --- LAYER 1 (0.00..0.60s): Elden Ring "Demigod Felled" deep resonant shockwave + dark crystal burst ---
    t_imp = np.arange(int(SR * 1.15)) / SR
    f_boom = 28.0 + 64.0 * np.exp(-t_imp / 0.14)
    ph_boom = 2.0 * np.pi * np.cumsum(f_boom) / SR
    boom = (
        1.15 * np.sin(ph_boom) * np.exp(-t_imp / 0.46)
        + 0.48 * np.sin(2.0 * ph_boom) * np.exp(-t_imp / 0.28)
        + 0.24 * np.sin(3.0 * ph_boom) * np.exp(-t_imp / 0.16)
    ) * np.clip(t_imp / 0.004, 0.0, 1.0)
    mix_at(buf, peak_soft_limit(boom, 1.45), 0.0, 1.05, 0.0)
    # Monumental bronze cathedral bell strike anchoring the "Demigod Felled" gravitas
    mix_at(buf, synth_cathedral_bell(note_freq("D3"), 1.65, rng), 0.0, 0.56, 0.0)

    # Shattering dark obsidian/eclipse crystal burst scattering across stereo (0.02..0.48s)
    shard_freqs = [1840.0, 2460.0, 3120.0, 3890.0, 2750.0, 4420.0, 5180.0, 2190.0, 3480.0, 4860.0]
    for i, f_sh in enumerate(shard_freqs):
        st = 0.015 + i * 0.026 + rng.uniform(0.0, 0.012)
        pan = -0.68 + 1.36 * ((i * 7) % 10) / 9.0
        mix_at(buf, synth_coin_hit(f_sh, 0.20, rng, brightness=1.15), st, 0.28, pan)
    crack_l = fft_filter(rng.standard_normal(int(SR * 0.25)), lo_hz=1400.0, hi_hz=8200.0, order=4) * np.exp(-np.arange(int(SR * 0.25)) / (SR * 0.048))
    crack_r = fft_filter(rng.standard_normal(int(SR * 0.25)), lo_hz=1400.0, hi_hz=8200.0, order=4) * np.exp(-np.arange(int(SR * 0.25)) / (SR * 0.048))
    mix_at(buf, np.stack([crack_l, crack_r], axis=-1), 0.008, 0.42, 0.0)

    # --- LAYER 2 (0.35..1.25s): Hollow Knight ascending crystalline soul-release shimmer ---
    soul_arp = ["D5", "E5", "F#5", "A5", "B5", "D6", "E6", "F#6"]
    for i, nn in enumerate(soul_arp):
        st = 0.35 + i * 0.072
        pan = -0.58 + 1.16 * (i / (len(soul_arp) - 1))
        mix_at(buf, synth_celesta(note_freq(nn), 0.85, shimmer=0.38), st, 0.34 - i * 0.015, pan)
        mix_at(buf, synth_nylon_harp(note_freq(nn) * 0.5, 1.10, warmth=0.45, rng=rng), st, 0.28, -pan * 0.55)
    # Ethereal ascending soul-mist choir bloom
    soul_choir = synth_choir_pad([note_freq("D4"), note_freq("F#4"), note_freq("A4"), note_freq("E5")], 2.15)
    mix_at(buf, soul_choir, 0.45, 0.62, 0.0)

    # --- LAYER 3 (0.65..2.80s): Zelda Boss Clear soaring golden brass & lush harp Dmaj9 triumph! ---
    # Triumphant brass pickup A4 -> soaring D5 + full majestic Dmaj9 resolution!
    mix_at(buf, synth_brass_horn(note_freq("A4"), 0.26, brightness=1.12, scoop_cents=-22.0, section=True), 0.64, 0.55, -0.08)
    mix_at(buf, synth_brass_horn(note_freq("B4"), 0.22, brightness=1.14, scoop_cents=-16.0, section=True), 0.86, 0.58,  0.08)
    brass_chord = [
        ("D3", 0.54, -0.40), ("A3", 0.48,  0.38), ("F#4", 0.52, -0.24),
        ("A4", 0.50,  0.24), ("D5", 0.64,  0.00), ("E5", 0.40,  0.16), ("F#5", 0.36, -0.16),
    ]
    for nn, g, pan in brass_chord:
        mix_at(buf, synth_brass_horn(note_freq(nn), 1.62, brightness=1.18, scoop_cents=-14.0, section=True), 1.04, g, pan)
    # Deep orchestral timpani & warm cello triumph foundation at t=1.04s
    mix_at(buf, synth_war_timpani(note_freq("D2"), 0.90, accent=0.95, rng=rng), 1.04, 0.58, 0.0)
    mix_at(buf, synth_warm_strings(note_freq("D2"), 1.68, bright_hz=1150.0), 1.02, 0.52, 0.0)

    # Lush cascading golden harp glissando crowning the Dmaj9 resolution (1.06..1.85s)
    gliss = ["D4", "E4", "F#4", "A4", "B4", "D5", "E5", "F#5", "A5", "D6", "F#6"]
    for i, nn in enumerate(gliss):
        st = 1.06 + i * 0.052
        pan = -0.62 + 1.24 * (i / (len(gliss) - 1))
        mix_at(buf, synth_nylon_harp(note_freq(nn), 1.15, warmth=0.46, rng=rng), st, 0.38, pan)
        if i >= 5:
            mix_at(buf, synth_celesta(note_freq(nn), 0.92, shimmer=0.30), st, 0.22, -pan * 0.4)

    out = stereo_reverb_custom(buf, wet=0.40, decay=0.74, ir_sec=2.10, lp_hz=4800.0, seed=2502)
    out = fade_edges(peak_soft_limit(out, 1.20), 0.002, 0.16)
    save_wav("sfx_boss_defeat.wav", out, peak_db=-0.6)


def build_sfx_boss_execute() -> None:
    """sfx_boss_execute.wav (~2.40s) — Sekiro / DOOM Eternal Execution Finisher!
      1. Metallic katana/greatsword razor draw & focus chime (0.00..0.22s)
      2. Sudden 120ms DRAMATIC HITSTOP SILENCE (0.22..0.34s)!
      3. Colossal crimson blade-cleave impact + sub-bass drop + exploding shattered
         glass/eclipse crown resonance + ringing cold-steel blade finish (0.34..2.40s)!
    """
    rng = np.random.default_rng(2601)
    dur = 2.40
    n = int(SR * dur)
    buf_pre = np.zeros((n, 2), dtype=np.float64)
    buf_post = np.zeros((n, 2), dtype=np.float64)

    # --- PHASE 1 (0.00..0.22s): Metallic katana/greatsword razor draw & Sekiro focus chime ---
    n_draw = int(SR * 0.215)
    td = np.arange(n_draw) / SR
    ud = td / 0.215
    draw_env = np.clip(td / 0.015, 0.0, 1.0) * np.clip((0.212 - td) / 0.014, 0.0, 1.0)
    # Rising razor-steel scabbard scrape (2200Hz -> 6900Hz)
    scrape_cut = 2200.0 + 4700.0 * (ud ** 1.5)
    sc_l = svf_filter_sweep(rng.standard_normal(n_draw), scrape_cut, q=4.2, mode="bp") * draw_env
    sc_r = svf_filter_sweep(rng.standard_normal(n_draw), scrape_cut * 1.06, q=4.2, mode="bp") * draw_env
    ring_f = 1850.0 + 1650.0 * (ud ** 1.8)
    steel_ring = np.sin(2.0 * np.pi * np.cumsum(ring_f) / SR) * draw_env * 0.42
    mix_at(buf_pre, np.stack([sc_l, sc_r], axis=-1) * 0.90 + pan_stereo(steel_ring, -0.15), 0.0, 0.86, 0.0)
    # Crisp Sekiro red-dot focus lock-on glint chime at t=0.095s (decays cleanly before 0.22s!)
    tf = np.arange(int(SR * 0.12)) / SR
    focus = (
        0.75 * np.sin(2.0 * np.pi * note_freq("A5") * tf) * np.exp(-tf / 0.032)
        + 0.55 * np.sin(2.0 * np.pi * note_freq("E6") * tf) * np.exp(-tf / 0.025)
    ) * np.clip(tf / 0.001, 0.0, 1.0) * np.clip((0.12 - tf) / 0.015, 0.0, 1.0)
    mix_at(buf_pre, focus, 0.095, 0.72, 0.20)

    # --- PHASE 2 (0.22..0.34s): SUDDEN 120ms DRAMATIC HITSTOP SILENCE! ---
    # We keep buf_pre completely dry/gated before 0.225s so 0.225..0.340s is razor-sharp silence!
    gate_end = int(0.225 * SR)
    fade_g = int(0.012 * SR)
    buf_pre[gate_end - fade_g : gate_end] *= np.linspace(1.0, 0.0, fade_g)[:, None]
    buf_pre[gate_end:] = 0.0

    # --- PHASE 3 (0.34..2.40s): COLOSSAL CRIMSON BLADE-CLEAVE + SUB-BASS DROP + ECLIPSE CROWN SHATTER! ---
    t_cleave = 0.340

    # 3a. Razor-sharp supersonic crimson steel cleave transient (0.340s)
    tsl = np.arange(int(SR * 0.35)) / SR
    cleave_whip = (
        fft_filter(rng.standard_normal(len(tsl)), lo_hz=1800.0, hi_hz=11800.0, order=4) * np.exp(-tsl / 0.026) * 1.15
        + np.sin(2.0 * np.pi * np.cumsum(5400.0 * np.exp(-tsl / 0.022) + 1280.0) / SR) * np.exp(-tsl / 0.048) * 0.65
        + np.sin(2.0 * np.pi * np.cumsum(1420.0 * np.exp(-tsl / 0.030) + 280.0) / SR) * np.exp(-tsl / 0.065) * 0.52
    ) * np.clip(tsl / 0.0008, 0.0, 1.0)
    mix_at(buf_post, peak_soft_limit(cleave_whip, 1.50), t_cleave, 1.10, 0.0)

    # 3b. DOOM Eternal / Sekiro colossal sub-bass drop (118Hz -> 24Hz saturated tectonic impact!)
    tb = np.arange(int(SR * 1.55)) / SR
    f_sub = 24.0 + 94.0 * np.exp(-tb / 0.095)
    ph_sub = 2.0 * np.pi * np.cumsum(f_sub) / SR
    sub_drop = (
        1.25 * np.sin(ph_sub) * np.exp(-tb / 0.52)
        + 0.65 * np.sin(2.0 * ph_sub) * np.exp(-tb / 0.34)
        + 0.38 * np.sin(3.0 * ph_sub) * np.exp(-tb / 0.22)
    ) * np.clip(tb / 0.003, 0.0, 1.0)
    mix_at(buf_post, asym_saturate(sub_drop, drive=2.1), t_cleave + 0.004, 1.25, 0.0)

    # Tectonic blast mid-low punch & rumble
    for ch in range(2):
        roar = fft_filter(rng.standard_normal(len(tb)), lo_hz=30.0, hi_hz=360.0, order=4) * np.clip(tb / 0.01, 0.0, 1.0) * np.exp(-tb / 0.42) * 0.85
        mix_at(buf_post, pan_stereo(roar, -0.5 if ch == 0 else 0.5), t_cleave + 0.006, 0.65, 0.0)

    # 3c. Exploding shattered glass / eclipse crown resonance (wide stereo burst 0.36..1.25s!)
    crown_shards = [
        (0.355, 2280.0, 0.65, -0.65), (0.372, 3140.0, 0.70,  0.62), (0.390, 4180.0, 0.62, -0.42),
        (0.412, 2690.0, 0.68,  0.48), (0.438, 4920.0, 0.58, -0.72), (0.468, 3580.0, 0.60,  0.34),
        (0.505, 5420.0, 0.52, -0.26), (0.548, 2940.0, 0.50,  0.68), (0.598, 4460.0, 0.44, -0.54),
        (0.655, 3780.0, 0.40,  0.40), (0.720, 5120.0, 0.34, -0.32), (0.795, 3260.0, 0.28,  0.24),
    ]
    for st, f_s, g, pan in crown_shards:
        mix_at(buf_post, synth_coin_hit(f_s, 0.26, rng, brightness=1.22), st, g, pan)
    # Dark eclipse crown fracture bronze bell clang
    mix_at(buf_post, synth_cathedral_bell(note_freq("C#3"), 1.75, rng), t_cleave + 0.012, 0.62, 0.0)
    mix_at(buf_post, synth_anvil_strike(0.70, rng, pitch_scale=1.18, velocity=0.95), t_cleave + 0.008, 0.58, -0.15)

    # 3d. Noble ringing cold-steel blade resonance finish (0.38..2.30s)
    tr = np.arange(int(SR * 1.92)) / SR
    steel_fin = (
        0.52 * np.sin(2.0 * np.pi * 1680.0 * tr) * np.exp(-tr / 0.68) * (1.0 + 0.14 * np.cos(2.0 * np.pi * 4.5 * tr))
        + 0.30 * np.sin(2.0 * np.pi * 3365.0 * tr) * np.exp(-tr / 0.42)
        + 0.16 * np.sin(2.0 * np.pi * 5042.0 * tr) * np.exp(-tr / 0.24)
    ) * np.clip(tr / 0.012, 0.0, 1.0)
    mix_at(buf_post, steel_fin, t_cleave + 0.030, 0.38, 0.18)

    # Apply lush cavern reverb ONLY to Phase 3 so Phase 2 stays a razor-clean 120ms hitstop silence!
    post_wet = stereo_reverb_custom(buf_post, wet=0.34, decay=0.66, ir_sec=1.80, lp_hz=5600.0, seed=2602)
    # Zero out any pre-cleave bleed just in case
    post_wet[: int(t_cleave * SR)] = 0.0
    out = buf_pre + post_wet
    out = fade_edges(peak_soft_limit(out, 1.28), 0.001, 0.14)
    save_wav("sfx_boss_execute.wav", out, peak_db=-0.5)


def build_sfx_mega_adapt() -> None:
    """sfx_mega_adapt.wav (~0.85s) — Terrifying metallic P.E.K.K.A.-inspired armored surge +
    warning harmonic when M.E.G.A. blocks a one-shot and adapts!
    """
    rng = np.random.default_rng(2701)
    dur = 0.85
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # 1. Heavy armored iron plate lock-slam (t=0.00s)
    mix_at(buf, synth_anvil_strike(0.45, rng, pitch_scale=0.72, velocity=1.08), 0.0, 0.92, 0.0)
    ts = np.arange(int(SR * 0.22)) / SR
    thud = np.sin(2.0 * np.pi * np.cumsum(165.0 * np.exp(-ts / 0.03) + 46.0) / SR) * np.exp(-ts / 0.09)
    mix_at(buf, peak_soft_limit(thud, 1.5), 0.0, 0.95, 0.0)

    # 2. Rising menacing metallic P.E.K.K.A. power-up surge (0.06..0.76s: 110Hz -> 330Hz)
    tp = np.arange(int(SR * 0.72)) / SR
    up = tp / 0.72
    f_hum = 110.0 * (2.0 ** (1.58 * (up ** 1.35)))  # 110Hz -> ~330Hz
    ph_hum = 2.0 * np.pi * np.cumsum(f_hum) / SR
    # Robotic armored metallic harmonic stack + subtle ring-mod growl
    hum = (
        0.95 * np.sin(ph_hum)
        + 0.62 * np.sin(2.0 * ph_hum)
        + 0.44 * np.sin(3.0 * ph_hum)
        + 0.30 * np.sin(4.0 * ph_hum)
        + 0.20 * np.sin(5.0 * ph_hum)
    )
    hum *= 0.85 + 0.15 * np.sin(2.0 * np.pi * 28.0 * tp)
    hum = asym_saturate(hum * 0.55, drive=1.9)
    # Metallic helmet cavity formants
    hum = fft_formant_bank(hum, [(420.0, 4.5, 1.0), (1180.0, 6.0, 0.85), (2450.0, 7.5, 0.55)])
    hum_env = np.clip(tp / 0.06, 0.0, 1.0) * (0.45 + 0.55 * up) * np.clip((0.72 - tp) / 0.12, 0.0, 1.0)
    mix_at(buf, hum * hum_env, 0.06, 0.85, 0.0)

    # 3. Sharp warning brass-steel harmonic surge at adaptation lock-in (t=0.28s: C#4 + G4 + D5!)
    mix_at(buf, synth_brass_horn(note_freq("C#4"), 0.50, brightness=1.35, scoop_cents=-25.0, section=True), 0.26, 0.62, -0.25)
    mix_at(buf, synth_brass_horn(note_freq("G4"),  0.50, brightness=1.38, scoop_cents= 20.0, section=True), 0.26, 0.66,  0.25)
    mix_at(buf, synth_brass_horn(note_freq("D5"),  0.46, brightness=1.30, scoop_cents=-10.0, section=False), 0.30, 0.42, 0.0)

    # Crisp visor-lock glint ping at t=0.46s
    mix_at(buf, synth_celesta(note_freq("G6") * 0.5, 0.32, shimmer=0.45), 0.46, 0.34, 0.0)

    out = stereo_reverb_custom(buf, wet=0.26, decay=0.46, ir_sec=1.10, lp_hz=4800.0, seed=2702)
    out = fade_edges(peak_soft_limit(out, 1.28), 0.001, 0.06)
    save_wav("sfx_mega_adapt.wav", out, peak_db=-0.6)


def build_sfx_mega_leap() -> None:
    """sfx_mega_leap.wav (~0.72s) — Colossal armored jump whoosh + earth-shattering
    heavy iron landing slam!
    """
    rng = np.random.default_rng(2801)
    dur = 0.72
    n = int(SR * dur)
    t = np.arange(n) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # --- PHASE 1 (0.00..0.30s): Heavy hydraulic/armored leap whoosh ---
    # Pneumatic steel spring-launch click at t=0.00s
    tc = np.arange(int(SR * 0.08)) / SR
    launch = (
        fft_filter(rng.standard_normal(len(tc)), lo_hz=900.0, hi_hz=5200.0, order=4) * np.exp(-tc / 0.012) * 0.75
        + np.sin(2.0 * np.pi * np.cumsum(260.0 + 380.0 * (tc / 0.08)) / SR) * np.exp(-tc / 0.032) * 0.58
    )
    mix_at(buf, launch, 0.0, 0.82, -0.10)

    # Heavy airborne armored whoosh arc (rising then plunging into the slam!)
    nw = int(SR * 0.30)
    tw = np.arange(nw) / SR
    uw = tw / 0.30
    w_env = np.sin(np.pi * uw) ** 0.75
    w_cut = 240.0 + 1350.0 * np.sin(np.pi * uw) + 320.0 * uw
    wl = svf_filter_sweep(rng.standard_normal(nw), w_cut, q=2.2, mode="bp") * w_env
    wr = svf_filter_sweep(rng.standard_normal(nw), w_cut * 1.07, q=2.2, mode="bp") * w_env
    # Heavy armor plate rattle mid-air
    mix_at(buf, np.stack([wl, wr], axis=-1), 0.01, 0.88, 0.0)
    mix_at(buf, synth_chain_clank(rng), 0.06, 0.32, 0.25)

    # --- PHASE 2 (0.30..0.72s): Earth-shattering heavy iron landing SLAM! ---
    t_land = 0.295
    tl = np.arange(int(SR * 0.42)) / SR
    # Massive chest-thumping seismic sub-bass slam (135Hz -> 28Hz)
    f_slam = 28.0 + 107.0 * np.exp(-tl / 0.048)
    ph_slam = 2.0 * np.pi * np.cumsum(f_slam) / SR
    slam_sub = (
        1.25 * np.sin(ph_slam) * np.exp(-tl / 0.17)
        + 0.52 * np.sin(2.0 * ph_slam) * np.exp(-tl / 0.095)
    ) * np.clip(tl / 0.002, 0.0, 1.0)
    mix_at(buf, asym_saturate(slam_sub, drive=2.0), t_land, 1.25, 0.0)

    # Heavy iron armor impact ring + stone-cracking seismic crunch!
    mix_at(buf, synth_anvil_strike(0.36, rng, pitch_scale=0.64, velocity=1.05), t_land, 0.72, 0.0)
    for ch in range(2):
        crack = fft_filter(rng.standard_normal(len(tl)), lo_hz=80.0, hi_hz=3600.0, order=4) * np.clip(tl / 0.003, 0.0, 1.0) * np.exp(-tl / 0.085)
        rumble = fft_filter(rng.standard_normal(len(tl)), lo_hz=30.0, hi_hz=260.0, order=4) * np.clip(tl / 0.012, 0.0, 1.0) * np.exp(-tl / 0.21)
        mix_at(buf, pan_stereo(crack * 0.78 + rumble * 0.85, -0.45 if ch == 0 else 0.45), t_land, 0.82, 0.0)

    # Scattered cracked stone gravel debris pings
    for st_d, fd, pd in [(0.325, 1180.0, -0.52), (0.355, 1620.0, 0.55), (0.395, 940.0, -0.34), (0.440, 1410.0, 0.40)]:
        td2 = np.arange(int(SR * 0.055)) / SR
        grav = (
            fft_filter(rng.standard_normal(len(td2)), lo_hz=900.0, hi_hz=4400.0, order=4) * np.exp(-td2 / 0.010) * 0.65
            + np.sin(2.0 * np.pi * fd * td2) * np.exp(-td2 / 0.012) * 0.35
        )
        mix_at(buf, grav, st_d, 0.35, pd)

    out = stereo_reverb_custom(buf, wet=0.26, decay=0.48, ir_sec=1.05, lp_hz=3400.0, seed=2802)
    out = fade_edges(peak_soft_limit(out, 1.30), 0.001, 0.055)
    save_wav("sfx_mega_leap.wav", out, peak_db=-0.5)


# =============================================================================
# Registry & QA Verification
# =============================================================================

OVERHAUL_TARGETS: dict[str, Callable[[], None]] = {
    # BGM (2 overhaul + 7 new Boss/Floor/Ending tracks)
    "bgm_floor_1.ogg": build_bgm_floor_1,
    "bgm_floor_3.ogg": build_bgm_floor_3,
    "bgm_floor_9.ogg": build_bgm_floor_9,
    "bgm_floor_10.ogg": build_bgm_floor_10,
    "bgm_floor_11.ogg": build_bgm_floor_11,
    "bgm_boss_vaelkor.ogg": build_bgm_boss_vaelkor,
    "bgm_boss_kragmora.ogg": build_bgm_boss_kragmora,
    "bgm_boss_sovereign.ogg": build_bgm_boss_sovereign,
    "bgm_ending.ogg": build_bgm_ending,
    # SFX (17 overhaul + 8 new Boss/Flag/MEGA tracks)
    "sfx_mine_boom.wav": build_sfx_mine_boom,
    "sfx_slime_hit.wav": build_sfx_slime_hit,
    "sfx_shield_block.wav": build_sfx_shield_block,
    "sfx_heal.wav": build_sfx_heal,
    "sfx_goblin_wake.wav": build_sfx_goblin_wake,
    "sfx_goblin_steal.wav": build_sfx_goblin_steal,
    "sfx_goblin_die.wav": build_sfx_goblin_die,
    "sfx_goblin_bribe.wav": build_sfx_goblin_bribe,
    "sfx_relic_pilfer.wav": build_sfx_relic_pilfer,
    "sfx_shop_nope.wav": build_sfx_shop_nope,
    "sfx_anvil_forge.wav": build_sfx_anvil_forge,
    "sfx_legendary_buy.wav": build_sfx_legendary_buy,
    "sfx_ui_click.wav": build_sfx_ui_click,
    "sfx_typewriter_tick.wav": build_sfx_typewriter_tick,
    "sfx_cutscene_ambush.wav": build_sfx_cutscene_ambush,
    "sfx_victory.wav": build_sfx_victory,
    "sfx_gameover.wav": build_sfx_gameover,
    "sfx_flag_cleared_place.wav": build_sfx_flag_cleared_place,
    "sfx_flag_cleared_remove.wav": build_sfx_flag_cleared_remove,
    "sfx_boss_alert.wav": build_sfx_boss_alert,
    "sfx_boss_spell.wav": build_sfx_boss_spell,
    "sfx_boss_defeat.wav": build_sfx_boss_defeat,
    "sfx_boss_execute.wav": build_sfx_boss_execute,
    "sfx_mega_adapt.wav": build_sfx_mega_adapt,
    "sfx_mega_leap.wav": build_sfx_mega_leap,
}

BOSS_UPDATE_TARGETS: list[str] = [
    # Tweaked existing track (1)
    "sfx_goblin_die.wav",
    # New BGMs (7)
    "bgm_floor_9.ogg",
    "bgm_floor_10.ogg",
    "bgm_floor_11.ogg",
    "bgm_boss_vaelkor.ogg",
    "bgm_boss_kragmora.ogg",
    "bgm_boss_sovereign.ogg",
    "bgm_ending.ogg",
    # New SFX (8)
    "sfx_flag_cleared_place.wav",
    "sfx_flag_cleared_remove.wav",
    "sfx_boss_alert.wav",
    "sfx_boss_spell.wav",
    "sfx_boss_defeat.wav",
    "sfx_boss_execute.wav",
    "sfx_mega_adapt.wav",
    "sfx_mega_leap.wav",
]


def load_audio_file(path: str) -> tuple[np.ndarray, int, int]:
    if path.endswith(".ogg"):
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
            tmp = tf.name
        try:
            subprocess.run(["oggdec", "-Q", "-o", tmp, path], check=True)
            return load_audio_file(tmp)
        finally:
            if os.path.exists(tmp):
                os.remove(tmp)
    with wave.open(path, "rb") as wf:
        ch = wf.getnchannels()
        sr = wf.getframerate()
        raw = wf.readframes(wf.getnframes())
    arr = np.frombuffer(raw, dtype=np.int16).astype(np.float64) / 32768.0
    arr = arr.reshape(-1, ch) if ch > 1 else arr[:, None]
    return arr, sr, ch


def verify_targets(names: list[str]) -> bool:
    print(f"\n{'Track':28s} {'Ch':>2s} {'Dur':>7s} {'Peak dB':>9s} {'RMS dB':>9s} {'Centroid':>9s} {'Seam':>7s} {'Status':>7s}")
    print("-" * 86)
    all_ok = True
    for name in names:
        p = os.path.join(OUT_DIR, name)
        arr, sr, ch = load_audio_file(p)
        has_bad = bool(np.isnan(arr).any() or np.isinf(arr).any())
        dur = len(arr) / sr
        peak = float(np.max(np.abs(arr)))
        rms = float(np.sqrt(np.mean(arr ** 2)))
        peak_db = 20.0 * np.log10(max(peak, 1e-12))
        rms_db = 20.0 * np.log10(max(rms, 1e-12))
        mono = arr.mean(axis=1)
        spec = np.abs(np.fft.rfft(mono))
        freqs = np.fft.rfftfreq(len(mono), 1.0 / sr)
        cent = float(np.sum(freqs * spec) / max(np.sum(spec), 1e-12))
        seam_str = "  n/a"
        seam_ok = True
        if name.endswith(".ogg"):
            seam_diff = float(np.max(np.abs(arr[0] - arr[-1])))
            seam_str = f"{seam_diff:6.4f}"
            seam_ok = seam_diff < 0.08
        # QA thresholds: healthy peak -6.0 to -0.3 dBFS, healthy RMS (-22 to -6 dB), zero NaN/Inf
        ok = (not has_bad) and (-6.2 <= peak_db <= -0.25) and (-22.0 <= rms_db <= -6.0) and (dur > 0.05) and seam_ok
        if not ok:
            all_ok = False
        print(f"{name:28s} {ch:2d} {dur:6.2f}s {peak_db:8.2f}dB {rms_db:8.2f}dB {cent:7.0f}Hz {seam_str:>7s} {'PASS' if ok else 'WARN':>7s}")
    return all_ok


def main() -> None:
    parser = argparse.ArgumentParser(description="Selective audio synthesizer for Delvesweeper.")
    parser.add_argument("--only", nargs="+", help="Regenerate only specific track filenames.")
    parser.add_argument("--boss-update", action="store_true", help="Generate/verify only the 16 Boss OST & SFX update tracks.")
    parser.add_argument("--verify", action="store_true", help="Only run QA verification without regenerating.")
    args = parser.parse_args()

    if args.only:
        selected = args.only
    elif args.boss_update:
        selected = list(BOSS_UPDATE_TARGETS)
    else:
        selected = list(OVERHAUL_TARGETS.keys())
    unknown = [t for t in selected if t not in OVERHAUL_TARGETS]
    if unknown:
        print(f"ERROR: Refusing to touch non-registered tracks: {unknown}", file=sys.stderr)
        sys.exit(1)

    if not args.verify:
        for name in selected:
            print(f"Synthesizing {name}...")
            OVERHAUL_TARGETS[name]()
        print(f"\nGenerated {len(selected)} tracks.")

    ok = verify_targets(selected)
    if not ok:
        print("\nWARNING: One or more tracks fell outside strict QA bounds!", file=sys.stderr)
        sys.exit(2)
    print("\nALL QA CHECKS PASSED!")


if __name__ == "__main__":
    main()

