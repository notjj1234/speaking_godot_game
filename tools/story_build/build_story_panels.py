"""build_story_panels.py — story mode's scene pictures (story overhaul, D.2-3).

Writes story/panels/bg_<id>.png (256x144) for the picture-plus-text scene
panels, and story/panels/battle_<biome>.png (256x256) for battle backdrops.
Both are GENERATED: edit this script, never the PNGs.

A picture is scenery only: characters are placed live on top by the game
(StoryScenePanel, from story/data/story_panels.gd), so the hero always
wears the player's look. Scenery is composed from the project's own art:
grass-01 tiles (tinted like the region), Props.png / StoryProps.png cells,
plus a few drawn set pieces (sky, hills, mountains, the dam, flood water,
cracks, rain, night).

    py tools/story_build/build_story_panels.py            # write every picture
    py tools/story_build/build_story_panels.py --check    # exit 1 if one is stale
    py tools/story_build/build_story_panels.py --preview DIR   # contact sheet
"""
from __future__ import annotations

import io
import math
import os
import random
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "arena_build"))
sys.path.insert(0, HERE)
import build_arenas as BA  # noqa: E402  (tileset tables only)
from build_props import PROPS  # noqa: E402
from build_story_props import STORY_PROPS  # noqa: E402

OUT_DIR = os.path.join(ROOT, "story", "panels")
TILES = Image.open(os.path.join(ROOT, "tile_maps", "sprites", "Grass-01.png")).convert("RGBA")
ARENA_SHEET = Image.open(os.path.join(ROOT, "props", "Sprites", "Props.png")).convert("RGBA")
STORY_SHEET = Image.open(os.path.join(ROOT, "story", "props", "StoryProps.png")).convert("RGBA")
OUTLINE = (21, 9, 24, 255)
DIRT = BA.BLOB[frozenset({"N", "E", "S", "W", "NE", "NW", "SE", "SW"})]
PW, PH = 256, 144

SKIES = {
    "dawn":  ((122, 150, 214), (246, 196, 150)),
    "day":   ((96, 156, 230), (196, 228, 250)),
    "hot":   ((150, 170, 210), (250, 226, 170)),
    "dusk":  ((70, 60, 120), (238, 140, 96)),
    "night": ((14, 18, 46), (52, 60, 110)),
    "storm": ((54, 60, 74), (118, 124, 136)),
    "cave":  ((26, 22, 30), (58, 48, 46)),
    "woods": ((40, 70, 56), (98, 136, 104)),
}


def rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def shade(c, f):
    return (max(0, min(255, int(c[0] * f))), max(0, min(255, int(c[1] * f))), max(0, min(255, int(c[2] * f))), 255)


# ---- layers -------------------------------------------------------------------

def sky(img, kind, horizon):
    top, bot = SKIES[kind]
    d = ImageDraw.Draw(img)
    for y in range(horizon + 1):
        t = y / max(1, horizon)
        # 4-step banding keeps it pixel-art, not a smooth gradient.
        t = math.floor(t * 6) / 6
        d.line([(0, y), (img.width, y)], fill=mix(top, bot, t))


def stars(img, rng, horizon, n=40):
    px = img.load()
    for _ in range(n):
        x, y = rng.randrange(img.width), rng.randrange(max(1, horizon - 4))
        px[x, y] = (255, 250, 220, 255) if rng.random() < 0.7 else (180, 200, 255, 255)


def sun(img, x, y, r, color=(255, 236, 160, 255)):
    d = ImageDraw.Draw(img)
    d.ellipse([x - r - 2, y - r - 2, x + r + 2, y + r + 2], fill=mix(color, (255, 255, 255), 0.4)[:3] + (90,))
    d.ellipse([x - r, y - r, x + r, y + r], fill=color)


def moon(img, x, y, r):
    d = ImageDraw.Draw(img)
    d.ellipse([x - r, y - r, x + r, y + r], fill=(240, 236, 210, 255))
    d.ellipse([x - r + 3, y - r - 1, x + r + 3, y + r - 1], fill=SKIES["night"][0])


