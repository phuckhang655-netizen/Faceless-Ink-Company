#!/usr/bin/env python3
"""Ghép các khung hình rời (hoặc file GIF) thành sprite sheet ngang cho game.
Cách dùng:
  python3 tools/make_sheet.py <thư mục khung hoặc file .gif> <id quân> <tên hoạt ảnh>
Ví dụ: python3 tools/make_sheet.py frames/luat_su_walk luat_su walk
Khung được xếp theo tên file, thu về vừa khung 256x512 (giữ tỉ lệ, chân sát đáy, căn giữa), nền trong suốt.
Kết quả: assets/art/anims/<id quân>/<tên>.png"""
import sys, os, glob
from PIL import Image

FW, FH = 256, 512
ANIMS = ["idle", "walk", "attack", "ultimate", "hit", "death"]

def load_frames(src):
    if os.path.isdir(src):
        files = sorted(glob.glob(os.path.join(src, "*.png")) + glob.glob(os.path.join(src, "*.webp")))
        return [Image.open(f).convert("RGBA") for f in files]
    im = Image.open(src)
    out = []
    try:
        while True:
            out.append(im.convert("RGBA")); im.seek(im.tell() + 1)
    except EOFError:
        pass
    return out

def fit(im):
    bbox = im.getbbox()
    if bbox: im = im.crop(bbox)
    k = min(FW * 0.96 / im.width, FH * 0.96 / im.height)
    im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
    cell = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    cell.alpha_composite(im, ((FW - im.width) // 2, FH - im.height - 4))
    return cell

def main():
    if len(sys.argv) != 4 or sys.argv[3] not in ANIMS:
        sys.exit(__doc__ + "\nTên hoạt ảnh hợp lệ: " + ", ".join(ANIMS))
    src, uid, name = sys.argv[1:]
    frames = load_frames(src)
    if not frames: sys.exit("Không tìm thấy khung hình nào")
    # Lưu ý: mỗi khung được cắt và căn riêng nên người vẽ cần giữ nhân vật cùng cỡ giữa các khung;
    # nếu cần giữ đúng vị trí giữa các khung, hãy xuất khung cùng kích thước canvas và dùng --keep
    sheet = Image.new("RGBA", (FW * len(frames), FH), (0, 0, 0, 0))
    for i, f in enumerate(frames): sheet.alpha_composite(fit(f), (i * FW, 0))
    out_dir = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "anims", uid)
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, name + ".png")
    sheet.save(path, optimize=True)
    print("Đã tạo", path, "gồm", len(frames), "khung")

main()
