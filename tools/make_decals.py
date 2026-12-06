#!/usr/bin/env python3
"""make_decals.py - draws the fighters' decal sheet (assets/decals.png, 2048 x 2048, transparent):
squadron insignia, the fleet roundel, side-number digits, ship codes, squadron bands and the small stencils.
Everything is drawn at twice the size and scaled down, so the edges are smooth. The cell layout is mirrored in
scripts/fighter_build.gd (CELLS)."""
import math
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

S = 2                      # supersampling
SIZE = 2048 * S
img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

FONT_NARROW = "/usr/share/fonts/truetype/liberation/LiberationSansNarrow-Bold.ttf"
FONT_BLACK = "/usr/share/fonts/truetype/google-fonts/ofl/archivoblack/ArchivoBlack-Regular.ttf"

NAVY = (20, 33, 61, 255)
BLUE = (31, 78, 140, 255)
AMBER = (242, 167, 27, 255)
WHITE = (240, 242, 245, 255)
INK = (18, 18, 22, 255)
RED = (198, 40, 40, 255)
STEEL = (154, 163, 173, 255)
CHAR = (38, 38, 42, 255)
TEAL = (15, 76, 92, 255)
YEL = (255, 204, 51, 255)


def font(path, px):
    return ImageFont.truetype(path, int(px))


def box(x0, y0, x1, y1):
    """a cell in final pixels -> supersampled"""
    return (x0 * S, y0 * S, x1 * S, y1 * S)


def text_c(cx, cy, s, f, fill, stroke=0, stroke_fill=INK):
    d.text((cx, cy), s, font=f, fill=fill, anchor="mm", stroke_width=stroke, stroke_fill=stroke_fill)


def text_arc(cx, cy, r, s, f, fill, start_deg, end_deg, stroke=0, stroke_fill=INK):
    """letters spaced along an arc (angles in degrees, 0 = right, counter-clockwise, y up)"""
    n = len(s)
    for i, ch in enumerate(s):
        t = (i + 0.5) / n
        a = math.radians(start_deg + (end_deg - start_deg) * t)
        x = cx + r * math.cos(a)
        y = cy - r * math.sin(a)
        rot = math.degrees(a) - 90.0
        g = Image.new("RGBA", (int(f.size * 1.6), int(f.size * 1.6)), (0, 0, 0, 0))
        gd = ImageDraw.Draw(g)
        gd.text((g.width / 2, g.height / 2), ch, font=f, fill=fill, anchor="mm", stroke_width=stroke, stroke_fill=stroke_fill)
        g = g.rotate(rot, resample=Image.BICUBIC)
        img.alpha_composite(g, (int(x - g.width / 2), int(y - g.height / 2)))


def poly(pts, fill, outline=None, width=0):
    d.polygon(pts, fill=fill)
    if outline:
        d.line(pts + [pts[0]], fill=outline, width=width, joint="curve")


# ------------------------------------------------------------------ the fleet roundel
def roundel(x0, y0, w):
    cx, cy = x0 + w / 2, y0 + w / 2
    R = w * 0.47
    d.ellipse((cx - R, cy - R, cx + R, cy + R), fill=NAVY)
    r2 = R * 0.9
    d.ellipse((cx - r2, cy - r2, cx + r2, cy + r2), fill=WHITE)
    r3 = R * 0.8
    d.ellipse((cx - r3, cy - r3, cx + r3, cy + r3), fill=BLUE)
    # the dawn: an amber arc low in the disc
    rs = R * 0.42
    d.pieslice((cx - rs, cy + R * 0.32 - rs, cx + rs, cy + R * 0.32 + rs), 180, 360, fill=AMBER)
    d.rectangle((cx - R * 0.6, cy + R * 0.3, cx + R * 0.6, cy + R * 0.36), fill=AMBER)
    # a white chevron rising out of it
    k = R
    poly([(cx, cy - k * 0.62), (cx + k * 0.5, cy + k * 0.05), (cx + k * 0.3, cy + k * 0.05), (cx, cy - k * 0.3),
          (cx - k * 0.3, cy + k * 0.05), (cx - k * 0.5, cy + k * 0.05)], WHITE)


# ------------------------------------------------------------------ VF-11 DAWN TALONS (Kestrels)
def shield_pts(x0, y0, w, h):
    pts = [(x0, y0), (x0 + w, y0)]
    for i in range(1, 21):
        t = i / 20.0
        pts.append((x0 + w - (w / 2) * (1 - math.cos(t * math.pi / 2)), y0 + h * 0.45 + h * 0.55 * math.sin(t * math.pi / 2)))
    for i in range(19, 0, -1):
        t = i / 20.0
        pts.append((x0 + (w / 2) * (1 - math.cos(t * math.pi / 2)), y0 + h * 0.45 + h * 0.55 * math.sin(t * math.pi / 2)))
    return pts