def clouds(img, rng, horizon, color, n=4):
    d = ImageDraw.Draw(img)
    for _ in range(n):
        cx, cy = rng.randrange(img.width), rng.randrange(6, max(8, horizon - 14))
        for k in range(3):
            w = rng.randrange(10, 20)
            d.ellipse([cx + k * 9 - w, cy - 5, cx + k * 9 + w, cy + 5], fill=color)


def ridge(img, rng, base, height, color, bumps, jag=False, snow=False):
    """A silhouette band (hills or mountains) standing on y=base."""
    pts = [(0, base)]
    step = img.width / bumps
    for i in range(bumps + 1):
        x = int(i * step)
        h = height * (0.55 + 0.45 * rng.random())
        pts.append((x, int(base - h)))
        if jag and i < bumps:
            pts.append((int(x + step / 2), int(base - h * (0.35 + 0.3 * rng.random()))))
    pts.append((img.width, base))
    d = ImageDraw.Draw(img)
    if not jag:
        # Soft hills: smooth with ellipses over the polygon.
        for x, y in pts[1:-1]:
            d.ellipse([x - step * 0.7, y, x + step * 0.7, base + height], fill=color)
        d.rectangle([0, base - 2, img.width, base + 2], fill=color)
    else:
        d.polygon(pts, fill=color)
        if snow:
            for i in range(1, len(pts) - 1):
                x, y = pts[i]
                if y < base - height * 0.6:
                    d.polygon([(x - 5, y + 6), (x, y), (x + 5, y + 6)], fill=(236, 240, 248, 255))


def pines_far(img, rng, base, color, n=22):
    d = ImageDraw.Draw(img)
    for i in range(n):
        x = int((i + rng.random() * 0.6) * img.width / n)
        h = rng.randrange(14, 26)
        d.polygon([(x - 6, base), (x, base - h), (x + 6, base)], fill=color)


