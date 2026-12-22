#!/usr/bin/env python3
"""Vẽ hình nhân vật bằng code theo GDD mục 11: đen trắng, hoạt hình thập niên 90, viền dày, đổ bóng bằng nét gạch chéo, đầu trống trơn. Chạy: python3 tools/gen_art.py
Kết quả: assets/art/units/<id>.png (256x512, nền trong suốt, nhìn sang phải). Bạn có thể ghi đè bằng hình vẽ tay cùng tên."""
from PIL import Image, ImageDraw
import numpy as np
import os
S = 3
W, H = 256 * S, 512 * S
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "units")
INK = (18, 18, 24, 255)
SKIN = (233, 224, 210, 255)
LW = 7 * S
DEP = {"Pháp chế": (112, 72, 168), "Kế toán": (62, 140, 92), "Marketing": (226, 138, 52), "Bảo vệ": (60, 100, 176), "Boss": (150, 30, 40)}

TONES = np.array([78, 128, 182, 228, 252])
def toon(im):
    """Đổi sang đen trắng 5 mức xám, rồi vẽ nét gạch chéo ở mép phải và mép dưới mỗi hình (đổ bóng kiểu hoạt hình cũ)."""
    a = np.array(im).astype(np.int32)
    alpha = a[..., 3] > 128
    lum = (0.3 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2])
    is_ink = lum < 26
    idx = np.abs(lum[..., None] - TONES[None, None, :]).argmin(-1)
    gray = TONES[idx]
    gray[is_ink] = 12
    out = np.zeros_like(a)
    out[..., 0] = out[..., 1] = out[..., 2] = gray
    out[..., 3] = np.where(alpha, 255, 0)
    # bóng gạch: vùng mép phải/dưới của từng mảng màu (so với chính nó dịch lên trái)
    d = 7 * S
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    shadow = np.zeros(alpha.shape, bool)
    for t in np.unique(gray):
        if t < 120 or t == 12: continue
        m = (gray == t) & alpha
        sh = np.roll(np.roll(m, -d, axis=0), -d, axis=1)
        shadow |= m & ~sh
    hatch = ((xx - yy) % (6 * S) < 2 * S)
    h = shadow & hatch
    out[h, 0] = out[h, 1] = out[h, 2] = 12
    return Image.fromarray(out.astype(np.uint8), "RGBA")

def sh(c, f): return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)

class Fig:
    def __init__(s, color, k=1.0, wide=1.0, bx=108):
        s.im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); s.d = ImageDraw.Draw(s.im)
        s.c, s.k, s.w, s.x = color, k, wide, bx
        s.feet = 492
    def p(s, *v): return [a * S for a in v]
    def rect(s, x0, y0, x1, y1, fill, r=0):
        s.d.rounded_rectangle(s.p(x0, y0, x1, y1), radius=r * S, fill=fill, outline=INK, width=LW)
    def ell(s, x0, y0, x1, y1, fill):
        s.d.ellipse(s.p(x0, y0, x1, y1), fill=fill, outline=INK, width=LW)
    def poly(s, pts, fill):
        s.d.polygon([(a * S, b * S) for a, b in pts], fill=fill, outline=INK)
        s.d.line([(a * S, b * S) for a, b in pts] + [(pts[0][0] * S, pts[0][1] * S)], fill=INK, width=LW, joint="curve")
    def line(s, pts, w=5, col=INK):
        s.d.line([(a * S, b * S) for a, b in pts], fill=col, width=w * S, joint="curve")
    def body(s, hair=None, hat=None, tie=True):
        k, w, x = s.k, s.w, s.x
        f = s.feet
        leg_h, tor_h, head_r = 105 * k, 118 * k, 46 * k
        hip = f - leg_h; sho = hip - tor_h; hy = sho - head_r - 6
        tw = 48 * w * k
        # chân
        s.rect(x - tw * 0.7, hip - 6, x - 4, f, sh(s.c, 0.55), 6)
        s.rect(x + 4, hip - 6, x + tw * 0.7, f, sh(s.c, 0.55), 6)
        s.rect(x - tw * 0.7, f - 14, x - 4 + 14, f, INK, 5)
        s.rect(x + 4, f - 14, x + tw * 0.7 + 14, f, INK, 5)
        # thân
        s.rect(x - tw, sho, x + tw, hip + 10, s.c, 16)
        if tie: s.poly([(x + 6, sho + 2), (x + 20, sho + 2), (x + 16, sho + 70 * k), (x + 12, sho + 80 * k), (x + 8, sho + 70 * k)], sh(s.c, 0.5))
        # đầu không mặt
        s.ell(x - head_r, hy - head_r, x + head_r, hy + head_r, SKIN)
        if hair: s.d.pieslice(s.p(x - head_r, hy - head_r, x + head_r, hy + head_r), 180, 360, fill=hair, outline=INK, width=LW)
        s.sho, s.hip, s.hy, s.hr, s.tw = sho, hip, hy, head_r, tw
    def arm_front(s, hand=(30, 20)):
        x, sho = s.x, s.sho + 14 * s.k
        hx, hy = x + s.tw + hand[0], sho + 70 * s.k + hand[1]
        s.line([(x + s.tw - 6, sho), (hx, hy)], 16, INK); s.line([(x + s.tw - 6, sho), (hx, hy)], 9, s.c)
        s.ell(hx - 9, hy - 9, hx + 9, hy + 9, SKIN)
        return hx, hy
    def arm_back(s):
        x, sho = s.x, s.sho + 14 * s.k
        s.line([(x - s.tw + 6, sho), (x - s.tw - 14, sho + 80 * s.k)], 16, INK); s.line([(x - s.tw + 6, sho), (x - s.tw - 14, sho + 80 * s.k)], 9, sh(s.c, 0.8))
    def save(s, name):
        s.im = toon(s.im)
        s.im.resize((256, 512), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))

