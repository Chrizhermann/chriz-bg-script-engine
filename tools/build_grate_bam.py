"""Draw Ulcaster's iron grate and pack its one raw, indexed BAM V1 frame."""
import argparse
import random
import struct
from pathlib import Path

TARGET = Path(__file__).resolve().parents[1] / 'bgse/assets/bgsegrt.bam'
SIZE = 96
# Chroma key, reserved shadow, then two ramps from pitted iron to worn edges.
COLORS = (0x00FF00, 0x000000,
          0x141316, 0x232024, 0x313034, 0x474548, 0x5F5D5A, 0x827D73, 0xA79F8D, 0xCBC3AB,
          0x1F1515, 0x33201C, 0x4B2D21, 0x67402A, 0x855437, 0xA27248, 0xBE9264, 0xD1AD82)


def draw() -> bytes:
    pixels = bytearray(SIZE * SIZE)
    rng = random.Random(3901)

    def iron(x, y, light, rust=False):
        # Patches of oxide with smaller chips along the bevels.
        mottled = (x // 3 * 17 + y // 5 * 13 + (x // 5) * (y // 4)) % 11 < 3
        shade = max(0, min(7, light + int(rng.random() * 3) - 1))
        pixels[y * SIZE + x] = (10 if rust or mottled else 2) + shade

    # Nine pointed pickets under a shallow arch. Both passages use the same
    # foot anchor, independent of the width of the gap between their walls.
    bars = range(8, 89, 10)
    for x in bars:
        top = 2 + (x - 48) ** 2 // 95
        for y in range(top, 93):
            for dx, light in enumerate((0, 5, 3, 2, 0), -2):
                if y + 3 * abs(dx) < 93:
                    shadow = y < top + 4 or 28 <= y <= 31 or 70 <= y <= 73
                    iron(x + dx, y, light - 2 * shadow, y > 83)

    # Riveted straps, lit from above and left.
    for y in (24, 66):
        for dy, light in enumerate((0, 5, 3, 3, 2, 1, 0), -3):
            for x in range(4, 93):
                iron(x, y + dy, light, abs(dy) == 2)
        for x in bars:
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    radius = dx * dx + dy * dy
                    if radius <= 5:
                        iron(x + dx, y + dy, 5 - 2 * (dx + dy) - radius, True)

    # A small lozenge escutcheon with a recessed keyhole.
    for dy in range(-10, 11):
        for dx in range(-7, 8):
            radius = 4 * abs(dx) + 3 * abs(dy)
            if radius <= 30:
                light = 4 if radius < 21 else 1
                if 21 <= radius <= 26 and dx + dy < 0:
                    light = 7
                if dx * dx + (dy + 2) ** 2 <= 4 or (abs(dx) <= 1 and 0 < dy <= 4):
                    pixels[(66 + dy) * SIZE + 48 + dx] = 2
                else:
                    iron(48 + dx, 66 + dy, light, True)
    return bytes(pixels)


def build() -> bytes:
    palette = b''.join(struct.pack('<I', rgb) for rgb in COLORS).ljust(256 * 4, b'\0')
    lookup = 0x28 + len(palette)
    header = struct.pack('<8sHBBIII', b'BAM V1  ', 1, 1, 0, 0x18, 0x28, lookup)
    frame = struct.pack('<HHhhI', SIZE, SIZE, 48, 92, 0x80000000 | (lookup + 2))
    cycle = struct.pack('<HH', 1, 0)
    return header + frame + cycle + palette + struct.pack('<H', 0) + draw()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='fail if the packed grate is stale')
    if parser.parse_args().check:
        if not TARGET.is_file() or TARGET.read_bytes() != build():
            raise SystemExit('Stale grate. Run python -I tools/build_grate_bam.py')
    else:
        TARGET.parent.mkdir(exist_ok=True)
        TARGET.write_bytes(build())
