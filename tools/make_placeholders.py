#!/usr/bin/env python3
"""Sinh hình đặt chỗ cho quân vô diện (PNG, nền trong suốt), không cần thư viện ngoài.

Dùng: python3 tools/make_placeholders.py
Kết quả: assets/placeholder/ally.png và assets/placeholder/enemy.png
"""
import os
import struct
import zlib

W, H = 128, 256
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "placeholder")


def in_shape(x, y, grow=0):
    """Hình người: đầu tròn trống trơn, thân chữ nhật, hai chân."""
    # đầu
    if (x - 64) ** 2 + (y - 62) ** 2 <= (34 + grow) ** 2:
        return True
    # thân
    if 34 - grow <= x <= 94 + grow and 104 - grow <= y <= 190 + grow:
        return True
    # hai chân
    if 38 - grow <= x <= 60 + grow and 190 <= y <= 244 + grow:
        return True
    if 68 - grow <= x <= 90 + grow and 190 <= y <= 244 + grow:
        return True
    return False


def render(fill):
    rows = []
    t = 5  # độ dày nét viền
    for y in range(H):
        row = bytearray([0])  # filter type 0
        for x in range(W):
            if in_shape(x, y):
                inner = all(in_shape(x + dx, y + dy) for dx, dy in
                            ((t, 0), (-t, 0), (0, t), (0, -t)))
                row += bytes((0, 0, 0, 255)) if not inner else bytes(fill + (255,))
            else:
                row += bytes((0, 0, 0, 0))
        rows.append(bytes(row))
    return b"".join(rows)


def chunk(tag, data):
    body = tag + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def write_png(path, fill):
    raw = render(fill)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write_png(os.path.join(OUT, "ally.png"), (245, 245, 245))
    write_png(os.path.join(OUT, "enemy.png"), (150, 150, 150))
    print("Đã tạo ally.png và enemy.png trong", os.path.normpath(OUT))