def paper(f, x, y, w=44, h=56, col=(245, 245, 235, 255)):
    f.rect(x, y, x + w, y + h, col, 3)
    for i in range(1, 5): f.line([(x + 6, y + i * h / 5), (x + w - 6, y + i * h / 5)], 2)

# ---------------- quân thường ----------------
def thu_ky_phap_che():
    f = Fig(DEP["Pháp chế"], 0.85, 0.85); f.body(hair=(60, 40, 70, 255)); f.arm_back(); hx, hy = f.arm_front((20, -20))
    paper(f, hx - 6, hy - 52, 48, 60); f.ell(hx + 20, hy - 16, hx + 46, hy + 10, (200, 60, 60, 255)); f.save("thu_ky_phap_che")
def ke_toan_vien():
    f = Fig(DEP["Kế toán"], 0.9, 1.15); f.body(); f.arm_back(); hx, hy = f.arm_front((26, -10))
    f.rect(hx - 8, hy - 70, hx + 52, hy + 30, (150, 110, 70, 255), 4)
    for r in range(4):
        f.line([(hx - 4, hy - 56 + r * 20), (hx + 48, hy - 56 + r * 20)], 3)
        for c in range(3): f.ell(hx + 4 + c * 16, hy - 62 + r * 20, hx + 14 + c * 16, hy - 52 + r * 20, (240, 230, 200, 255))
    f.save("ke_toan_vien")
def nhan_vien_marketing():
    f = Fig(DEP["Marketing"], 0.88, 0.85); f.body(hair=(40, 30, 30, 255)); f.arm_back(); hx, hy = f.arm_front((34, -30))
    f.poly([(hx, hy - 8), (hx + 60, hy - 34), (hx + 60, hy + 18), (hx, hy + 4)], (230, 200, 60, 255)); f.rect(hx - 14, hy - 8, hx, hy + 8, INK, 2)
    paper(f, f.x - 82, f.hip - 40, 28, 36); f.save("nhan_vien_marketing")
def bao_ve_ca_dem():
    f = Fig((52, 62, 96, 255), 0.9, 1.3); f.body(tie=False); f.d.pieslice(f.p(f.x - 40, f.hy - 40, f.x + 40, f.hy + 30), 180, 360, fill=INK)
    f.arm_back(); hx, hy = f.arm_front((24, 0)); f.rect(hx - 6, hy - 14, hx + 70, hy + 6, (60, 60, 70, 255), 6); f.ell(hx + 56, hy - 18, hx + 84, hy + 10, (250, 240, 150, 255)); f.save("bao_ve_ca_dem")
def thu_quy():
    f = Fig(DEP["Kế toán"], 0.95, 0.95); f.body(hair=(90, 60, 30, 255)); f.arm_back(); hx, hy = f.arm_front((14, 10))
    f.rect(hx - 20, hy - 6, hx + 36, hy + 40, (90, 90, 100, 255), 4); f.ell(hx - 4, hy + 8, hx + 20, hy + 32, (220, 190, 60, 255))
    f.ell(f.x - f.tw - 38, f.hip - 24, f.x - f.tw + 12, f.hip + 36, (210, 170, 60, 255)); f.save("thu_quy")
def bao_ve_tuan_tra():
    f = Fig(DEP["Bảo vệ"], 1.0, 0.9); f.body(tie=False); f.d.pieslice(f.p(f.x - 40, f.hy - 40, f.x + 40, f.hy + 30), 180, 360, fill=INK)
    f.line([(f.x - f.tw, f.sho + 50), (f.x + f.tw, f.sho + 50)], 8, (230, 230, 80, 255)); f.arm_back(); hx, hy = f.arm_front((40, -40))
    f.line([(hx - 20, hy + 50), (hx + 50, hy - 70)], 10, INK); f.line([(hx - 20, hy + 50), (hx + 50, hy - 70)], 5, (90, 90, 100, 255)); f.save("bao_ve_tuan_tra")
