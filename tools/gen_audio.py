#!/usr/bin/env python3
"""Tạo toàn bộ âm thanh của game bằng tổng hợp (không dùng nguồn ngoài, nên không vướng bản quyền).
Chạy: python3 tools/gen_audio.py   (cần numpy và ffmpeg). Kết quả: assets/audio/*.ogg"""
import numpy as np, subprocess, wave, os, tempfile
SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, r=0.1):
    e = np.ones(n); na = max(1, int(a * SR)); nr = max(1, int(r * SR))
    e[:na] = np.linspace(0, 1, na); e[-nr:] *= np.linspace(1, 0, nr)[: len(e[-nr:])]; return e
def sq(f, d, duty=0.5): x = t(d); return np.where((x * f) % 1 < duty, 1.0, -1.0)
def tri(f, d): x = (t(d) * f) % 1; return 4 * np.abs(x - 0.5) - 1
def sine(f, d): return np.sin(2 * np.pi * f * t(d))
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def sweep(f0, f1, d, kind="sq"):
    x = t(d); f = np.linspace(f0, f1, len(x)); ph = np.cumsum(f) / SR
    return np.sign(np.sin(2 * np.pi * ph)) if kind == "sq" else np.sin(2 * np.pi * ph)
def lp(x, k=8): return np.convolve(x, np.ones(k) / k, mode="same")
def seq(notes, d, wave=sq, gap=0.0):
    return np.concatenate([np.concatenate([wave(f, d) * env(int(SR * d), 0.004, d * 0.6), np.zeros(int(SR * gap))]) for f in notes])
def mix(*xs):
    n = max(len(x) for x in xs); o = np.zeros(n)
    for x in xs: o[: len(x)] += x
    return o

def save(name, x, vol=0.6):
    x = x / (np.max(np.abs(x)) + 1e-9) * vol
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "a.wav")
        with wave.open(p, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, name + ".ogg")], check=True)

N = {"C4": 261.63, "D4": 293.66, "E4": 329.63, "F4": 349.23, "G4": 392.0, "A4": 440.0, "B4": 493.88, "C5": 523.25, "E5": 659.25, "G5": 783.99, "C6": 1046.5}
os.makedirs(OUT, exist_ok=True)
# --- hiệu ứng ---
save("click", lp(sine(520, 0.06) * env(int(SR * 0.06), 0.004, 0.05), 3), 0.12)
save("hit", mix(lp(noise(0.09), 6) * env(int(SR * 0.09), 0.001, 0.08), sweep(300, 90, 0.09, "sine")), 0.5)
save("death", mix(sweep(400, 60, 0.35, "sq") * env(int(SR * 0.35), 0.003, 0.3), lp(noise(0.3), 12) * 0.4 * env(int(SR * 0.3), 0.001, 0.28)), 0.55)
save("ultimate", mix(sweep(200, 1200, 0.45, "sq") * env(int(SR * 0.45), 0.01, 0.2) * 0.6, sweep(100, 600, 0.45, "sine")), 0.6)
save("ink_gain", seq([N["E5"], N["G5"], N["C6"]], 0.06, sq), 0.4)
save("ink_spend", seq([N["G5"], N["E5"]], 0.06, tri), 0.45)
save("buy", seq([N["C5"], N["E5"], N["G5"], N["C6"]], 0.055, sq), 0.45)
save("craft", mix(seq([N["C4"], N["E4"], N["G4"], N["C5"], N["E5"]], 0.07, tri), lp(noise(0.35), 4) * 0.15), 0.5)
save("attach", mix(sq(220, 0.05) * env(int(SR * 0.05), 0.001, 0.04), np.concatenate([np.zeros(int(SR * 0.05)), sq(440, 0.08) * env(int(SR * 0.08), 0.001, 0.07)])), 0.4)
save("win", seq([N["C5"], N["E5"], N["G5"], N["C6"], N["G5"], N["C6"]], 0.11, sq), 0.5)
save("lose", seq([N["E4"], N["D4"], N["C4"], 196.0, 164.8], 0.17, tri), 0.55)
save("warning", np.concatenate([sq(440, 0.1) * env(int(SR * 0.1), 0.002, 0.05), np.zeros(int(SR * 0.05)), sq(440, 0.1) * env(int(SR * 0.1), 0.002, 0.05)]), 0.4)

