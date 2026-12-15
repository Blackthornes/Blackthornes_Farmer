"""Draw the pieces the kill heat map's wash is made of (UI/Heat.lua),
white so the game tints them, and the Zone Board's soft dot:

- Media/Frame/HeatCorner.tga: a quarter disc. The cell's corner is the
  piece's top left; the disc is centred on its bottom right, so the piece
  is filled except the round-off at the top left.
- Media/Frame/HeatFillet.tga: the opposite, for where the shape turns in:
  filled only in the top left, outside the same quarter circle.
- Media/Frame/HeatSoft.tga: full at the top left corner, fading evenly to
  nothing one piece away, round. Where two fading sides of a wash step
  meet, it joins their fades with no seam.

- Media/Frame/HeatDot.tga (64 x 64): a soft round dot, brightest at the
  middle and fading smoothly to nothing at the edge. The Zone Board's kill
  dots and glow use it (UI/ZoneBoard.lua).

The corner and fillet add up to a full square, so a corner and its fillet never leave a
gap. The edges are smoothed (each pixel is sampled 8 x 8 times), and the
right and bottom edges of the corner are solid so it meets the flat pieces
beside it with no seam.

    python tools/make_heat_art.py

Uncompressed 32-bit TGA, 32 x 32 unless said, rows bottom up. Rerun it rather than
editing the TGA.
"""

import math
import os
import struct

SIZE = 32
SAMPLES = 8

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Media", "Frame")


def soft(col, row):
    """How strong pixel (col, row) is, fading from the top left corner."""
    total = 0.0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            x = (col + (sx + 0.5) / SAMPLES) / SIZE
            y = (row + (sy + 0.5) / SAMPLES) / SIZE
            total += max(0.0, 1 - (x * x + y * y) ** 0.5)
    return total / (SAMPLES * SAMPLES)


def cover(col, row):
    """How much of pixel (col, row) is inside the disc round the bottom right."""
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            x = (col + (sx + 0.5) / SAMPLES) / SIZE
            y = (row + (sy + 0.5) / SAMPLES) / SIZE
            if (1 - x) ** 2 + (1 - y) ** 2 <= 1:
                inside += 1
    return inside / (SAMPLES * SAMPLES)


def write(name, alpha_of, sample=None):
    sample = sample or cover
    pixels = []
    # Rows bottom up, as a plain TGA declares (like the other art tools).
    for row in reversed(range(SIZE)):
        for col in range(SIZE):
            alpha = int(round(255 * alpha_of(sample(col, row))))
            pixels.append(struct.pack("<BBBB", 255, 255, 255, alpha))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8)
    path = os.path.join(OUT, name)
    os.makedirs(OUT, exist_ok=True)
    with open(path, "wb") as handle:
        handle.write(header)
        handle.write(b"".join(pixels))
    print("wrote", path)


def dot():
    """The Zone Board's soft dot, 64 x 64, as it has always been drawn."""
    size = 64
    pixels = []
    for row in range(size):
        for col in range(size):
            x = (col + 0.5) / size * 2 - 1
            y = (row + 0.5) / size * 2 - 1
            r = math.hypot(x, y)
            light = 0.0 if r >= 1 else (1 - r * r) ** 2.2
            pixels.append(struct.pack("<BBBB", 255, 255, 255, int(round(255 * light))))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8)
    path = os.path.join(OUT, "HeatDot.tga")
    with open(path, "wb") as handle:
        handle.write(header)
        handle.write(b"".join(pixels))
    print("wrote", path)


def main():
    dot()
    write("HeatCorner.tga", lambda inside: inside)
    write("HeatFillet.tga", lambda inside: 1 - inside)
    write("HeatSoft.tga", lambda strength: strength, soft)


if __name__ == "__main__":
    main()