def chuyen_vien_truyen_thong():
    f = Fig(DEP["Marketing"], 0.95, 0.9); f.body(hair=(60, 50, 90, 255)); f.arm_back(); hx, hy = f.arm_front((26, -10))
    f.rect(hx - 6, hy - 30, hx + 64, hy + 20, (70, 70, 80, 255), 6); f.ell(hx + 44, hy - 16, hx + 76, hy + 16, (160, 200, 230, 255))
    f.line([(f.x - f.tw, f.hip), (f.x - f.tw - 30, f.feet - 10), (f.x - 100, f.feet)], 4); f.save("chuyen_vien_truyen_thong")
def luat_su():
    f = Fig((40, 36, 56, 255), 1.0, 0.95); f.body(hair=(30, 30, 40, 255)); f.arm_back(); hx, hy = f.arm_front((28, -26))
    f.rect(hx - 8, hy - 50, hx + 50, hy + 16, (130, 40, 50, 255), 3); f.line([(hx + 4, hy - 40), (hx + 40, hy - 40)], 3, (230, 200, 90, 255))
    f.line([(f.x - f.tw - 14, f.sho + 74), (f.x - f.tw - 54, f.sho + 20)], 6); f.ell(f.x - f.tw - 62, f.sho + 10, f.x - f.tw - 44, f.sho + 28, SKIN); f.save("luat_su")
def ke_toan_truong():
    f = Fig(DEP["Kế toán"], 1.08, 1.45); f.body(hair=(190, 190, 195, 255)); f.arm_back(); hx, hy = f.arm_front((18, 0))
    for i, c in enumerate([(120, 50, 50, 255), (50, 80, 120, 255), (60, 110, 70, 255), (150, 120, 60, 255), (90, 60, 110, 255)]):
        f.rect(hx - 20, hy - 20 - i * 26, hx + 44, hy + 2 - i * 26, c, 3)
    f.line([(f.x + 6, f.hy + 4), (f.x + 28, f.hy + 4)], 5); f.save("ke_toan_truong")
def doi_truong_bao_ve():
    f = Fig(DEP["Bảo vệ"], 1.1, 1.4); f.body(tie=False); f.d.pieslice(f.p(f.x - 46, f.hy - 46, f.x + 46, f.hy + 34), 180, 360, fill=INK)
    f.ell(f.x - 30, f.sho + 18, f.x - 6, f.sho + 44, (230, 200, 60, 255)); f.arm_back(); hx, hy = f.arm_front((34, -6))
    f.rect(hx - 8, hy - 70, hx + 44, hy + 56, (80, 110, 150, 255), 14); f.line([(hx + 18, hy - 56), (hx + 18, hy + 42)], 4); f.save("doi_truong_bao_ve")
def giam_doc_marketing():
    f = Fig((236, 206, 150, 255), 1.1, 0.95); f.body(hair=(30, 30, 35, 255)); f.rect(f.x - 30, f.hy - 8, f.x + 34, f.hy + 6, INK, 3)
    f.arm_back(); hx, hy = f.arm_front((30, -40)); f.rect(hx - 8, hy - 34, hx + 22, hy + 22, (40, 40, 50, 255), 5); f.ell(hx + 22, hy - 60, hx + 60, hy - 22, (240, 120, 60, 255))
    f.line([(hx + 30, hy - 52), (hx + 52, hy - 30)], 4, (255, 255, 255, 255)); f.save("giam_doc_marketing")
def truong_phong_phap_che():
    f = Fig((52, 30, 84, 255), 1.12, 1.15); f.body(hair=(210, 210, 215, 255)); f.poly([(f.x - f.tw - 6, f.sho + 10), (f.x - f.tw - 40, f.feet - 20), (f.x - 10, f.feet - 40), (f.x - 8, f.sho + 10)], (40, 24, 66, 255))
    f.arm_back(); hx, hy = f.arm_front((30, -50)); f.line([(hx, hy + 30), (hx, hy - 30)], 8); f.rect(hx - 22, hy - 54, hx + 22, hy - 26, (150, 110, 60, 255), 4); f.save("truong_phong_phap_che")

# ---------------- boss (đỏ sẫm / đen vàng) ----------------
B = DEP["Boss"]
def quan_doc_xuong():
    f = Fig((120, 70, 40, 255), 1.15, 1.5); f.body(tie=False); f.rect(f.x - f.tw + 6, f.sho + 24, f.x + f.tw - 6, f.hip + 8, (60, 60, 70, 255), 8)
    for i in range(5): f.ell(f.x - 30 + i * 12, f.sho + 50 + (i % 2) * 20, f.x - 20 + i * 12, f.sho + 60 + (i % 2) * 20, (30, 30, 80, 255))
    f.arm_back(); hx, hy = f.arm_front((34, -40)); f.line([(hx - 6, hy + 60), (hx + 30, hy - 110)], 14); f.ell(hx + 8, hy - 140, hx + 70, hy - 84, (150, 150, 160, 255)); f.save("quan_doc_xuong")