def talons(x0, y0, w):
    m = w * 0.06
    sx, sy, sw, sh = x0 + m, y0 + m, w - 2 * m, w - 2 * m
    outer = shield_pts(sx, sy, sw, sh)
    poly(outer, AMBER)
    inset = w * 0.035
    inner = shield_pts(sx + inset, sy + inset, sw - 2 * inset, sh - 2 * inset * 1.4)
    poly(inner, NAVY)
    cx = x0 + w / 2
    # the top band with the name
    d.rectangle((sx + inset, sy + inset, sx + sw - inset, sy + sh * 0.2), fill=AMBER)
    text_c(cx, sy + sh * 0.115, "DAWN TALONS", font(FONT_BLACK, w * 0.085), NAVY)
    # the rising sun and its rays
    sun_y = sy + sh * 0.66
    rs = sw * 0.26
    for i in range(9):
        a = math.radians(180 - 10 - i * 20)
        a0, a1 = a - 0.07, a + 0.07
        poly([(cx + math.cos(a0) * rs * 1.1, sun_y - math.sin(a0) * rs * 1.1),
              (cx + math.cos(a) * rs * 1.75, sun_y - math.sin(a) * rs * 1.75),
              (cx + math.cos(a1) * rs * 1.1, sun_y - math.sin(a1) * rs * 1.1)], AMBER)
    d.pieslice((cx - rs, sun_y - rs, cx + rs, sun_y + rs), 180, 360, fill=AMBER)
    d.rectangle((sx + sw * 0.16, sun_y, sx + sw * 0.84, sun_y + sh * 0.025), fill=AMBER)
    # a kestrel diving over the sun, wings swept back: white, outlined in ink
    by = sy + sh * 0.45
    u = sw * 0.5
    bird = [(cx, by + u * 0.36),                                   # the beak, pointing down
            (cx + u * 0.07, by + u * 0.2), (cx + u * 0.09, by + u * 0.05),
            (cx + u * 0.62, by - u * 0.36), (cx + u * 0.52, by - u * 0.22), (cx + u * 0.56, by - u * 0.2),
            (cx + u * 0.44, by - u * 0.1), (cx + u * 0.47, by - u * 0.07), (cx + u * 0.34, by + u * 0.0),
            (cx + u * 0.12, by - u * 0.04),
            (cx + u * 0.1, by - u * 0.3), (cx + u * 0.2, by - u * 0.5), (cx, by - u * 0.38),
            (cx - u * 0.2, by - u * 0.5), (cx - u * 0.1, by - u * 0.3),
            (cx - u * 0.12, by - u * 0.04),
            (cx - u * 0.34, by + u * 0.0), (cx - u * 0.47, by - u * 0.07), (cx - u * 0.44, by - u * 0.1),
            (cx - u * 0.56, by - u * 0.2), (cx - u * 0.52, by - u * 0.22), (cx - u * 0.62, by - u * 0.36),
            (cx - u * 0.09, by + u * 0.05), (cx - u * 0.07, by + u * 0.2)]
    poly(bird, WHITE, INK, int(w * 0.012))
    d.ellipse((cx - u * 0.035, by + u * 0.1, cx + u * 0.035, by + u * 0.17), fill=AMBER)
    # the unit
    text_c(cx, sy + sh * 0.84, "VF-11", font(FONT_BLACK, w * 0.1), WHITE)


# ------------------------------------------------------------------ VA-27 HAMMERFALL (Anvils)
def hexagon(cx, cy, r):
    return [(cx + r * math.cos(math.radians(30 + 60 * i)), cy + r * math.sin(math.radians(30 + 60 * i))) for i in range(6)]


