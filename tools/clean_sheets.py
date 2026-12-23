#!/usr/bin/env python3
"""Dọn sprite sheet do AI tạo: xóa nền trắng (chỉ phần nối với mép ảnh), chuẩn hóa cỡ và vị trí, xuất khung 256x512 dạng WebP (nhẹ hơn PNG khoảng 4 lần, vẫn có nền trong suốt).
Cách dùng: python3 tools/clean_sheets.py <thư mục chứa idle.png walk.png ...> <id quân>
Mỗi sheet: số khung = rộng / (cao / 2). Cả sheet dùng chung một tỉ lệ co, lấy từ khung đầu (tư thế đứng) cao 450 px trong khung 512,
chân khung đầu nằm ở y=500, nên chuyển động giữa các khung được giữ nguyên."""
import sys, os
import numpy as np
from PIL import Image
from scipy import ndimage

FW, FH = 256, 512
TARGET_H, FOOT_Y = 450, 500
NAMES = ["idle", "walk", "attack", "ultimate", "hit", "death"]

def remove_bg(im):
    a = np.array(im.convert("RGBA")).astype(np.int32)
    rgb = a[..., :3]
    near_white = (rgb.min(-1) > 205 ) & ((rgb.max(-1) - rgb.min(-1)) < 28) | (a[..., 3] < 8)
    lab, n = ndimage.label(near_white)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    # Mảng trắng lớn nằm thấp trong khung (bụi, nền dưới chân do AI vẽ) cũng bỏ, kể cả khi không nối với mép
    fh = a.shape[0]
    sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    ys = ndimage.center_of_mass(np.ones_like(lab), lab, range(1, n + 1))
    for i, (sz, c) in enumerate(zip(sizes, ys), start=1):
        if sz > 0.004 * a.shape[0] * a.shape[1] and c[0] > fh * 0.72:
            bg |= lab == i
    # viền mềm: điểm ảnh sát nền mờ dần
    edge = ndimage.binary_dilation(bg, iterations=2) & ~bg
    out = a.copy()
    out[bg, 3] = 0
    soft = edge & (rgb.min(-1) > 170)
    out[soft, 3] = np.minimum(out[soft, 3], 110)
    return Image.fromarray(out.astype(np.uint8), "RGBA")

def process(path):
    im = Image.open(path).convert("RGBA")
    fh = im.height; fw = fh // 2; n = max(1, round(im.width / fw))
    im = remove_bg(im)
    frames = [im.crop((i * fw, 0, (i + 1) * fw, fh)) for i in range(n)]
    b0 = frames[0].getbbox()
    if not b0: raise SystemExit(f"{path}: khung đầu trống")
    k = TARGET_H / (b0[3] - b0[1])
    cx0 = (b0[0] + b0[2]) / 2
    sheet = Image.new("RGBA", (FW * n, FH), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s = f.resize((max(1, round(fw * k)), max(1, round(fh * k))), Image.LANCZOS)
        # đặt sao cho tâm ngang và chân của khung đầu rơi đúng chỗ, mọi khung dùng chung phép dịch
        ox = round(FW / 2 - cx0 * k)
        oy = round(FOOT_Y - b0[3] * k)
        cell = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        cell.alpha_composite(s, (ox, oy)) if (ox >= 0 and oy >= 0) else cell.paste(s, (ox, oy), s)
        sheet.alpha_composite(cell, (i * FW, 0))
    return sheet, n

def main():
    if len(sys.argv) != 3: sys.exit(__doc__)
    src, uid = sys.argv[1:]
    out = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "anims", uid)
    os.makedirs(out, exist_ok=True)
    for n in NAMES:
        p = os.path.join(src, n + ".png")
        if os.path.exists(p):
            sheet, k = process(p)
            sheet.save(os.path.join(out, n + ".webp"), quality=90, method=6)
            old = os.path.join(out, n + ".png")
            if os.path.exists(old): os.remove(old)
            print(uid, n, k, "khung")

main()
