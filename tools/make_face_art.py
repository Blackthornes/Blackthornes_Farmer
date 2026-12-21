"""Draw Media/Frame/PortraitLid.tga, the lid over a mob face (UI/MobFaces.lua).

    python tools/make_face_art.py

The game can't clip a 3D model round, so a face's model is a square. The lid
is the round portrait (Portrait.tga) again, ring and all, with a round hole
in its middle, drawn over the model: only a round picture shows, framed by
the dark well, its faint gold rim and the ring. The model's corners reach
under the ring, so the ring must be on the lid too. HOLE must match MobFaces.HOLE / MobFaces.SIZE * 128.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_frame_art as art  # noqa: E402

# The hole's radius on the 128 texel portrait: 11 of the face's 32.
HOLE = 44.0
# A faint dim bronze lip round the hole, so the picture has a clean edge.
LINE = 1.5


def portrait_shade():
    """Portrait.tga's own shade, taken from make_frame_art without writing it."""
    taken = {}
    render = art.render
    art.render = lambda name, width, height, shade: taken.setdefault("shade", shade)
    try:
        art.portrait()
    finally:
        art.render = render
    return taken["shade"]


def lid():
    c = 64.0
    portrait = portrait_shade()

    def shade(x, y):
        r = math.hypot(x - c, y - c)
        if r < HOLE:
            return None
        if r > 52.5:
            return portrait(x, y)
        # The well, as Portrait.tga paints it.
        dx, dy = x - c, y - c
        t = math.hypot(dx, dy + 14) / 66.0
        fill = art.ramp([(0, art.hexrgb("#2b3242")), (0.7, art.hexrgb("#0c0f15")),
                         (1, art.hexrgb("#06070a"))], t)
        rim = max(0.0, (r - 40) / 12.5)
        color = art.mix(fill, art.METAL, rim * rim * 0.28)
        if r < HOLE + LINE:
            color = art.mix(color, art.METAL_LO, 0.5)
        return color + (1.0,)

    art.render("PortraitLid", 128, 128, shade)


if __name__ == "__main__":
    lid()