def town_far(img, rng, base, n=9):
    d = ImageDraw.Draw(img)
    x = 6
    while x < img.width - 10:
        w = rng.randrange(14, 24)
        h = rng.randrange(10, 18)
        wall = (196, 182, 150, 255)
        roof = rng.choice([(176, 82, 66, 255), (92, 114, 176, 255), (150, 110, 70, 255)])
        d.rectangle([x, base - h, x + w, base], fill=wall, outline=shade(wall, 0.6))
        d.polygon([(x - 2, base - h), (x + w // 2, base - h - 8), (x + w + 2, base - h)], fill=roof, outline=shade(roof, 0.6))
        x += w + rng.randrange(2, 8)


def ground(img, horizon, kind, tint, rng):
    """Tiles from grass-01, tinted like the region, below the horizon."""
    tile_img = Image.new("RGBA", (img.width + 32, img.height - horizon + 32))
    for ty in range(0, tile_img.height, 32):
        for tx in range(0, tile_img.width, 32):
            if kind == "dirt":
                ax, ay = DIRT
            else:
                ax, ay = BA.PLAIN[rng.randrange(len(BA.PLAIN))]
            tile_img.alpha_composite(TILES.crop((ax * 32, ay * 32, ax * 32 + 32, ay * 32 + 32)), (tx, ty))
    tile_img = tile_img.crop((8, 8, 8 + img.width, 8 + img.height - horizon))
    px = tile_img.load()
    for y in range(tile_img.height):
        # Distance haze: the far ground is a little paler.
        haze = max(0.0, 1.0 - y / 26.0) * 0.25
        for x in range(tile_img.width):
            r, g, b, a = px[x, y]
            if kind == "dry":
                # Parched grass: the tile's light and shade, recoloured to straw.
                lum = 0.3 * r + 0.59 * g + 0.11 * b
                r, g, b = lum * 1.18, lum * 0.98, lum * 0.62
            r, g, b = min(255, r * tint[0]), min(255, g * tint[1]), min(255, b * tint[2])
            px[x, y] = (int(r + (220 - r) * haze), int(g + (220 - g) * haze), int(b + (210 - b) * haze), 255)
    img.alpha_composite(tile_img, (0, horizon))


def road(img, horizon, tint, x_far, x_near, w_far, w_near):
    """A dirt road from the horizon to the bottom edge."""
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).polygon([(x_far - w_far, horizon), (x_far + w_far, horizon),
                                  (x_near + w_near, img.height), (x_near - w_near, img.height)], fill=255)
    dirt = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ground(dirt, horizon, "dirt", tint, random.Random(7))
    img.paste(dirt, (0, 0), mask)


def river(img, y0, y1, color=(74, 150, 208, 255)):
    d = ImageDraw.Draw(img)
    d.rectangle([0, y0, img.width, y1], fill=color)
    d.line([(0, y0), (img.width, y0)], fill=shade(color, 1.3), width=1)
    for x in range(4, img.width, 18):
        d.line([(x, (y0 + y1) // 2), (x + 6, (y0 + y1) // 2)], fill=shade(color, 1.35))
    d.line([(0, y1), (img.width, y1)], fill=shade(color, 0.6))


def cracks(img, rng, horizon, n=26):
    d = ImageDraw.Draw(img)
    for _ in range(n):
        x, y = rng.randrange(img.width), rng.randrange(horizon + 6, img.height)
        for _k in range(3):
            nx, ny = x + rng.randrange(-7, 8), y + rng.randrange(-3, 4)
            d.line([(x, y), (nx, ny)], fill=(96, 70, 44, 255))
            x, y = nx, ny


def dam(img, base, x0, x1, height):
    """The Ashvale dam: a stone wall across the valley, water held behind."""
    d = ImageDraw.Draw(img)
    d.rectangle([x0, base - height - 6, x1, base - height + 2], fill=(74, 150, 208, 255))
    stone = (150, 146, 134, 255)
    d.polygon([(x0 - 6, base), (x0, base - height), (x1, base - height), (x1 + 6, base)], fill=stone, outline=OUTLINE)
    for row in range(base - height + 4, base, 6):
        off = 0 if (row // 6) % 2 else 6
        for x in range(x0 + off, x1, 12):
            d.rectangle([x, row, x + 10, row + 4], outline=shade(stone, 0.7))
    d.rectangle([x0 + (x1 - x0) // 2 - 3, base - height - 8, x0 + (x1 - x0) // 2 + 3, base - height], fill=(64, 60, 70, 255))


def flood(img, level, rng):
    d = ImageDraw.Draw(img)
    water = (78, 120, 168, 210)
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    od.rectangle([0, level, img.width, img.height], fill=water)
    for y in range(level + 3, img.height, 7):
        for x in range(rng.randrange(0, 12), img.width, 22):
            od.line([(x, y), (x + 8, y)], fill=(170, 210, 240, 230))
    img.alpha_composite(over)
    d.line([(0, level), (img.width, level)], fill=(210, 236, 250, 255))


def rain(img, rng, n=160, color=(170, 190, 220, 170)):
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    for _ in range(n):
        x, y = rng.randrange(img.width), rng.randrange(img.height)
        d.line([(x, y), (x - 2, y + 6)], fill=color)
    img.alpha_composite(over)


def tint_all(img, color, alpha):
    over = Image.new("RGBA", img.size, color[:3] + (alpha,))
    img.alpha_composite(over)


def glow(img, x, y, r, color=(255, 170, 80)):
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    for k in range(4, 0, -1):
        rr = r * k / 4
        d.ellipse([x - rr, y - rr * 0.6, x + rr, y + rr * 0.6], fill=color + (int(70 / k),))
    img.alpha_composite(over)


def poster(img, x, y):
    """A torn notice on a post: the Common Word is banned (no text, a red cross over a speech bubble)."""
    d = ImageDraw.Draw(img)
    d.rectangle([x - 1, y, x + 1, y + 26], fill=(110, 76, 44, 255), outline=OUTLINE)
    d.rectangle([x - 9, y - 4, x + 9, y + 12], fill=(232, 220, 186, 255), outline=OUTLINE)
    d.ellipse([x - 6, y - 1, x + 5, y + 7], outline=(60, 50, 40, 255))
    d.line([(x - 7, y - 2), (x + 7, y + 10)], fill=(200, 40, 40, 255), width=2)
    d.line([(x + 7, y - 2), (x - 7, y + 10)], fill=(200, 40, 40, 255), width=2)


def banner_wall(img, base, color=(120, 116, 128, 255)):
    """Fortress wall with towers and dark banners (Varl)."""
    d = ImageDraw.Draw(img)
    d.rectangle([0, base - 26, img.width, base], fill=color, outline=OUTLINE)
    for x in range(0, img.width, 10):
        d.rectangle([x, base - 31, x + 5, base - 26], fill=color, outline=OUTLINE)
    for tx in (24, img.width // 2, img.width - 24):
        d.rectangle([tx - 12, base - 48, tx + 12, base], fill=shade(color, 0.9), outline=OUTLINE)
        d.polygon([(tx - 14, base - 48), (tx, base - 62), (tx + 14, base - 48)], fill=(70, 50, 80, 255), outline=OUTLINE)
        d.rectangle([tx - 4, base - 40, tx + 4, base - 22], fill=(60, 30, 40, 255))


def prop(img, name, x, base, scale=1.0):
    """Pastes a prop cell so its ground contact (32, 48) sits at (x, base)."""
    if name in STORY_PROPS:
        f, sheet = STORY_PROPS[name][0], STORY_SHEET
    else:
        f, sheet = PROPS[name][0], ARENA_SHEET
    cell = sheet.crop(((f % 16) * 64, (f // 16) * 64, (f % 16) * 64 + 64, (f // 16) * 64 + 64))
    if scale != 1.0:
        s = max(8, int(64 * scale))
        cell = cell.resize((s, s), Image.NEAREST)
    img.alpha_composite(cell, (int(x - 32 * scale), int(base - 48 * scale)))


# ---- scene recipes ----------------------------------------------------------------
# Each recipe: sky, horizon, ground, tint, far (layers), props [(name, x, base, scale)], fx.
# Coordinates are for a 256x144 picture (battle backdrops reuse them on 256x256).

DUN = (1.0, 1.0, 1.0)
DUN_DRY = (1.0, 0.94, 0.86)
ROAD = (1.0, 0.97, 0.85)
TOWN = (1.0, 1.0, 1.0)
WOOD = (0.78, 0.92, 0.78)
HAM = (0.95, 0.9, 0.78)
ASH = (1.0, 0.88, 0.75)
BRIDGE = (0.85, 0.9, 1.0)
PASS = (0.8, 0.8, 0.9)
HIDE = (0.58, 0.62, 0.5)

SCENES = {
    # --- Prologue -------------------------------------------------------------
    "dunmire_dawn": {"sky": "dawn", "horizon": 66, "ground": "dry", "tint": DUN_DRY,
                     "far": [("hills", (172, 150, 112))], "sun": (200, 50, 9), "fx": ["cracks"],
                     "props": [("reed_hut", 40, 88, 1.0), ("reed_hut", 214, 86, 1.0), ("dead_tree", 168, 84, 1.0),
                               ("well_dry", 116, 96, 1.0), ("dry_bush", 70, 104, 1.0), ("dry_bush", 240, 110, 1.0)]},
    "dunmire": {"sky": "hot", "horizon": 62, "ground": "dry", "tint": DUN,
                "far": [("hills", (176, 156, 116))], "sun": (40, 24, 8),
                "props": [("reed_hut", 36, 84, 1.0), ("reed_hut", 222, 82, 1.0), ("well_dry", 128, 88, 1.0),
                          ("dead_tree", 180, 80, 1.0), ("fence", 84, 92, 1.0), ("dry_bush", 60, 108, 1.0)]},
    "hesk_field": {"sky": "hot", "horizon": 60, "ground": "dry", "tint": DUN,
                   "far": [("hills", (176, 156, 116))], "sun": (220, 22, 8),
                   "props": [("reed_hut", 44, 82, 1.0), ("field", 160, 96, 1.0), ("field", 210, 96, 1.0),
                             ("fence", 120, 90, 1.0), ("fence", 236, 90, 1.0), ("dry_bush", 92, 106, 1.0)]},
    "hesk_field_dry": {"sky": "dusk", "horizon": 60, "ground": "dry", "tint": DUN_DRY,
                       "far": [("hills", (120, 92, 92)), ("dam_far", None)], "fx": ["cracks"],
                       "props": [("reed_hut", 44, 82, 1.0), ("field", 160, 96, 1.0), ("field", 210, 96, 1.0),
                                 ("dead_tree", 112, 84, 1.0)]},
    "caravan_road": {"sky": "hot", "horizon": 60, "ground": "dry", "tint": DUN,
                     "far": [("hills", (176, 156, 116))], "road": (150, 120, 10, 46),
                     "props": [("cart", 196, 92, 1.0), ("crates", 236, 98, 1.0), ("barrel", 168, 100, 1.0),
                               ("signpost", 92, 86, 1.0), ("dry_bush", 30, 104, 1.0)]},
    "tobin_laughs": {"sky": "hot", "horizon": 60, "ground": "dry", "tint": DUN,
                     "far": [("hills", (176, 156, 116))], "road": (150, 120, 10, 46),
                     "props": [("cart", 210, 90, 1.0), ("crates", 244, 96, 1.0), ("barrel", 30, 100, 1.0)],
                     "fx": ["vignette"]},
    "lyra_fire": {"sky": "dusk", "horizon": 62, "ground": "dry", "tint": DUN,
                  "far": [("hills", (110, 84, 92))], "glow": (128, 104, 70),
                  "props": [("cart", 220, 88, 1.0), ("tent", 40, 88, 1.0), ("log", 92, 106, 1.0), ("campfire", 128, 110, 1.0)]},
    "fenn_reeds": {"sky": "hot", "horizon": 58, "ground": "dry", "tint": DUN,
                   "far": [("hills", (168, 160, 120))], "river": (70, 80), "river_color": (122, 112, 82),
                   "props": [("reeds", 30, 96, 1.0), ("reeds", 60, 100, 1.0), ("reeds", 196, 98, 1.0), ("reeds", 230, 94, 1.0),
                             ("reeds", 210, 120, 1.0), ("reeds", 18, 124, 1.0), ("reed_hut", 128, 64, 0.5)]},
    "dunmire_well": {"sky": "hot", "horizon": 60, "ground": "dry", "tint": DUN_DRY,
                     "far": [("hills", (176, 156, 116))], "fx": ["cracks"],
                     "props": [("well_dry", 128, 100, 1.5), ("reed_hut", 40, 80, 1.0), ("reed_hut", 220, 80, 1.0)]},
    "dunmire_sign": {"sky": "hot", "horizon": 60, "ground": "dry", "tint": DUN,
                     "far": [("hills", (176, 156, 116))], "road": (200, 150, 8, 60), "poster": (96, 82),
                     "props": [("signpost", 150, 100, 1.5), ("dry_bush", 40, 104, 1.0)]},
    "village_night": {"sky": "night", "horizon": 64, "ground": "dry", "tint": (0.62, 0.6, 0.74),
                      "far": [("hills", (44, 44, 70))], "moon": (210, 22, 7), "glow": (128, 108, 80),
                      "props": [("reed_hut", 36, 86, 1.0), ("reed_hut", 222, 84, 1.0), ("hay", 182, 104, 1.0),
                                ("campfire", 128, 112, 1.0)]},
    # --- Chapter 1 -------------------------------------------------------------
    "reedway": {"sky": "day", "horizon": 58, "ground": "grass", "tint": ROAD,
                "far": [("hills", (140, 176, 120))], "road": (128, 128, 8, 54),
                "props": [("oak", 40, 82, 1.0), ("reeds", 200, 100, 1.0), ("reeds", 226, 108, 1.0),
                          ("mossy_boulder", 70, 106, 1.0), ("oak", 228, 76, 0.6)]},
    "reedway_ambush": {"sky": "dusk", "horizon": 58, "ground": "grass", "tint": ROAD,
                       "far": [("hills", (100, 90, 96))], "road": (128, 128, 8, 54),
                       "props": [("reeds", 20, 96, 1.0), ("reeds", 50, 104, 1.0), ("reeds", 206, 100, 1.0),
                                 ("reeds", 238, 108, 1.0), ("cart", 160, 100, 1.0)], "fx": ["vignette"]},
    "cobbleford": {"sky": "day", "horizon": 56, "ground": "dirt", "tint": TOWN,
                   "far": [("town", None)],
                   "props": [("cottage", 36, 82, 1.0), ("cottage_blue", 220, 82, 1.0), ("stall", 128, 88, 1.0),
                             ("lantern", 84, 96, 1.0), ("lantern", 176, 96, 1.0)]},
    "cobble_market": {"sky": "day", "horizon": 56, "ground": "dirt", "tint": TOWN,
                      "far": [("town", None)],
                      "props": [("stall", 50, 88, 1.0), ("stall", 128, 86, 1.0), ("stall", 206, 88, 1.0),
                                ("barrel", 90, 104, 1.0), ("crates", 172, 104, 1.0)]},
    "town_hall": {"sky": "day", "horizon": 56, "ground": "dirt", "tint": TOWN,
                  "far": [("town", None)],
                  "props": [("hall", 128, 88, 1.5), ("lantern", 60, 96, 1.0), ("lantern", 196, 96, 1.0)]},
    "hideout": {"sky": "cave", "horizon": 54, "ground": "dry", "tint": HIDE,
                "far": [("ridge", (50, 44, 40))], "glow": (204, 104, 60),
                "props": [("tent", 40, 86, 1.0), ("tent", 226, 84, 1.0), ("crates", 84, 100, 1.0),
                          ("crates", 160, 92, 1.0), ("campfire", 204, 106, 1.0), ("reeds", 16, 112, 1.0)]},
    # --- Chapter 2 -------------------------------------------------------------
    "whisperwood": {"sky": "woods", "horizon": 60, "ground": "grass", "tint": WOOD,
                    "far": [("pines", (40, 74, 56))],
                    "props": [("pine", 30, 88, 1.0), ("pine", 226, 90, 1.0), ("bush_dark", 70, 104, 1.0),
                              ("log", 190, 108, 1.0), ("toadstools", 120, 112, 1.0)]},
    "forest_lost": {"sky": "woods", "horizon": 60, "ground": "grass", "tint": (0.62, 0.78, 0.66),
                    "far": [("pines", (30, 56, 44))],
                    "props": [("pine", 20, 90, 1.0), ("pine", 70, 84, 1.0), ("pine", 190, 84, 1.0), ("pine", 240, 90, 1.0),
                              ("cart", 128, 104, 1.0)], "fx": ["fog"]},
    "river_road": {"sky": "day", "horizon": 58, "ground": "grass", "tint": WOOD,
                   "far": [("pines", (60, 100, 72))], "river": (66, 78),
                   "props": [("pine", 30, 96, 1.0), ("pine", 232, 98, 1.0), ("cart", 140, 112, 1.0)]},
    # --- Chapter 3 -------------------------------------------------------------
    "hamlet": {"sky": "day", "horizon": 60, "ground": "grass", "tint": HAM,
               "far": [("hills", (150, 170, 120))],
               "props": [("frame", 60, 88, 1.0), ("kingdom_flag", 128, 84, 1.0), ("mud_pool", 196, 104, 1.0),
                         ("oak", 232, 82, 1.0)]},
    "hamlet_flood": {"sky": "storm", "horizon": 60, "ground": "grass", "tint": (0.7, 0.72, 0.78),
                     "far": [("hills", (70, 80, 90))],
                     "props": [("frame", 60, 88, 1.0), ("kingdom_flag", 128, 84, 1.0), ("frame", 200, 90, 1.0)],
                     "fx": ["flood", "rain"]},
    "hamlet_rebuild": {"sky": "dawn", "horizon": 64, "ground": "grass", "tint": HAM,
                       "far": [("hills", (150, 160, 120))],
                       "props": [("cottage", 50, 84, 1.0), ("farm_house", 200, 84, 1.0), ("kingdom_flag", 128, 80, 1.0),
                                 ("well_full", 128, 108, 1.0)]},
    # --- Chapter 4 -------------------------------------------------------------
    "ashvale": {"sky": "day", "horizon": 58, "ground": "grass", "tint": ASH,
                "far": [("mountains", (120, 116, 140)), ("dam_far", None)],
                "props": [("cottage", 40, 84, 1.0), ("tower", 210, 86, 1.0), ("pond", 128, 108, 1.0)]},
    "hearing": {"sky": "day", "horizon": 56, "ground": "dirt", "tint": ASH,
                "far": [("mountains", (120, 116, 140))],
                "props": [("tower", 128, 82, 1.5), ("bench", 60, 104, 1.0), ("bench", 196, 104, 1.0),
                          ("banner", 80, 80, 1.0), ("banner", 176, 80, 1.0)]},
    "the_dam": {"sky": "day", "horizon": 74, "ground": "grass", "tint": ASH,
                "far": [("mountains", (120, 116, 140))], "dam": (40, 216, 34), "river": (98, 106),
                "props": [("pine", 20, 96, 1.0), ("pine", 236, 96, 1.0)]},
    # --- Chapter 5 -------------------------------------------------------------
    "council": {"sky": "day", "horizon": 58, "ground": "dirt", "tint": HAM,
                "far": [("hills", (150, 170, 120))],
                "props": [("hall", 128, 86, 1.5), ("kingdom_flag", 52, 88, 1.0), ("kingdom_flag", 204, 88, 1.0)]},
    "treaty": {"sky": "day", "horizon": 60, "ground": "grass", "tint": HAM,
               "far": [("hills", (150, 170, 120))], "river": (68, 76),
               "props": [("podium", 128, 104, 1.0), ("kingdom_flag", 60, 94, 1.0), ("banner", 196, 94, 1.0)]},
    "betrayal": {"sky": "night", "horizon": 60, "ground": "dirt", "tint": (0.6, 0.6, 0.75),
                 "far": [("hills", (40, 44, 70))], "moon": (40, 22, 7),
                 "props": [("hall", 128, 86, 1.5), ("lantern", 60, 100, 1.0)], "fx": ["vignette"]},
    "old_bridge": {"sky": "day", "horizon": 58, "ground": "grass", "tint": BRIDGE,
                   "far": [("pines", (70, 100, 110))], "river": (78, 104),
                   "props": [("pine", 24, 92, 1.0), ("pine", 232, 92, 1.0), ("wall_piece", 128, 96, 1.0)]},
    # --- Chapter 6 -------------------------------------------------------------
    "varl_pass": {"sky": "storm", "horizon": 62, "ground": "dirt", "tint": PASS,
                  "far": [("mountains", (90, 90, 110)), ("fortress", None)],
                  "props": [("tent", 44, 92, 1.0), ("iron_gate", 196, 92, 1.0), ("crates", 96, 108, 1.0)]},
    "capture": {"sky": "night", "horizon": 62, "ground": "dirt", "tint": (0.55, 0.55, 0.7),
                "far": [("mountains", (40, 40, 60)), ("fortress", None)], "glow": (200, 108, 70),
                "props": [("tent", 60, 92, 1.0), ("crates", 170, 100, 1.0), ("campfire", 200, 108, 1.0)],
                "fx": ["vignette"]},
    "coronation": {"sky": "dawn", "horizon": 60, "ground": "dirt", "tint": HAM,
                   "far": [("hills", (150, 160, 120))],
                   "props": [("podium", 128, 98, 1.0), ("kingdom_flag", 40, 88, 1.0), ("kingdom_flag", 216, 88, 1.0),
                             ("hall", 128, 66, 0.75), ("banner", 84, 92, 1.0), ("banner", 172, 92, 1.0)]},
}

# Battle backdrops (256x256; the middle 128 columns hold the key shapes, so a
# phone's portrait crop still reads). biome -> scene recipe it is drawn from.
BATTLES = {
    "meadow": "dunmire", "reeds": "reedway", "town": "cobbleford", "hideout": "hideout",
    "forest": "whisperwood", "hamlet": "hamlet", "ashvale": "ashvale", "bridge": "old_bridge", "pass": "varl_pass",
}


def draw(recipe, w, h, seed):
    rng = random.Random(seed)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    yoff = h - PH  # battle backdrops: the scene sits at the bottom, sky grows up
    hz = recipe["horizon"] + yoff
    sky(img, recipe["sky"], hz)
    if recipe["sky"] == "night":
        stars(img, rng, hz)
    if "sun" in recipe:
        sun(img, recipe["sun"][0], recipe["sun"][1] + yoff, recipe["sun"][2])
    if "moon" in recipe:
        moon(img, recipe["moon"][0], recipe["moon"][1] + yoff, recipe["moon"][2])
    if recipe["sky"] in ("day", "hot", "dawn"):
        clouds(img, rng, hz, (255, 255, 255, 220) if recipe["sky"] != "dawn" else (255, 220, 200, 220))
    for kind, color in recipe.get("far", []):
        c = (color + (255,)) if color else None
        if kind == "hills":
            ridge(img, rng, hz + 2, 14, c, 7)
        elif kind == "mountains":
            ridge(img, rng, hz + 2, 34, c, 6, jag=True, snow=True)
        elif kind == "ridge":
            ridge(img, rng, hz + 2, 40, c, 9, jag=True)
        elif kind == "pines":
            pines_far(img, rng, hz + 4, c)
        elif kind == "town":
            town_far(img, rng, hz + 2)
        elif kind == "fortress":
            banner_wall(img, hz + 2)
        elif kind == "dam_far":
            dam(img, hz + 2, 150, 236, 14)
    ground(img, hz, recipe["ground"], recipe["tint"], rng)
    if "road" in recipe:
        xf, xn, wf, wn = recipe["road"]
        road(img, hz, recipe["tint"], xf, xn, wf, wn)
    if "river" in recipe:
        river(img, recipe["river"][0] + yoff, recipe["river"][1] + yoff,
              tuple(recipe.get("river_color", (74, 150, 208))) + (255,))
    if "dam" in recipe:
        x0, x1, hh = recipe["dam"]
        dam(img, hz, x0, x1, hh)
    if "cracks" in recipe.get("fx", []):
        cracks(img, rng, hz)
    if "poster" in recipe:
        poster(img, recipe["poster"][0], recipe["poster"][1] + yoff)
    for name, x, base, scale in sorted(recipe.get("props", []), key=lambda p: p[2]):
        prop(img, name, x, base + yoff, scale)
    if "glow" in recipe:
        g = recipe["glow"]
        glow(img, g[0], g[1] + yoff, g[2])
    fx = recipe.get("fx", [])
    if "flood" in fx:
        flood(img, hz + 30, rng)
    if "rain" in fx:
        rain(img, rng, 160 * h // PH)
    if "fog" in fx:
        tint_all(img, (200, 220, 210), 70)
    if recipe["sky"] == "night":
        tint_all(img, (20, 24, 60), 60)
    if "vignette" in fx:
        over = Image.new("RGBA", img.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(over)
        for k in range(6):
            d.rectangle([k * 3, k * 3, w - 1 - k * 3, h - 1 - k * 3], outline=(20, 10, 20, 110 - k * 18), width=3)
        img.alpha_composite(over)
    return img


def outputs() -> dict:
    out = {}
    for i, (sid, recipe) in enumerate(sorted(SCENES.items())):
        out[os.path.join(OUT_DIR, f"bg_{sid}.png")] = draw(recipe, PW, PH, 1000 + i)
    for i, (biome, sid) in enumerate(sorted(BATTLES.items())):
        out[os.path.join(OUT_DIR, f"battle_{biome}.png")] = draw(SCENES[sid], PW, 256, 2000 + i)
    return out


def png_bytes(img: Image.Image) -> bytes:
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return buf.getvalue()


def preview(dirpath, outs):
    os.makedirs(dirpath, exist_ok=True)
    items = sorted(outs.items())
    cols = 4
    cw, ch = 256 * 2, 256 * 2 + 16
    sheet = Image.new("RGBA", (cols * cw, ((len(items) + cols - 1) // cols) * ch), (30, 30, 30, 255))
    d = ImageDraw.Draw(sheet)
    for i, (path, img) in enumerate(items):
        x, y = (i % cols) * cw, (i // cols) * ch
        sheet.alpha_composite(img.resize((img.width * 2, img.height * 2), Image.NEAREST), (x, y))
        d.text((x + 4, y + img.height * 2 + 2), os.path.basename(path), fill=(255, 255, 255))
    p = os.path.join(dirpath, "story_panels_preview.png")
    sheet.save(p)
    print("preview", p)


def main():
    outs = outputs()
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1], outs)
        return 0
    check = "--check" in sys.argv
    stale = []
    for path, img in outs.items():
        data = png_bytes(img)
        if check:
            if not os.path.exists(path) or open(path, "rb").read() != data:
                stale.append(os.path.relpath(path, ROOT))
        else:
            os.makedirs(OUT_DIR, exist_ok=True)
            with open(path, "wb") as f:
                f.write(data)
    if check:
        for s in stale:
            print("stale:", s)
        if not stale:
            print(f"ok: {len(outs)} story pictures up to date")
        return 1 if stale else 0
    print(f"wrote {len(outs)} story pictures to {os.path.relpath(OUT_DIR, ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
