"""Xoá nền xám (có hoa văn) của sheet hoạt ảnh và dấu sao watermark.
Cách dùng: python3 tools/remove_bg_gray.py <ảnh vào> <ảnh ra.png> [độ lệch màu, mặc định 48; nền có khói xám dùng 80]
Nền được ước lượng từ mép ảnh, rồi loan từ mép vào. Dấu sao trắng nằm riêng bị xoá;
phần dính vào nhân vật thì giữ nguyên. Ảnh ra có nền trắng (alpha=0) để clean_sheets.py xử lý tiếp."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

TOL = 48
def main():
    global TOL
    if len(sys.argv) > 3: TOL = int(sys.argv[3])
    src, dst = sys.argv[1:3]
    a = np.array(Image.open(src).convert("RGB")).astype(int)
    e = np.concatenate([a[:12].reshape(-1, 3), a[-12:].reshape(-1, 3), a[:, :12].reshape(-1, 3), a[:, -12:].reshape(-1, 3)])
    bgc = np.median(e, 0)
    sat = a.max(-1) - a.min(-1)
    cand = (np.abs(a - bgc).max(-1) < TOL) & (sat < 34)
    lab, n = ndimage.label(cand)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    bg = ndimage.binary_closing(bg, iterations=1) | bg
    fg = ~bg
    # quầng sáng mờ quanh nhân vật: bào 1 điểm ảnh
    fg = ndimage.binary_erosion(fg, iterations=1) | (fg & ~ndimage.binary_dilation(bg, iterations=1))
    lab, n = ndimage.label(ndimage.binary_dilation(fg, iterations=2))
    rgb = a
    for i in range(1, n + 1):
        s = (lab == i) & fg
        ar = s.sum()
        if ar == 0: continue
        bright = rgb[s].min(-1).mean()
        gray = (sat[s].mean() < 60)
        # mảnh nhỏ rời: dấu sao (sáng) hoặc vệt bẩn xám
        if gray and ((ar < 4500 and bright > 215) or (ar < 1500 and 70 < rgb[s].max(-1).mean() < 190)):
            fg &= ~s
    out = np.dstack([np.where(fg[..., None], a, 255), np.where(fg, 255, 0)]).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(dst)

main()