def hammerfall(x0, y0, w):
    cx, cy = x0 + w / 2, y0 + w / 2
    R = w * 0.47
    poly(hexagon(cx, cy, R), RED)
    poly(hexagon(cx, cy, R * 0.9), CHAR)
    d.line(hexagon(cx, cy, R * 0.84) + [hexagon(cx, cy, R * 0.84)[0]], fill=STEEL, width=int(w * 0.008))
    # the anvil
    ay = cy + R * 0.1
    a = R
    anvil = [(cx - a * 0.62, ay - a * 0.1), (cx + a * 0.38, ay - a * 0.1), (cx + a * 0.62, ay - a * 0.02),
             (cx + a * 0.38, ay + a * 0.08), (cx + a * 0.2, ay + a * 0.08), (cx + a * 0.18, ay + a * 0.22),
             (cx + a * 0.34, ay + a * 0.34), (cx - a * 0.34, ay + a * 0.34), (cx - a * 0.18, ay + a * 0.22),
             (cx - a * 0.2, ay + a * 0.08), (cx - a * 0.45, ay + a * 0.08), (cx - a * 0.62, ay - a * 0.02)]
    poly(anvil, STEEL, INK, int(w * 0.012))
    d.line([(cx - a * 0.55, ay - a * 0.06), (cx + a * 0.4, ay - a * 0.06)], fill=WHITE, width=int(w * 0.008))
    # the lightning bolt striking it
    bolt = [(cx - a * 0.02, cy - R * 0.5), (cx + a * 0.2, cy - R * 0.5), (cx + a * 0.06, cy - R * 0.24),
            (cx + a * 0.2, cy - R * 0.24), (cx - a * 0.08, ay - a * 0.1), (cx + a * 0.0, cy - R * 0.12),
            (cx - a * 0.14, cy - R * 0.12)]
    poly(bolt, YEL, INK, int(w * 0.01))
    # sparks where it hits
    for i in range(7):
        ang = math.radians(200 + i * 23)
        r0, r1 = a * 0.1, a * (0.24 + 0.06 * (i % 2))
        sx0, sy0 = cx - a * 0.08, ay - a * 0.1
        d.line([(sx0 + math.cos(ang) * r0, sy0 + math.sin(ang) * r0), (sx0 + math.cos(ang) * r1, sy0 + math.sin(ang) * r1)],
               fill=WHITE, width=int(w * 0.01))
    text_arc(cx, cy, R * 0.66, "HAMMERFALL", font(FONT_BLACK, w * 0.066), WHITE, 148, 32)
    text_c(cx, cy + R * 0.64, "VA-27", font(FONT_BLACK, w * 0.08), WHITE)


# ------------------------------------------------------------------ VF-34 MERIDIAN LANCERS (the cruisers' wing)
def lancers(x0, y0, w):
    cx, cy = x0 + w / 2, y0 + w / 2
    R = w * 0.47
    d.ellipse((cx - R, cy - R, cx + R, cy + R), fill=WHITE)
    r2 = R * 0.92
    d.ellipse((cx - r2, cy - r2, cx + r2, cy + r2), fill=TEAL)
    # a crescent
    rc = R * 0.42
    d.ellipse((cx - rc - R * 0.05, cy - rc, cx + rc - R * 0.05, cy + rc), fill=WHITE)
    d.ellipse((cx - rc + R * 0.14, cy - rc - R * 0.06, cx + rc + R * 0.14, cy + rc - R * 0.06), fill=TEAL)
    # a lance across it with a red pennant
    ax, ay = cx - R * 0.5, cy + R * 0.5
    bx, by = cx + R * 0.46, cy - R * 0.46
    d.line([(ax, ay), (bx, by)], fill=INK, width=int(w * 0.05))
    d.line([(ax, ay), (bx, by)], fill=WHITE, width=int(w * 0.028))
    tip = [(bx + R * 0.1, by - R * 0.1), (bx - R * 0.02, by + R * 0.08), (bx - R * 0.08, by + R * 0.02)]
    poly(tip, WHITE, INK, int(w * 0.008))
    px, py = cx + R * 0.28, cy - R * 0.28
    poly([(px, py), (px + R * 0.36, py + R * 0.02), (px + R * 0.12, py + R * 0.14), (px + R * 0.3, py + R * 0.24), (px - R * 0.06, py + R * 0.34)], RED)
    text_arc(cx, cy, R * 0.76, "MERIDIAN LANCERS", font(FONT_BLACK, w * 0.056), WHITE, 162, 18)
    text_c(cx, cy + R * 0.72, "VF-34", font(FONT_BLACK, w * 0.075), WHITE)


# ------------------------------------------------------------------ stencils
def stencil(cx, cy, s, px, fill=WHITE, stroke_px=6):
    f = font(FONT_NARROW, px)
    text_c(cx, cy, s, f, fill, stroke=stroke_px, stroke_fill=(28, 30, 34, 255))


def band(x0, y0, x1, y1, col, pin):
    d.rectangle((x0, y0, x1, y1), fill=col)
    h = y1 - y0
    d.rectangle((x0, y0 + h * 0.08, x1, y0 + h * 0.14), fill=pin)
    d.rectangle((x0, y1 - h * 0.14, x1, y1 - h * 0.08), fill=pin)


def hazard(x0, y0, x1, y1):
    d.rectangle((x0, y0, x1, y1), fill=YEL)
    h = y1 - y0
    step = h * 1.0
    k = x0 - h
    while k < x1 + h:
        poly([(k, y1), (k + h * 0.5, y1), (k + h * 0.5 + h, y0), (k + h, y0)], INK)
        k += step
    # clip what spilled out of the cell
    d.rectangle((x0 - 2 * h, y0, x0 - 1, y1), fill=(0, 0, 0, 0))
    d.rectangle((x1 + 1, y0, x1 + 2 * h, y1), fill=(0, 0, 0, 0))


