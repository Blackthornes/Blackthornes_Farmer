"""Draw the eye on each Zone Board and Grind to 60 row that turns a mob's
kill heat on and off (UI/ZoneBoard.lua), white on clear so the game tints
it. One file a state (2026-12-21):

- Media/Frame/EyeOn.tga: on. A filled eye with its pupil cut clear and a
  dot in it, tinted gold. Drawn a little smaller than the outline, so the
  solid eye weighs about the same.
- Media/Frame/EyeOff.tga: off. An outline eye with a dot, tinted grey.
- Media/Frame/EyeEmpty.tga: no spot kept yet. The outline with no dot,
  grey and dim.
- Media/Frame/EyeOnSmall.tga, EyeOffSmall.tga, EyeEmptySmall.tga: the
  same three drawn for an eye 16 across or less (every row's eye): the
  outline a little thicker, and the clear ring round the gold eye's pupil
  wider, so it doesn't close up and read as a coin. The outline stops short
  of the family's stroke: at three squares it closes round the dot, and on
  and off look alike. Each has a faint dark edge just outside the
  eye, so it still reads on a See-Through panel over bright ground; the
  edge stays out of the eye's holes, which are truly clear.
- Media/Frame/Eye.tga: the one eye from before, an almond outline with a
  round middle, gold when on and grey when off. Kept as it was for a
  client not restarted since the three above came.

    python tools/make_eye_art.py

The three states are drawn on a grid of 24 squares across the file, as the
gem marks are (tools/make_gem_marks.py): each lid is an arc, so the two
corners stay pointed and it can't pass for a coin. Our own drawing,
uncompressed 32-bit TGA, 64 x 64, first row at the top (Eye.tga: 32 x 32,
as before). Rerun it rather than editing a TGA.
"""

import math
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Media", "Frame")

SIZE = 64
GRID = 24.0
SAMPLES = 4          # per side, so 16 samples a pixel


def tga_bytes(width, height, rows):
    """An uncompressed 32-bit TGA, top row first. rows: lists of alphas."""
    header = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                    width & 255, width >> 8, height & 255, height >> 8, 32, 0x28])
    body = bytearray()
    for row in rows:
        for alpha in row:
            body += bytes([255, 255, 255, alpha])
    return header + bytes(body)


def render(cover):
    rows = []
    for py in range(SIZE):
        row = []
        for px in range(SIZE):
            hits = 0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    u = (px + (sx + 0.5) / SAMPLES) * GRID / SIZE
                    v = (py + (sy + 0.5) / SAMPLES) * GRID / SIZE
                    if cover(u, v):
                        hits += 1
            row.append(round(255 * hits / (SAMPLES * SAMPLES)))
        rows.append(row)
    return rows


def disc(u, v, cx, cy, r):
    return math.hypot(u - cx, v - cy) <= r


def almond(u, v, x0, x1, sag, cy=12.0):
    """Inside an eye from x0 to x1, `sag` from the middle line to each lid:
    where two discs of the same size overlap."""
    half = (x1 - x0) / 2
    radius = (half * half + sag * sag) / (2 * sag)
    cx, off = (x0 + x1) / 2, radius - sag
    return disc(u, v, cx, cy + off, radius) and disc(u, v, cx, cy - off, radius)


def outline(u, v):
    return almond(u, v, 1.5, 22.5, 7.6) and not almond(u, v, 4.6, 19.4, 5.15)


def eye_on(u, v):
    if disc(u, v, 12, 12, 2.8):
        return True
    return almond(u, v, 2.0, 22.0, 7.25) and not disc(u, v, 12, 12, 4.6)


def eye_off(u, v):
    return disc(u, v, 12, 12, 3.0) or outline(u, v)


EYES = {"EyeOn": eye_on, "EyeOff": eye_off, "EyeEmpty": outline}


# The small eyes: a thicker lid, a wider clear ring round the pupil.
def outline_small(u, v):
    return almond(u, v, 1.5, 22.5, 7.6) and not almond(u, v, 5.0, 19.0, 4.95)


def eye_on_small(u, v):
    if disc(u, v, 12, 12, 3.0):
        return True
    return almond(u, v, 2.0, 22.0, 7.25) and not disc(u, v, 12, 12, 5.2)


