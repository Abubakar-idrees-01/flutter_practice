"""Turn the supplied logo (a JPEG with a fake checkerboard around a rounded
square) into clean app-icon source images."""
import sys
from PIL import Image, ImageFilter, ImageDraw

src = Image.open(sys.argv[1]).convert("RGB")
W, H = src.size
px = src.load()

def purple(p):  # the icon's background, as opposed to the grey checkerboard
    r, g, b = p
    return b - (r + g) / 2 > 25 and b > 120

# Bounding box of the rounded square.
xs = [x for x in range(W) if sum(purple(px[x, y]) for y in range(0, H, 4)) > 20]
ys = [y for y in range(H) if sum(purple(px[x, y]) for x in range(0, W, 4)) > 20]
left, right, top, bottom = min(xs), max(xs), min(ys), max(ys)
side = min(right - left, bottom - top)
# Corner radius: how far in the top edge starts.
row = top + 3
first = next(x for x in range(left, right) if purple(px[x, row]))
radius = first - left + 3
print("box", left, top, right, bottom, "side", side, "radius", radius)

crop = src.crop((left, top, left + side, top + side))
cp = crop.load()
n = side

# Least-squares plane c = a + b*x + c*y per channel, from a band just inside
# the edges (away from the corners, the bell and its glow).
def fit(channel):
    sx = sy = sxx = syy = sxy = s1 = sv = sxv = syv = 0.0
    band = range(10, 46, 3)
    span = range(radius + 20, n - radius - 20, 5)
    pts = [(i, d) for d in band for i in span] + [(i, n - 1 - d) for d in band for i in span] \
        + [(d, i) for d in band for i in span] + [(n - 1 - d, i) for d in band for i in span]
    for x, y in pts:
        v = cp[x, y][channel]
        s1 += 1; sx += x; sy += y; sxx += x * x; syy += y * y; sxy += x * y
        sv += v; sxv += x * v; syv += y * v
    # Solve the 3x3 normal equations by Cramer's rule.
    A = [[s1, sx, sy], [sx, sxx, sxy], [sy, sxy, syy]]
    B = [sv, sxv, syv]
    def det(m):
        return (m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1])
                - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
                + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0]))
    d = det(A)
    out = []
    for i in range(3):
        m = [r[:] for r in A]
        for r in range(3):
            m[r][i] = B[r]
        out.append(det(m) / d)
    return out

model = [fit(c) for c in range(3)]
def colour(x, y):
    return tuple(max(0, min(255, round(a + b * x + c * y))) for a, b, c in model)
print("corner colours", colour(0, 0), colour(n, n))

def gradient(size, offset=0.0, scale=1.0):
    """The fitted background, for canvas pixel p -> crop coordinate (p-offset)/scale."""
    im = Image.new("RGB", (size, size))
    q = im.load()
    for y in range(size):
        cy = (y - offset) / scale
        for x in range(size):
            q[x, y] = colour((x - offset) / scale, cy)
    return im

def rounded_mask(size, rad, inset, blur):
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle((inset, inset, size - 1 - inset, size - 1 - inset), rad, fill=255)
    return m.filter(ImageFilter.GaussianBlur(blur))

# 1. Full-bleed square: original where the artwork really is, fitted gradient
#    where the checkerboard was. The shape is a squircle, not a true rounded
#    rectangle, so the mask is measured from the pixels themselves: purple
#    pixels plus the centre (the white bell is not purple), shrunk a little to
#    drop the JPEG fringe along the edge.
inside = Image.new("L", (n, n), 0)
ip = inside.load()
half, core = n / 2, (0.40 * n) ** 2
for y in range(n):
    for x in range(n):
        if purple(cp[x, y]) or (x - half) ** 2 + (y - half) ** 2 < core:
            ip[x, y] = 255
# The outermost rows are half checkerboard, and MinFilter does not shrink
# from the image border by itself, so blank a thin frame first.
ImageDraw.Draw(inside).rectangle((0, 0, n - 1, n - 1), outline=0, width=5)
inside = inside.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MinFilter(13))
full = Image.composite(crop, gradient(n), inside.filter(ImageFilter.GaussianBlur(3)))
full.resize((1024, 1024), Image.LANCZOS).save("icon_full.png")

# 2. Rounded square on a transparent background (older Androids, in-app logo).
big = full.resize((1024, 1024), Image.LANCZOS).convert("RGBA")
# A clean drawn shape (the full-bleed image is good everywhere, so any mask
# works), antialiased by drawing it 4x larger.
aa = Image.new("L", (4096, 4096), 0)
ImageDraw.Draw(aa).rounded_rectangle((0, 0, 4095, 4095), round(4096 * 0.225), fill=255)
big.putalpha(aa.resize((1024, 1024), Image.LANCZOS))
big.save("icon_round.png")

# 3. Adaptive-icon foreground: Android shows only the middle ~66% and cuts it
#    to a circle or squircle, so the artwork sits smaller on a wider canvas of
#    the same gradient, with a feathered join.
size, scale = 1024, 0.70 * 1024 / n
art = round(n * scale)
offset = (size - art) / 2
canvas = gradient(size, offset, scale)
piece = full.resize((art, art), Image.LANCZOS)
feather = Image.new("L", (art, art), 0)
ImageDraw.Draw(feather).rectangle((40, 40, art - 41, art - 41), fill=255)
canvas.paste(piece, (round(offset), round(offset)), feather.filter(ImageFilter.GaussianBlur(24)))
canvas.save("icon_foreground.png")
print("done")
