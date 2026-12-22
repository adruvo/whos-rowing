"""Draws the textures of the game into assets/art. Everything is made here, from noise and
math: nothing is downloaded. The files are committed, run this only to change them.

    pip install numpy scipy pillow
    python tools/bake_art.py

water.png   RG: slope of small waves, B: their height. Tiles.
foam.png    R: lace of foam, G: clouds, B: long streaks. Tiles.
grain.png   R: grass, G: rock, B: wood. Grey is neutral. Tiles.
panel.png   the big panels: painted planks in a frame of rope with brass corners, 9 patch.
board.png   the small panels of the river screen: one painted board, 9 patch.
leaves.png  four cards: leaves, needles, willow, grass. Alpha is the shape, grey the shade.
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parent.parent / "assets" / "art"
SIZE = 512
RNG = np.random.default_rng(7)


def spectrum(low, high, power, stretch=(1.0, 1.0)):
    """Tileable noise 0..1 with waves between low and high per tile."""
    fy = np.fft.fftfreq(SIZE) * SIZE * stretch[0]
    fx = np.fft.fftfreq(SIZE) * SIZE * stretch[1]
    radius = np.hypot(*np.meshgrid(fy, fx, indexing="ij"))
    amount = np.where((radius >= low) & (radius <= high), np.maximum(radius, 1e-6) ** -power, 0)
    wave = RNG.normal(size=(SIZE, SIZE)) + 1j * RNG.normal(size=(SIZE, SIZE))
    field = np.real(np.fft.ifft2(wave * amount))
    return unit(field)


def unit(field, cut=0.5):
    low, high = np.percentile(field, [cut, 100 - cut])
    return np.clip((field - low) / (high - low), 0, 1)


def cells(count, warp=0.0):
    """Distance to the border between cells, 0 on the border. Tiles."""
    points = RNG.random((count, 2)) * SIZE
    tiles = [points + np.array([y, x]) * SIZE for y in (-1, 0, 1) for x in (-1, 0, 1)]
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    if warp > 0:
        yy = yy + (spectrum(2, 12, 1.4) - 0.5) * warp
        xx = xx + (spectrum(2, 12, 1.4) - 0.5) * warp
    near, _ = cKDTree(np.concatenate(tiles)).query(np.stack([yy, xx], -1).reshape(-1, 2), k=2)
    return (near[:, 1] - near[:, 0]).reshape(SIZE, SIZE)


def save(name, *channels):
    data = np.stack([np.clip(channel, 0, 1) for channel in channels], -1)
    Image.fromarray((data * 255 + 0.5).astype(np.uint8)).save(OUT / name, optimize=True)


def water():
    # Sharp crests and round troughs, like small wind waves.
    folds = 1 - np.abs(spectrum(3, 22, 1.7) * 2 - 1)
    height = unit(0.65 * folds**1.6 + 0.35 * spectrum(8, 60, 1.6))
    height = ndimage.gaussian_filter(height, 1.2, mode="wrap")
    slope_y = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    slope_x = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    scale = 0.45 / np.percentile(np.abs(slope_x), 99)
    save("water.png", 0.5 + slope_x * scale, 0.5 + slope_y * scale, height)


def foam():
    big = np.clip(1 - cells(60, 70) / 13, 0, 1)
    small = np.clip(1 - cells(260, 40) / 6, 0, 1)
    lace = np.maximum(big**1.3, small**1.5 * 0.75) * (0.55 + 0.45 * spectrum(3, 30, 1.2))
    streaks = spectrum(6, 200, 1.0, (7.0, 0.6))
    save("foam.png", unit(lace), spectrum(2, 90, 1.75), streaks)


def grain():
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    # Grass: many short strokes, light on dark.
    sheet = Image.new("L", (SIZE, SIZE), 96)
    draw = ImageDraw.Draw(sheet)
    for _ in range(9000):
        x, y = RNG.random(2) * SIZE
        lean, long = RNG.normal(0, 3.5), RNG.uniform(6, 15)
        shade = int(RNG.uniform(50, 215))
        for dx in (-SIZE, 0, SIZE):
            for dy in (-SIZE, 0, SIZE):
                draw.line((x + dx, y + dy, x + dx + lean, y + dy - long), fill=shade, width=2)
    grass = np.asarray(sheet.filter(ImageFilter.GaussianBlur(0.7))) / 255
    grass = 0.5 + (grass - grass.mean()) * 0.8 + (spectrum(2, 12, 1.4) - 0.5) * 0.35
    cracks = np.clip(1 - cells(46, 60) / 3.2, 0, 1)
    rock = 0.42 + 0.34 * (spectrum(3, 120, 1.3) - 0.3) - cracks * 0.3 + 0.06
    rings = np.sin((xx * 9 + (spectrum(2, 10, 1.6, (1.0, 0.25)) - 0.5) * 1.6) * 2 * np.pi)
    fibre = spectrum(8, 250, 0.7, (0.12, 1.0))
    wood = 0.5 + rings * 0.1 + (fibre - 0.5) * 0.45
    save("grain.png", grass, rock, wood)
    del yy


def leaf(draw, x, y, angle, long, wide, shade, fold):
    """One leaf with a lighter half, drawn at four times the size."""
    way = np.array([np.cos(angle), np.sin(angle)])
    side = np.array([-way[1], way[0]])
    steps = np.linspace(0, 1, 12)
    half = np.sin(np.pi * steps**0.8) * wide * 0.5
    spine = np.array([x, y]) + np.outer(steps * long, way)
    for sign, tone in ((1, shade), (-1, min(shade + fold, 255))):
        edge = spine + np.outer(half * sign, side)
        ring = [tuple(p) for p in np.concatenate([spine, edge[::-1]])]
        draw.polygon(ring, fill=(tone, tone, tone, 255))


def leaves():
    tile, up = 256, 4
    sheet = Image.new("RGBA", (tile * 4, tile), (140, 140, 140, 0))
    for index, kind in enumerate(("leaves", "needles", "willow", "grass")):
        card = Image.new("RGBA", (tile * up, tile * up), (140, 140, 140, 0))
        draw = ImageDraw.Draw(card)
        full = tile * up
        middle = full / 2
        if kind == "leaves":
            # A bunch: leaves in rings that point outward, the last ones on top are lighter.
            for ring, (count, out) in enumerate(((17, 0.30), (13, 0.20), (9, 0.09), (4, 0.0))):
                for step in range(count):
                    angle = 2 * np.pi * (step + RNG.random() * 0.7) / count
                    x = middle + np.cos(angle) * out * full
                    y = middle + np.sin(angle) * out * full
                    shade = int(118 + ring * 24 + RNG.uniform(-16, 16))
                    turn = angle + RNG.normal(0, 0.45)
                    leaf(draw, x, y, turn, full * 0.2, full * 0.125, shade, 26)
        elif kind == "needles":
            # A drooping branch from the top middle, needles to both sides.
            for layer in range(3):
                for step in range(46):
                    t = step / 45
                    for sign in (-1, 1):
                        x = middle - sign * full * 0.02
                        y = full * (0.03 + 0.8 * t)
                        long = full * (0.20 + 0.28 * np.sin(np.pi * (0.25 + t * 0.62)))
                        angle = np.pi / 2 - sign * (0.95 - 0.35 * t + RNG.normal(0, 0.09))
                        shade = int(104 + layer * 34 + RNG.uniform(-14, 18))
                        leaf(draw, x, y, angle, long * (1 - layer * 0.2), full * 0.022, shade, 18)
        elif kind == "willow":
            for strand in range(9):
                x = full * (0.09 + 0.1025 * strand)
                bottom = RNG.uniform(0.72, 0.98)
                for step in range(26):
                    t = step / 25 * bottom
                    sway = np.sin(t * 5 + strand) * full * 0.012
                    sign = 1 if step % 2 else -1
                    shade = int(120 + RNG.uniform(-26, 46) + 26 * (strand % 2))
                    angle = np.pi / 2 - sign * 0.62
                    leaf(draw, x + sway, full * t, angle, full * 0.085, full * 0.03, shade, 20)
        else:
            for blade in range(17):
                x = full * (0.5 + (blade - 8) * 0.026)
                lean = (blade - 8) * 0.075 + RNG.normal(0, 0.07)
                long = full * RNG.uniform(0.6, 0.97) * (1 - abs(blade - 8) * 0.035)
                shade = int(RNG.uniform(112, 200))
                points_l, points_r = [], []
                for step in range(9):
                    t = step / 8
                    bend = lean * t * t * full * 0.55
                    wide = full * 0.017 * (1 - t**1.6)
                    points_l.append((x + bend - wide, full - long * t))
                    points_r.append((x + bend + wide, full - long * t))
                draw.polygon(points_l + points_r[::-1], fill=(shade, shade, shade, 255))
        small = np.asarray(card.resize((tile, tile), Image.LANCZOS)).astype(float)
        # Give the empty pixels the color of their neighbours, or edges get a grey rim.
        solid = small[..., 3] > 100
        near = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
        small[..., :3] = small[..., :3][near[0], near[1]]
        sheet.paste(Image.fromarray(small.astype(np.uint8)), (tile * index, 0))
    sheet.save(OUT / "leaves.png", optimize=True)


PLANK = np.array([18, 66, 86]) / 255
ROPE = np.array([214, 184, 128]) / 255
BRASS = np.array([232, 184, 78]) / 255


def rounded(size, inset, radius):
    """Signed distance to a rounded square, negative inside."""
    yy, xx = np.mgrid[0:size, 0:size] + 0.5
    half = size / 2 - inset - radius
    dx, dy = np.abs(xx - size / 2) - half, np.abs(yy - size / 2) - half
    outside = np.hypot(np.maximum(dx, 0), np.maximum(dy, 0))
    return outside + np.minimum(np.maximum(dx, dy), 0) - radius


def planks(size, height, first):
    """Painted boards with grain, worn edges and dark seams. Rows repeat every height."""
    yy, xx = np.mgrid[0:size, 0:size]
    row, inside = np.divmod(yy - first, height)
    grain = spectrum(2, 120, 1.0, (0.12, 1.6))[:size, :size]
    tone = 0.90 + 0.16 * ((row * 7 % 4) / 3.0) + (grain - 0.5) * 0.30
    edge = np.minimum(inside, height - 1 - inside)
    tone = tone * np.clip(0.45 + edge / 4.0, 0, 1) + 0.16 * np.exp(-((inside - 5) ** 2) / 5.0)
    return PLANK[None, None] * tone[..., None]


def stamp(picture, alpha, cx, cy, radius, color):
    """A brass bolt with a light from above."""
    yy, xx = np.mgrid[0 : picture.shape[0], 0 : picture.shape[1]] + 0.5
    away = np.hypot(xx - cx, yy - cy)
    cover = np.clip(radius - away + 0.5, 0, 1)[..., None]
    light = 0.80 + 0.45 * np.clip((cy - yy + (cx - xx) * 0.5) / radius, -1, 1)
    light = np.where(away > radius * 0.82, light * 0.62, light)
    slot = (np.abs((xx - cx) * 0.7 + (yy - cy) * 0.7) < radius * 0.11) & (away < radius * 0.6)
    light = np.where(slot, 0.4, light)
    picture[:] = picture * (1 - cover) + color * light[..., None] * cover
    alpha[:] = np.maximum(alpha, cover[..., 0])


def save_panel(name, picture, alpha):
    data = np.dstack([np.clip(picture, 0, 1), np.clip(alpha, 0, 1)])
    Image.fromarray((data * 255 + 0.5).astype(np.uint8)).save(OUT / name, optimize=True)


def panel():
    size, corner = 400, 64
    picture = planks(size, 68, corner)
    away = rounded(size, 6, 34)
    alpha = np.clip(0.5 - away, 0, 1)
    yy, xx = np.mgrid[0:size, 0:size] + 0.5
    # A thick rope around the edge: strands that wind, dark between them and below.
    mid, thick = -14.0, 10.5
    across = (away - mid) / thick
    along = np.where(np.abs(xx - size / 2) > np.abs(yy - size / 2), yy, xx - 0.0)
    twist = np.mod(along / 17.0 + across * 0.55, 1.0)
    bulge = np.sqrt(np.clip(1 - across**2, 0, 1)) * (0.55 + 0.45 * np.sin(np.pi * twist))
    rope = ROPE[None, None] * (0.38 + 0.78 * bulge)[..., None]
    cover = np.clip((1 - np.abs(across)) * thick, 0, 1)[..., None]
    shade = np.clip(1 - np.maximum(-(away - mid) - thick, 0) / 16, 0, 1) * (away < mid)
    picture *= (1 - 0.5 * shade)[..., None]
    picture = picture * (1 - cover) + rope * cover
    for cx in (34, size - 34):
        for cy in (34, size - 34):
            stamp(picture, alpha, cx, cy, 23, BRASS)
    save_panel("panel.png", picture, alpha)


def board():
    size = 160
    picture = planks(size, 200, -20) * 0.80
    away = rounded(size, 3, 20)
    alpha = np.clip(0.5 - away, 0, 1) * 0.94
    rim = np.clip(3.2 + away, 0, 1)[..., None]
    yy = (np.mgrid[0:size, 0:size][0] / size)[..., None]
    picture = picture * (1 - rim) + BRASS * (0.95 - 0.55 * yy) * rim
    inner = np.exp(-((away + 6.5) ** 2) / 4.0)[..., None]
    picture = picture * (1 - 0.35 * inner)
    save_panel("board.png", picture, alpha)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    water()
    foam()
    grain()
    leaves()
    panel()
    board()
    print("textures in", OUT)