def eye_off_small(u, v):
    return disc(u, v, 12, 12, 3.0) or outline_small(u, v)


# The faint dark edge: just outside the eye's outer shape, darkest next to
# it. Never inside the eye, so its holes stay clear.
EDGE = ((0.75, 0.5), (1.5, 0.25))


def edge_of(x0, x1, sag, strength=1.0):
    def cover(u, v):
        if almond(u, v, x0, x1, sag):
            return 0.0
        for grow, alpha in EDGE:
            if almond(u, v, x0 - grow, x1 + grow, sag + grow):
                return alpha * strength
        return 0.0
    return cover


SMALL = {
    "EyeOnSmall": (eye_on_small, edge_of(2.0, 22.0, 7.25)),
    "EyeOffSmall": (eye_off_small, edge_of(1.5, 22.5, 7.6)),
    # Fainter: this one is dim, and the same edge made a second ring of it.
    "EyeEmptySmall": (outline_small, edge_of(1.5, 22.5, 7.6, 0.6)),
}


def render_edged(cover, edge):
    """White where the eye is, black where its edge is, each with its own
    alpha: the game's tint turns the white gold or grey and leaves the
    black edge dark."""
    header = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                    SIZE & 255, SIZE >> 8, SIZE & 255, SIZE >> 8, 32, 0x28])
    body = bytearray()
    for py in range(SIZE):
        for px in range(SIZE):
            ink = dark = 0.0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    u = (px + (sx + 0.5) / SAMPLES) * GRID / SIZE
                    v = (py + (sy + 0.5) / SAMPLES) * GRID / SIZE
                    if cover(u, v):
                        ink += 1
                    else:
                        dark += edge(u, v)
            n = SAMPLES * SAMPLES
            ink, dark = ink / n, dark / n
            alpha = ink + dark
            white = round(255 * ink / alpha) if alpha > 0 else 255
            body += bytes([white, white, white, round(255 * min(1.0, alpha))])
    return header + bytes(body)


# The eye from before, drawn exactly as it was: -1 to 1 both ways.
OLD_SIZE = 32
OLD_HALF_HEIGHT = 0.58
OLD_STROKE = 0.13
OLD_PUPIL = 0.27


def old_lit(x, y):
    if math.hypot(x, y) <= OLD_PUPIL:
        return True
    edge = 0.92
    if abs(x) > edge + OLD_STROKE:
        return False
    u = max(-edge, min(edge, x)) / edge
    h = OLD_HALF_HEIGHT * (1 - u * u)
    slope = OLD_HALF_HEIGHT * 2 * abs(u) / edge
    distance = abs(abs(y) - h) / math.sqrt(1 + slope * slope)
    if abs(x) > edge:
        distance = math.hypot(abs(x) - edge, y)
    return distance <= OLD_STROKE


def old_eye():
    pixels = []
    for row in range(OLD_SIZE):
        for col in range(OLD_SIZE):
            hits = 0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    x = (col + (sx + 0.5) / SAMPLES) / OLD_SIZE * 2 - 1
                    y = (row + (sy + 0.5) / SAMPLES) / OLD_SIZE * 2 - 1
                    if old_lit(x * 1.08, y * 1.08):
                        hits += 1
            alpha = int(round(255 * hits / (SAMPLES * SAMPLES)))
            pixels.append(struct.pack("<BBBB", 255, 255, 255, alpha))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, OLD_SIZE, OLD_SIZE, 32, 8)
    return header + b"".join(pixels)


def main(argv):
    os.makedirs(OUT, exist_ok=True)
    for name, cover in sorted(EYES.items()):
        with open(os.path.join(OUT, name + ".tga"), "wb") as handle:
            handle.write(tga_bytes(SIZE, SIZE, render(cover)))
    for name, (cover, edge) in sorted(SMALL.items()):
        with open(os.path.join(OUT, name + ".tga"), "wb") as handle:
            handle.write(render_edged(cover, edge))
    with open(os.path.join(OUT, "Eye.tga"), "wb") as handle:
        handle.write(old_eye())
    print("wrote %d eyes to Media/Frame/" % (len(EYES) + len(SMALL) + 1))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