# --- nhạc nền lặp ---
def music(bpm, bass_pat, lead_pat, bars, lead_wave=sq, root=110.0, hat=True):
    step = 60 / bpm / 2; total = int(SR * step * 8 * bars); out = np.zeros(total)
    for bar in range(bars):
        for i in range(8):
            k = bar * 8 + i; pos = int(SR * step * k)
            def add(x, a=1.0):
                nonlocal out
                end = min(total, pos + len(x)); out[pos:end] += x[: end - pos] * a
            b = bass_pat[(bar % len(bass_pat))]
            add(tri(root * b, step * 0.9) * env(int(SR * step * 0.9), 0.005, step * 0.5), 0.9)
            m = lead_pat[(bar * 8 + i) % len(lead_pat)]
            if m: add(lead_wave(root * 2 * m, step * 0.8, ) * env(int(SR * step * 0.8), 0.004, step * 0.6) * 0.18, 1.0)
            if hat and i % 2 == 1: add(lp(noise(0.03), 3) * env(int(SR * 0.03), 0.001, 0.025), 0.25)
            if i % 4 == 0: add(sweep(160, 50, 0.1, "sine") * env(int(SR * 0.1), 0.001, 0.08), 0.8)
    return out
# Am - F - C - G (tỉ lệ so với gốc A=110)
bass = [1.0, 0.794, 1.189, 0.891]
menu_lead = [2, 0, 2.378, 0, 3, 0, 2.378, 0] * 2 + [1.682, 0, 2, 0, 2.52, 0, 2, 0] * 2
save("music_menu", music(80, bass, menu_lead, 4, tri), 0.5)
bat_lead = [3, 2.378, 3, 4, 3, 2.378, 2, 2.378] * 2 + [2.52, 2, 2.52, 3.36, 2.52, 2, 1.68, 2] * 2
save("music_battle", music(124, bass, bat_lead, 4, sq), 0.5)
boss_lead = [4, 3, 2.378, 3, 4, 4.76, 4, 3] * 2 + [3.36, 2.52, 2, 2.52, 3.36, 4, 3.36, 2.52] * 2
save("music_boss", music(146, [1.0, 1.0, 0.944, 0.891], boss_lead, 4, sq, 98.0), 0.5)

# --- nhạc riêng từng ải: music_stageN (đường đi, hợp đồng, cốt truyện), music_battleN, music_bossN ---
# (gốc, nhịp nền, hợp âm theo bar, giai điệu, sóng, nhịp nhạc đường đi, có hat không)
STAGES = [
    (110.0, [1.0, 0.794, 1.189, 0.891], [2, 0, 2.378, 0, 3, 0, 2.378, 0] * 2 + [1.682, 0, 2, 0, 2.52, 0, 2, 0] * 2, tri, 92, True),    # xưởng in: máy móc đều
    (98.0, [1.0, 1.122, 0.841, 0.749], [3, 0, 0, 2.378, 0, 0, 2.828, 0] * 2 + [2.52, 0, 0, 2, 0, 0, 2.378, 0] * 2, sine, 66, False),     # thư viện: thưa, mơ hồ
    (123.5, [1.0, 0.89, 1.335, 1.0], [2, 2, 0, 2.378, 2, 0, 3, 0] * 2 + [3, 3, 0, 2.52, 2, 0, 2.378, 0] * 2, sq, 104, True),            # biên tập: gõ máy chữ
    (73.4, [1.0, 1.0, 0.944, 0.841], [4, 0, 0, 0, 3.36, 0, 0, 0] * 2 + [3, 0, 0, 0, 2.52, 0, 0, 0] * 2, sine, 58, False),               # kho chìm: trầm, nặng nề
    (87.3, [1.0, 1.414, 0.944, 1.335], [4, 4.76, 3.36, 4.76, 4, 5.04, 3.36, 2.83] * 2 + [4.76, 4, 4.76, 5.66, 4.76, 4, 3.36, 4] * 2, sq, 112, True),  # tòa tháp: căng, lệch tông
]
for i, (root, bass_p, lead, wv, bpm, hat) in enumerate(STAGES, start=1):
    save("music_stage%d" % i, music(bpm * 0.8 if i != 3 else bpm * 0.8, bass_p, lead, 4, wv, root, hat and i % 2 == 1 and False), 0.45)
    save("music_battle%d" % i, music(bpm + 36, bass_p, lead, 4, sq if wv is not sine else tri, root, True), 0.5)
    boss_lead = [x * 1.5 if x else 0 for x in lead]
    save("music_boss%d" % i, music(bpm + 56, [bass_p[0], bass_p[0], bass_p[2], bass_p[3]], boss_lead, 4, sq, root * 0.9, True), 0.5)
print("xong")
