"""Draws the Borówka app icon sources (see lib/ui/mascot.dart for the same shapes).

Usage: python3 tool/gen_icon.py  (needs Pillow), then: dart run flutter_launcher_icons
Writes assets/icon/icon.png (opaque, full bleed) and assets/icon/icon_foreground.png (transparent, adaptive icon).
Also assets/icon/splash_mascot.png (transparent, no white halo) and its 512 px copy for the Android splash.
"""
from PIL import Image, ImageDraw

SIZE = 1024
SS = 3  # supersampling factor
SCALE = 5.2  # art units (viewBox 120x124) to pixels
BG = (0xF7, 0xF1, 0xEC)
WHITE, OUTLINE, BODY, FACE, CHEEK = "#FFFFFF", "#48324F", "#8F77A8", "#2E1E33", "#E6A5A0"
LIMBS = [((18, 66), (3, 49)), ((102, 66), (117, 75)), ((43, 98), (43, 115)), ((77, 98), (77, 115))]


def draw_mascot(img, halo=True):
    d = ImageDraw.Draw(img)
    k = SCALE * SS
    ox = SIZE * SS / 2 - 60 * k
    oy = SIZE * SS / 2 - 62 * k

    def p(x, y):
        return (ox + x * k, oy + y * k)

    def line(pts, w, color):
        pts = [p(*q) for q in pts]
        r = w * k / 2
        d.line(pts, fill=color, width=round(w * k), joint="curve")
        for x, y in pts:
            d.ellipse((x - r, y - r, x + r, y + r), fill=color)

    def circle(cx, cy, r, color):
        (x, y), rr = p(cx, cy), r * k
        d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=color)

    def quad(a, c, b, n=24):
        return [((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * c[0] + t * t * b[0],
                 (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * c[1] + t * t * b[1]) for t in [i / n for i in range(n + 1)]]

    if halo:
        for a, b in LIMBS:
            line([a, b], 15, WHITE)
        circle(60, 60, 50, WHITE)
    for a, b in LIMBS:
        line([a, b], 6, OUTLINE)
    circle(60, 60, 45, OUTLINE)
    circle(60, 60, 41, BODY)
    d.polygon([p(*q) for q in [(45, 21), (48, 9), (60, 17), (72, 9), (75, 21), (60, 27)]], fill=OUTLINE)
    line(quad((38, 58), (45, 49), (52, 58)), 4, FACE)
    line(quad((68, 56), (75, 48), (82, 56)), 4, FACE)
    for cx in (32, 88):
        (x, y) = p(cx, 72)
        d.ellipse((x - 6 * k, y - 4 * k, x + 6 * k, y + 4 * k), fill=CHEEK)
    d.polygon([p(*q) for q in quad((45, 71), (60, 93), (75, 71))], fill=FACE)


def render(bg):
    img = Image.new("RGBA", (SIZE * SS, SIZE * SS), bg)
    draw_mascot(img)
    return img.resize((SIZE, SIZE), Image.LANCZOS)


render(BG + (255,)).convert("RGB").save("assets/icon/icon.png")
render((0, 0, 0, 0)).save("assets/icon/icon_foreground.png")

splash = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
draw_mascot(splash, halo=False)
splash = splash.resize((SIZE, SIZE), Image.LANCZOS)
splash.save("assets/icon/splash_mascot.png")
splash.resize((512, 512), Image.LANCZOS).save("android/app/src/main/res/drawable-nodpi/splash_mascot.png")