def thu_thu():
    f = Fig((70, 60, 90, 255), 1.15, 1.0); f.body(hair=(200, 200, 205, 255)); f.ell(f.x - 30, f.hy - 4, f.x + 30, f.hy + 20, (0, 0, 0, 0)); f.line([(f.x - 28, f.hy), (f.x + 28, f.hy)], 5)
    f.arm_back(); f.arm_front((20, -20))
    for i, (dx, dy) in enumerate([(-70, -150), (76, -100), (-80, 10), (84, 40)]):
        f.rect(f.x + dx, f.sho + dy, f.x + dx + 44, f.sho + dy + 34, [(150, 60, 60, 255), (60, 90, 150, 255), (90, 130, 80, 255), (170, 130, 60, 255)][i], 3)
    f.save("thu_thu")
def tong_bien_tap():
    f = Fig((60, 60, 70, 255), 1.15, 1.1); f.body(hair=(40, 30, 30, 255)); f.poly([(f.x - f.tw - 4, f.sho + 8), (f.x - f.tw - 36, f.feet - 40), (f.x - 8, f.feet - 60), (f.x - 8, f.sho + 8)], (46, 46, 54, 255))
    f.arm_back(); hx, hy = f.arm_front((30, -60)); f.line([(hx - 10, hy + 100), (hx + 14, hy - 130)], 10); f.poly([(hx + 14, hy - 130), (hx + 26, hy - 130), (hx + 22, hy - 170)], (200, 30, 40, 255))
    f.ell(f.x + 30, f.sho + 90, f.x + 56, f.sho + 116, (200, 30, 40, 255)); f.save("tong_bien_tap")
def giam_doc_tai_chinh():
    f = Fig((24, 24, 30, 255), 1.2, 0.8); f.body(hair=(30, 30, 30, 255)); f.line([(f.x + 4, f.sho), (f.x + 4, f.hip)], 4, (200, 170, 60, 255)); f.arm_back(); hx, hy = f.arm_front((26, -50))
    f.ell(hx - 26, hy - 66, hx + 26, hy - 14, (230, 190, 60, 255)); f.line([(hx - 6, hy - 50), (hx + 6, hy - 30)], 5, INK)
    for i, t in enumerate([(-100, 60), (-84, 110)]): f.ell(f.x + t[0], f.feet - 6, f.x + t[0] + 24, f.feet + 4, (60, 60, 60, 255))
    f.save("giam_doc_tai_chinh")
def chu_tich():
    f = Fig((14, 14, 20, 255), 1.2, 1.5); f.body(tie=False); f.poly([(f.x - 12, f.sho + 4), (f.x + 12, f.sho + 4), (f.x + 8, f.hip), (f.x - 8, f.hip)], (200, 170, 60, 255))
    f.d.ellipse(f.p(f.x - f.hr, f.hy - f.hr, f.x + f.hr, f.hy + f.hr), fill=(240, 240, 240, 255), outline=INK, width=LW)
    f.line([(f.x + f.tw + 4, f.sho + 10), (f.x + f.tw + 50, f.sho + 120)], 7); f.rect(f.x + f.tw + 40, f.sho + 112, f.x + f.tw + 84, f.sho + 150, (200, 170, 60, 255), 4)
    f.rect(f.x - 90, f.hip + 20, f.x + 100, f.feet - 20, (46, 20, 24, 255), 8); f.save("chu_tich")

os.makedirs(OUT, exist_ok=True)
for fn in [thu_ky_phap_che, ke_toan_vien, nhan_vien_marketing, bao_ve_ca_dem, thu_quy, bao_ve_tuan_tra, chuyen_vien_truyen_thong, luat_su,
           ke_toan_truong, doi_truong_bao_ve, giam_doc_marketing, truong_phong_phap_che, quan_doc_xuong, thu_thu, tong_bien_tap, giam_doc_tai_chinh, chu_tich]:
    fn()
# bảng xem trước
names = sorted(f for f in os.listdir(OUT) if f.endswith(".png") and not f.startswith("_"))
sheet = Image.new("RGBA", (256 * 6, 512 * 3), (60, 60, 72, 255))
for i, n in enumerate(names): sheet.alpha_composite(Image.open(os.path.join(OUT, n)), (256 * (i % 6), 512 * (i // 6)))
sheet.resize((256 * 6 // 2, 512 * 3 // 2)).save("/tmp/art_sheet.png")
print("xong", len(names))
