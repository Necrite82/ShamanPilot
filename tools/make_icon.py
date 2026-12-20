"""Draw ShamanPilot/Media/ShamanPilot.tga (128) and docs/logo.png (400): a golden totem in the ring of the Pilot addons."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
N = 1024
C = N / 2
GOLD = ((70, 34, 6), (214, 140, 36), (255, 232, 150))
TEAL = ((2, 60, 62), (20, 178, 160), (190, 255, 240))
WOOD = ((52, 22, 4), (236, 136, 14), (255, 226, 120))
NAVY = ((2, 5, 22), (8, 18, 58), (26, 46, 110))


def mask(paint):
    image = Image.new("L", (N, N), 0)
    paint(ImageDraw.Draw(image))
    return image


def relief(canvas, shape, colors, bevel, strength=3.0):
    """lay a shape on the picture as if it was cast: light from the top left, rounded edges"""
    solid = np.asarray(shape, float) / 255
    height = np.asarray(shape.filter(ImageFilter.GaussianBlur(bevel)), float) / 255 * solid
    gy, gx = np.gradient(height * bevel * strength)
    light = np.clip(.5 - (gx * .6 + gy * .8) * .55, 0, 1)
    low, mid, high = (np.array(c, float) for c in colors)
    t = light[..., None]
    rgb = np.where(t < .5, low + (mid - low) * t * 2, mid + (high - mid) * (t - .5) * 2)
    layer = Image.fromarray(np.dstack([rgb, solid * 255]).clip(0, 255).astype("uint8"), "RGBA")
    shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    shadow.putalpha(shape.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(6)).point(lambda v: int(v * .75)))
    canvas.alpha_composite(shadow)
    canvas.alpha_composite(layer)


def disc(draw, r, fill):
    draw.ellipse((C - r, C - r, C + r, C + r), fill=fill)


def mirror(points):
    return [(N - x, y) for x, y in points]


def main():
    canvas = Image.new("RGBA", (N, N), (0, 0, 0, 0))

    def spikes(d):
        d.polygon([(40, C), (170, C - 20), (170, C + 20)], fill=255)
        d.polygon([(N - 40, C), (N - 170, C - 20), (N - 170, C + 20)], fill=255)
        for s in (-1, 1):
            d.polygon([(C, C + s * 488), (C - 52, C + s * 400), (C, C + s * 320), (C + 52, C + s * 400)], fill=255)

    relief(canvas, mask(lambda d: disc(d, 372, 255)), NAVY, 60)
    relief(canvas, mask(lambda d: (disc(d, 418, 255), disc(d, 352, 0))), GOLD, 16)
    relief(canvas, mask(spikes), GOLD, 11)
    for s in (-1, 1):
        relief(canvas, mask(lambda d: d.polygon([(C, C + s * 462), (C - 30, C + s * 402), (C, C + s * 344), (C + 30, C + s * 402)], fill=255)), TEAL, 12)

    def wings(d):
        left = [(430, 330), (236, 262), (262, 322), (218, 330), (256, 378), (226, 400), (290, 430), (430, 432)]
        d.polygon(left, fill=255)
        d.polygon(mirror(left), fill=255)

    def body(d):
        d.polygon([(398, 250), (430, 198), (594, 198), (626, 250)], fill=255)
        d.rounded_rectangle((398, 244, 626, 486), 34, fill=255)
        d.rounded_rectangle((412, 504, 612, 694), 34, fill=255)
        d.rounded_rectangle((372, 712, 652, 786), 26, fill=255)

    def carving(d):
        for side in (lambda p: p, mirror):
            d.polygon(side([(432, 300), (496, 326), (490, 356), (446, 350)]), fill=255)
            d.polygon(side([(444, 556), (498, 574), (492, 600), (456, 596)]), fill=255)
        d.polygon([(C, 340), (C - 24, 400), (C + 24, 400)], fill=255)
        d.rounded_rectangle((436, 424, 588, 452), 12, fill=255)
        d.rounded_rectangle((452, 634, 572, 660), 12, fill=255)

    relief(canvas, mask(wings), GOLD, 14)
    relief(canvas, mask(body), WOOD, 24)
    relief(canvas, mask(carving), TEAL, 8)
    out = canvas.resize((400, 400), Image.LANCZOS)
    (ROOT / "docs").mkdir(exist_ok=True)
    out.save(ROOT / "docs" / "logo.png")
    media = ROOT / "ShamanPilot" / "Media"
    media.mkdir(exist_ok=True)
    canvas.resize((128, 128), Image.LANCZOS).save(media / "ShamanPilot.tga")


if __name__ == "__main__":
    main()
