"""Build the neutral preview room. No external packages or runtime drawing loop."""
import math
from pathlib import Path
import struct
import zlib

WIDTH, HEIGHT = 768, 1440
TARGET = Path(__file__).resolve().parents[1] / "42/media/ui/SaveManager/PreviewRoom.png"


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def build():
    rows = bytearray()
    seam, horizon = 0.72, 0.49
    # A restrained room at the avatar's shallow downward camera angle. Floor
    # seams converge behind the character; keep the wall free of visual clutter.
    cross_lines = [seam, 0.758, 0.812, 0.889, 0.997]
    for py in range(HEIGHT):
        rows.append(0)
        y = py / (HEIGHT - 1)
        for px in range(WIDTH):
            x = px / (WIDTH - 1)
            glow = math.exp(-((x - 0.5) / 0.57) ** 2 - ((y - 0.35) / 0.65) ** 2)
            if y < seam:
                value = 170 + 59 * glow
                rgb = [value * 0.93, value * 0.99, value]
                if seam - y < 0.003:
                    rgb = [v * 0.79 for v in rgb]
            else:
                value = 171 + 28 * glow - 14 * (y - seam)
                # The result is tinted by the native avatar's 0.4 multiplier.
                rgb = [value * 0.98, value, value * 0.97]
                line = any(abs(y - sy) < 0.0008 for sy in cross_lines)
                for bottom_x in [-1.0, -0.4, 0.2, 0.8, 1.4, 2.0]:
                    projected = 0.5 + (bottom_x - 0.5) * (y - horizon) / (1 - horizon)
                    line = line or abs(x - projected) < 0.0011
                if line:
                    rgb = [v * 0.88 for v in rgb]
                shadow = 0.26 * math.exp(-((x - 0.5) / 0.20) ** 2 - ((y - 0.902) / 0.024) ** 2)
                rgb = [v * (1 - shadow) for v in rgb]
            rows.extend(max(0, min(255, round(v))) for v in rgb)
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", WIDTH, HEIGHT, 8, 2, 0, 0, 0))
                       + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))
    print(TARGET)


if __name__ == "__main__":
    build()