roundel(*box(0, 0, 512, 512)[:2], 512 * S)
talons(*box(512, 0, 1024, 512)[:2], 512 * S)
hammerfall(*box(1024, 0, 1536, 512)[:2], 512 * S)
lancers(*box(1536, 0, 2048, 512)[:2], 512 * S)
for i in range(10):
    x0, y0, x1, y1 = box(i * 128, 512, i * 128 + 128, 768)
    stencil((x0 + x1) / 2, (y0 + y1) / 2, str(i), 230 * S, stroke_px=7 * S)
for name, cx in (("DB", 1408), ("MR", 1664)):
    x0, y0, x1, y1 = box(cx - 128, 512, cx + 128, 768)
    stencil((x0 + x1) / 2, (y0 + y1) / 2, name, 200 * S, stroke_px=7 * S)
# the rescue arrow
x0, y0, x1, y1 = box(1792, 512, 2048, 768)
cx = (x0 + x1) / 2
w = x1 - x0
poly([(cx, y0 + w * 0.06), (cx + w * 0.3, y0 + w * 0.36), (cx + w * 0.12, y0 + w * 0.36), (cx + w * 0.12, y0 + w * 0.68),
      (cx - w * 0.12, y0 + w * 0.68), (cx - w * 0.12, y0 + w * 0.36), (cx - w * 0.3, y0 + w * 0.36)], RED, WHITE, 4 * S)
text_c(cx, y0 + w * 0.84, "RESCUE", font(FONT_NARROW, 46 * S), RED, stroke=3 * S, stroke_fill=WHITE)
# bands
band(*box(0, 768, 512, 896), AMBER, INK)
band(*box(512, 768, 1024, 896), RED, WHITE)
band(*box(1024, 768, 1536, 896), (40, 110, 120, 255), WHITE)
hazard(*box(1536, 768, 2048, 896))
# small stencils
x0, y0, x1, y1 = box(0, 896, 512, 1024)
d.rectangle((x0 + 20 * S, y0 + 22 * S, x1 - 20 * S, y1 - 22 * S), outline=INK, width=5 * S)
text_c((x0 + x1) / 2, (y0 + y1) / 2, "NO STEP", font(FONT_NARROW, 64 * S), INK)
x0, y0, x1, y1 = box(512, 896, 1024, 1024)
text_c((x0 + x1) / 2, (y0 + y1) / 2, "DANGER  -  THRUSTER", font(FONT_NARROW, 54 * S), RED, stroke=2 * S, stroke_fill=WHITE)
x0, y0, x1, y1 = box(1024, 896, 1536, 1024)
d.rounded_rectangle((x0 + 8 * S, y0 + 24 * S, x1 - 8 * S, y1 - 24 * S), radius=10 * S, fill=(26, 30, 38, 235))
text_c((x0 + x1) / 2, (y0 + y1) / 2, "LT  K. ROSS  'RAZOR'", font(FONT_NARROW, 50 * S), WHITE)
x0, y0, x1, y1 = box(1536, 896, 2048, 1024)
d.rounded_rectangle((x0 + 8 * S, y0 + 24 * S, x1 - 8 * S, y1 - 24 * S), radius=10 * S, fill=(26, 30, 38, 235))
text_c((x0 + x1) / 2, (y0 + y1) / 2, "LCDR  M. OKAFOR  'ANVIL'", font(FONT_NARROW, 46 * S), WHITE)
# a warning triangle
x0, y0, x1, y1 = box(0, 1024, 256, 1280)
w = x1 - x0
tri = [((x0 + x1) / 2, y0 + w * 0.08), (x1 - w * 0.06, y1 - w * 0.12), (x0 + w * 0.06, y1 - w * 0.12)]
poly(tri, YEL, INK, 10 * S)
text_c((x0 + x1) / 2, y0 + w * 0.6, "!", font(FONT_BLACK, 130 * S), INK)

out = img.resize((2048, 2048), Image.LANCZOS)
out.save(sys.argv[1] if len(sys.argv) > 1 else "decals.png")
# a preview sheet on a grey ground, for the review board
sheet = Image.new("RGBA", (2048, 1280), (58, 64, 74, 255))
sheet.alpha_composite(out.crop((0, 0, 2048, 1280)))
sheet.convert("RGB").save(sys.argv[2] if len(sys.argv) > 2 else "decals_sheet.jpg", quality=90)
print("ok")
