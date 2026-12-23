#!/usr/bin/env python3
"""Dọn sprite sheet do AI tạo: xóa nền trắng (chỉ phần nối với mép ảnh), chuẩn hóa cỡ và vị trí, xuất khung 256x512 dạng WebP (nhẹ hơn PNG khoảng 4 lần, vẫn có nền trong suốt).
Cách dùng: python3 tools/clean_sheets.py <thư mục chứa idle.png walk.png ...> <id quân> [tên=số khung ...]
Ví dụ sheet có khung không đều/vươn rộng: ... luat_su attack=6 (khung xuất ra rộng 384/512, ghi frames.json cho game)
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
    # lỗ trắng tinh nằm giữa tay và thân (nền bị kẹt trong nhân vật): bỏ nếu đủ lớn
    pure = (rgb.min(-1) > 238) & ((rgb.max(-1) - rgb.min(-1)) < 12)
    plab, pn = ndimage.label(pure)
    for i, sz in enumerate(ndimage.sum(pure, plab, range(1, pn + 1)), start=1):
        if sz > 250: bg |= plab == i
    # viền mềm: điểm ảnh sát nền mờ dần
    edge = ndimage.binary_dilation(bg, iterations=2) & ~bg
    out = a.copy()
    out[bg, 3] = 0
    soft = edge & (rgb.min(-1) > 170)
    out[soft, 3] = np.minimum(out[soft, 3], 110)
    return Image.fromarray(out.astype(np.uint8), "RGBA")

def process(path, n_override=0):
    im = Image.open(path).convert("RGBA")
    fh = im.height; n = n_override or max(1, round(im.width / (fh // 2))); fw = im.width // n
    im = remove_bg(im)
    if n_override:
        # khung do AI vẽ không nằm đều trên lưới: gom các mảng liên thông, mảng lớn là thân nhân vật,
        # mảnh nhỏ (sách, giấy, tay rời) gán cho thân gần nhất
        A = np.array(im)[:, :, 3] > 40
        lab, m = ndimage.label(ndimage.binary_dilation(A, iterations=3))
        areas = ndimage.sum(A, lab, range(1, m + 1))
        cent = ndimage.center_of_mass(A, lab, range(1, m + 1))
        big = sorted(np.argsort(areas)[-n:], key=lambda j: cent[j][1])
        sl = ndimage.find_objects(lab)
        merged = m < n or any((sl[j][1].stop - sl[j][1].start) > 1.6 * fw for j in big)
        if merged:
            # các khung dính nhau (tay/vũ khí chạm khung bên): cắt tại cột ít mực nhất gần ranh giới danh nghĩa
            col = A.sum(0); cuts = [0]
            for i in range(1, n):
                c = i * fw; w = int(fw * 0.3)
                seg = col[c - w:c + w]; cuts.append(c - w + int(np.nonzero(seg <= seg.min() + 8)[0].max()))
            cuts.append(im.width)
            colown = np.zeros(im.width, int)
            for i in range(n): colown[cuts[i]:cuts[i + 1]] = i
            bx = [(cuts[i] + cuts[i + 1]) / 2 for i in range(n)]
            ownimg = np.zeros(lab.shape, int)
            l0, c0 = ndimage.label(A, structure=np.ones((3, 3)))   # mảng liên thông thật (không bành)
            ar0 = ndimage.sum(A, l0, range(1, c0 + 1))
            sl0 = ndimage.find_objects(l0)
            cen0 = ndimage.center_of_mass(A, l0, range(1, c0 + 1))
            for j in range(c0):
                msk = l0 == j + 1
                if ar0[j] < 3000: continue
                if sl0[j][1].stop - sl0[j][1].start > 1.6 * fw:
                    ownimg[msk] = colown[np.nonzero(msk)[1]]          # dính nhiều khung: cắt theo cột
                else:
                    ownimg[msk] = min(range(n), key=lambda i: abs(cen0[j][1] - bx[i]))
            # mảnh rời nhỏ (giấy, tia, đốm) theo chủ của điểm ảnh lớn gần nhất
            small = np.isin(l0, [i + 1 for i, v in enumerate(ar0) if v < 3000])
            bigpx = A & ~small
            if small.any() and bigpx.any():
                _, (iy, ix) = ndimage.distance_transform_edt(~bigpx, return_indices=True)
                ownimg[small] = ownimg[iy[small], ix[small]]
            lab = ownimg + 1
            owner = np.arange(n + 1) - 1
            owner[0] = 0
        else:
            bx = [cent[j][1] for j in big]
            owner = np.zeros(m + 1, int)
            for j in range(m):
                owner[j + 1] = min(range(n), key=lambda i: abs(cent[j][1] - bx[i]))
            for i, j in enumerate(big): owner[j + 1] = i
        full = np.array(im); frames = []
        for i in range(n):
            mask = (owner[lab] == i) & ndimage.binary_dilation(A, iterations=0) if False else (owner[lab] == i)
            arr = full.copy(); arr[~mask | ~A, 3] = 0
            ys, xs = np.nonzero(arr[:, :, 3] > 0)
            canvas = Image.new("RGBA", (fw * 3, fh), (0, 0, 0, 0))
            canvas.paste(Image.fromarray(arr), (fw * 3 // 2 - int(bx[i]), 0))
            frames.append(canvas)
        fw = fw * 3
        cx_anchor = fw // 2
    else:
        frames = [im.crop((i * fw, 0, (i + 1) * fw, fh)) for i in range(n)]
    b0 = frames[0].getbbox()
    if not b0: raise SystemExit(f"{path}: khung đầu trống")
    k = TARGET_H / (b0[3] - b0[1])
    cx0 = fw / 2 if n_override else (b0[0] + b0[2]) / 2
    # nếu động tác vươn ra ngoài khung 256 thì thu nhỏ cả sheet vừa đủ (không cắt cụt)
    lo = min((f.getbbox() or (cx0, 0, cx0, 0))[0] for f in frames) - cx0
    hi = max((f.getbbox() or (cx0, 0, cx0, 0))[2] for f in frames) - cx0
    # sheet có động tác vươn xa: mở rộng khung (384 hoặc 512) thay vì thu nhỏ nhân vật
    FWo = FW
    if n_override:
        need = 2 * max(-lo, hi, 1) * k + 8
        FWo = 384 if need <= 384 else 512
    sheet = Image.new("RGBA", (FWo * n, FH), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s = f.resize((max(1, round(fw * k)), max(1, round(fh * k))), Image.LANCZOS)
        # đặt sao cho tâm ngang và chân của khung đầu rơi đúng chỗ, mọi khung dùng chung phép dịch
        ox = round(FWo / 2 - cx0 * k)
        oy = round(FOOT_Y - b0[3] * k)
        cell = Image.new("RGBA", (FWo, FH), (0, 0, 0, 0))
        cell.alpha_composite(s, (ox, oy)) if (ox >= 0 and oy >= 0) else cell.paste(s, (ox, oy), s)
        sheet.alpha_composite(cell, (i * FWo, 0))
    return sheet, n, FWo

def main():
    if len(sys.argv) < 3: sys.exit(__doc__)
    src, uid = sys.argv[1:3]
    ov = {a.split('=')[0]: int(a.split('=')[1]) for a in sys.argv[3:]}
    out = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "anims", uid)
    os.makedirs(out, exist_ok=True)
    mp = os.path.join(out, "frames.json")
    import json
    meta = json.load(open(mp)) if os.path.exists(mp) else {}
    for n in NAMES:
        p = os.path.join(src, n + ".png")
        if os.path.exists(p):
            sheet, k, fwo = process(p, ov.get(n, 0))
            if fwo != FW: meta[n] = {"frames": k}
            else: meta.pop(n, None)
            sheet.save(os.path.join(out, n + ".webp"), quality=90, method=6)
            old = os.path.join(out, n + ".png")
            if os.path.exists(old): os.remove(old)
            print(uid, n, k, "khung")
    if meta: json.dump(meta, open(mp, "w"))
    elif os.path.exists(mp): os.remove(mp)

main()
