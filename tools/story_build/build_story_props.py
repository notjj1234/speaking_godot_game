"""build_story_props.py — story mode's prop sheet (docs/story_mode/PLAN.md §5).

Writes story/props/StoryProps.png (1024x192 = 16x3 cells of 64 px), drawn
with the same pixel rig (tools/art_build/pixrig.py) and footprint
convention as tools/arena_build/build_props.py: a prop's ground contact is
centred at (32, 48) of its cell, the Sprite2D sits on the footprint centre
with offset (0, -16). props/Sprites/Props.png is NOT touched.

STORY_PROPS (name -> frame, solid, width_in_tiles, flat) is the single
source of truth: build_story_maps.py imports it. GENERATED output: edit
this script, never the PNG.

    py tools/story_build/build_story_props.py           # write the sheet
    py tools/story_build/build_story_props.py --check   # exit 1 if stale
"""
from __future__ import annotations

import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "art_build"))
from pixrig import Mat, Rig, m_ellipse, m_line, m_poly, m_rect  # noqa: E402
from PIL import Image  # noqa: E402

OUT_PATH = os.path.join(ROOT, "story", "props", "StoryProps.png")
OUT = "#150918"

STORY_PROPS = {
    "reed_hut":     (0, True, 2, False),
    "cottage":      (1, True, 2, False),
    "cottage_blue": (2, True, 2, False),
    "well_dry":     (3, True, 1, False),
    "well_full":    (4, True, 1, False),
    "stall":        (5, True, 2, False),
    "fence":        (6, True, 1, False),
    "signpost":     (7, True, 1, False),
    "field":        (8, False, 2, True),
    "hay":          (9, True, 1, False),
    "cart":         (10, True, 2, False),
    "dead_tree":    (11, True, 1, False),
    "reeds":        (12, False, 1, False),
    "inn":          (13, True, 2, False),
    "dry_bush":     (14, False, 1, False),
    "pebbles":      (15, False, 1, True),
    "pine":         (16, True, 1, False),
    "bush_dark":    (17, False, 1, False),
    "log":          (18, True, 2, False),
    "toadstools":   (19, False, 1, True),
    "stones":       (20, False, 1, True),
    "frame":        (21, True, 2, False),
    "kingdom_flag": (22, True, 1, False),
    "mud_pool":     (23, False, 2, True),
    "podium":       (24, True, 2, False),
    "iron_gate":    (25, True, 2, False),
    "tower":        (26, True, 2, False),
    "pond":         (27, True, 2, True),
    "bench":        (28, True, 1, False),
    "lantern":      (29, True, 1, False),
    "goat":         (30, False, 1, False),
    "hall":         (31, True, 2, False),
    "school":       (32, True, 2, False),
    "farm_house":   (33, True, 2, False),
    "wall_piece":   (34, True, 2, False),
    "market_sq":    (35, False, 2, True),
    "crate":        (36, True, 1, False),
    "throne":       (37, True, 1, False),
}

REED = Mat("#d8c070", "#a8904a", "#6e5c2c")
MUD = Mat("#9a7a52", "#76583a", "#4c3824")
THATCH = Mat("#e2c46a", "#b8963e", "#7a6026")
PLASTER = Mat("#f0e4c8", "#c8b894", "#8e7e5e")
ROOF_R = Mat("#d0604a", "#a03e32", "#6a2620")
ROOF_B = Mat("#6a8ad0", "#4a62a2", "#2e3e6e")
WOOD = Mat("#b07a44", "#7c552e", "#4e341b")
DARKWOOD = Mat("#7c552e", "#5a3c20", "#36230f")
STONE = Mat("#bcbab0", "#8a887e", "#57564f")
WATER = Mat("#8ad0f0", "#4a96d0", "#2e5e9e")
LEAF = Mat("#a2d050", "#5e9e36", "#2e5e22")
PINE = Mat("#5a9a6a", "#3a6e4a", "#1e4430")
DRY = Mat("#c8a868", "#9a7c44", "#6a5028")
CLOTH_R = Mat("#e07060", "#b0483e", "#7a2a26")
CLOTH_G = Mat("#e8d070", "#c0a040", "#806a26")
IRON = Mat("#9ea4aa", "#6e7278", "#44474c")
GOLD = Mat("#ffe27a", "#eeb52f", "#a8781e")
FIRE = Mat("#ffe27a", "#ff9a2e", "#cc4a1e")
WHITE = Mat("#ffffff", "#dcdcd4", "#a8a89e")
GRASS = Mat("#8ac850", "#5e9e36", "#3e7426")
SOIL = Mat("#8e6a44", "#6a4c2e", "#46301c")
PURPLE = Mat("#b08ae0", "#8460b8", "#58407e")


def house(r, roof, wall, door=WOOD):
    r.part(m_rect(10, 30, 54, 55), wall)
    r.part(m_poly([(4, 32), (32, 10), (60, 32)]), roof, shade="round")
    r.part(m_rect(28, 40, 36, 55), door)
    r.part(m_rect(14, 36, 22, 43), WATER, tone="hi")
    r.part(m_rect(42, 36, 50, 43), WATER, tone="hi")


def reed_hut(r):
    r.part(m_poly([(8, 55), (12, 32), (52, 32), (56, 55)]), MUD)
    r.part(m_poly([(4, 34), (32, 8), (60, 34)]), THATCH, shade="round")
    for x in range(10, 56, 6):
        r.dot(m_line(x, 33, x + 2, 26), THATCH.lo)
    r.part(m_rect(27, 42, 37, 55), DARKWOOD)


def cottage(r):
    house(r, ROOF_R, PLASTER)


def cottage_blue(r):
    house(r, ROOF_B, PLASTER)


def well_dry(r):
    r.part(m_ellipse(32, 46, 13, 8), STONE, shade="round")
    r.part(m_ellipse(32, 44, 9, 4), MUD, tone="lo")
    r.part(m_rect(19, 22, 21, 44) | m_rect(43, 22, 45, 44), WOOD)
    r.part(m_poly([(16, 24), (32, 14), (48, 24)]), ROOF_R)
    r.part(m_line(32, 24, 32, 36), DARKWOOD)


def well_full(r):
    well_dry(r)
    r.part(m_ellipse(32, 44, 9, 4), WATER, tone="hi")


def stall(r):
    r.part(m_rect(8, 38, 56, 54), WOOD)
    r.part(m_rect(10, 14, 12, 40) | m_rect(52, 14, 54, 40), WOOD)
    awning = m_poly([(4, 22), (8, 12), (56, 12), (60, 22)])
    r.part(awning, CLOTH_R)
    for x in (16, 28, 40, 52):
        r.dot(m_rect(x, 13, x + 5, 21), CLOTH_G.mid)
    for (x, c) in ((18, CLOTH_R), (30, CLOTH_G), (42, LEAF)):
        r.part(m_ellipse(x, 37, 4, 3), c)


def fence(r):
    r.part(m_rect(4, 40, 60, 42) | m_rect(4, 47, 60, 49), WOOD)
    for x in (8, 22, 36, 50):
        r.part(m_rect(x, 34, x + 4, 55), WOOD)


def signpost(r):
    r.part(m_rect(30, 26, 34, 55), WOOD)
    r.part(m_poly([(16, 22), (44, 22), (50, 28), (44, 34), (16, 34)]), WOOD, tone="hi")
    r.dot(m_line(20, 28, 40, 28), DARKWOOD.lo)


def field(r):
    for y in range(36, 62, 6):
        r.part(m_rect(4, y, 60, y + 3), SOIL, sep=False)
        for x in range(8, 58, 8):
            r.part(m_line(x, y + 1, x + 1, y - 3), GRASS, sep=False)


def hay(r):
    r.part(m_ellipse(32, 44, 16, 11), THATCH, shade="round")
    r.dot(m_line(20, 40, 44, 40) | m_line(18, 46, 46, 46), THATCH.lo)


def cart(r):
    r.part(m_rect(8, 30, 50, 44), WOOD)
    r.part(m_line(50, 38, 62, 30, 2), DARKWOOD)
    r.part(m_ellipse(18, 48, 7, 7), DARKWOOD)
    r.part(m_ellipse(42, 48, 7, 7), DARKWOOD)
    r.dot(m_ellipse(18, 48, 2, 2) | m_ellipse(42, 48, 2, 2), IRON.mid)


def dead_tree(r):
    r.part(m_rect(29, 30, 35, 55), DRY)
    r.part(m_line(32, 32, 20, 16, 3) | m_line(32, 28, 44, 12, 3) | m_line(24, 22, 16, 20, 2), DRY)


def reeds(r):
    pts = set()
    for k, x in enumerate(range(20, 46, 3)):
        pts |= m_line(x, 55, x + (k % 3) - 1, 28 + (k * 7) % 10)
    r.part(pts, REED)
    for x in (24, 33, 41):
        r.part(m_ellipse(x, 30 + x % 5, 1, 3), DARKWOOD)


def inn(r):
    house(r, ROOF_R, PLASTER)
    r.part(m_rect(44, 18, 58, 26), WOOD, tone="hi")
    r.dot(m_rect(48, 20, 54, 24), GOLD.mid)


def dry_bush(r):
    r.part(m_ellipse(32, 46, 12, 8), DRY, shade="round")


def pebbles(r):
    for (x, y, a, b) in ((24, 48, 3, 2), (36, 52, 4, 2), (42, 44, 2, 2), (30, 42, 2, 1)):
        r.part(m_ellipse(x, y, a, b), STONE)


def pine(r):
    r.part(m_rect(30, 46, 34, 55), WOOD)
    for (y, w) in ((12, 8), (22, 12), (32, 16)):
        r.part(m_poly([(32, y - 8), (32 + w, y + 12), (32 - w, y + 12)]), PINE)


def bush_dark(r):
    r.part(m_ellipse(32, 44, 14, 10), PINE, shade="round")


def log(r):
    r.part(m_rect(6, 40, 56, 52), WOOD)
    r.part(m_ellipse(56, 46, 4, 6), WOOD, tone="hi")
    r.dot(m_line(10, 44, 52, 44), WOOD.lo)


def toadstools(r):
    for (x, y, s) in ((24, 48, 4), (34, 52, 3), (42, 46, 3)):
        r.part(m_rect(x - 1, y, x + 1, y + 4), WHITE)
        r.part({p for p in m_ellipse(x, y, s + 1, s) if p[1] <= y}, CLOTH_R)


def stones(r):
    for (x0, y0, x1, y1) in ((10, 36, 28, 46), (32, 34, 52, 44), (14, 50, 34, 60), (38, 48, 54, 60)):
        r.part(m_rect(x0, y0, x1, y1) - {(x0, y0), (x1, y0), (x0, y1), (x1, y1)}, STONE, sep=False)


def frame(r):
    for x in (10, 30, 52):
        r.part(m_rect(x, 18, x + 3, 55), WOOD)
    r.part(m_rect(8, 18, 56, 21), WOOD)
    r.part(m_line(12, 54, 52, 22), WOOD, tone="lo")


def kingdom_flag(r):
    r.part(m_rect(23, 8, 25, 55), WOOD)
    r.part(m_poly([(26, 10), (48, 14), (26, 26)]), PURPLE)
    r.dot(m_ellipse(33, 16, 2, 2), GOLD.hi)


def mud_pool(r):
    r.part(m_ellipse(32, 48, 26, 10), MUD, sep=False)
    r.part(m_ellipse(26, 46, 10, 4), MUD, tone="lo", sep=False)


def podium(r):
    r.part(m_rect(8, 36, 56, 55), STONE)
    r.part(m_rect(14, 30, 50, 36), STONE, tone="hi")
    r.part(m_rect(28, 10, 30, 30), WOOD)
    r.part(m_poly([(31, 12), (46, 15), (31, 20)]), PURPLE)


def iron_gate(r):
    r.part(m_rect(4, 12, 14, 55) | m_rect(50, 12, 60, 55), STONE)
    for x in range(16, 50, 6):
        r.part(m_rect(x, 18, x + 2, 55), IRON)
    r.part(m_rect(14, 18, 50, 21), IRON)


def tower(r):
    r.part(m_rect(14, 14, 50, 55), STONE)
    for x in (14, 26, 38, 46):
        r.part(m_rect(x, 8, x + 4, 14), STONE)
    r.part(m_rect(28, 40, 36, 55), DARKWOOD)
    r.part(m_rect(29, 22, 35, 30), FIRE, tone="hi")


def pond(r):
    r.part(m_ellipse(32, 46, 27, 13), WATER, sep=False)
    r.dot(m_line(20, 42, 28, 42) | m_line(36, 50, 44, 50), WATER.hi)


def bench(r):
    r.part(m_rect(12, 40, 52, 44), WOOD)
    r.part(m_rect(14, 44, 17, 54) | m_rect(47, 44, 50, 54), WOOD)
    r.part(m_rect(12, 32, 52, 35), WOOD, tone="hi")


def lantern(r):
    r.part(m_rect(30, 22, 33, 55), IRON)
    r.part(m_rect(26, 12, 37, 23), IRON)
    r.part(m_rect(28, 14, 35, 21), FIRE, tone="hi")


def goat(r):
    r.part(m_ellipse(30, 44, 13, 7), WHITE, shade="round")
    r.part(m_ellipse(44, 36, 6, 5), WHITE)
    r.part(m_rect(20, 48, 22, 56) | m_rect(36, 48, 38, 56), WHITE, tone="lo")
    r.part(m_line(42, 31, 40, 26) | m_line(46, 31, 48, 26), DRY)
    r.dot({(45, 35)}, "#222034")


def hall(r):
    r.part(m_rect(6, 26, 58, 55), STONE)
    r.part(m_poly([(2, 28), (32, 6), (62, 28)]), PURPLE, shade="round")
    for x in (12, 24, 38, 50):
        r.part(m_rect(x, 30, x + 3, 55), WHITE)
    r.part(m_rect(28, 40, 36, 55), DARKWOOD)


def school(r):
    house(r, PURPLE, PLASTER)
    r.part(m_rect(31, 2, 33, 12), WOOD)
    r.part(m_poly([(34, 3), (42, 6), (34, 9)]), CLOTH_R)


def farm_house(r):
    house(r, ROOF_R, WOOD)


def wall_piece(r):
    r.part(m_rect(2, 26, 62, 55), STONE)
    for x in range(2, 62, 10):
        r.part(m_rect(x, 20, x + 6, 26), STONE)
    r.dot(m_line(2, 38, 62, 38) | m_line(2, 47, 62, 47), STONE.lo)


def market_sq(r):
    for (x0, y0, x1, y1) in ((4, 34, 30, 46), (32, 34, 60, 46), (4, 48, 22, 60), (24, 48, 44, 60), (46, 48, 60, 60)):
        r.part(m_rect(x0, y0, x1, y1) - {(x0, y0), (x1, y0), (x0, y1), (x1, y1)}, STONE, sep=False)


def crate(r):
    r.part(m_rect(20, 32, 44, 54), WOOD)
    r.dot(m_line(20, 32, 44, 54) | m_line(20, 54, 44, 32), WOOD.lo)


def throne(r):
    r.part(m_rect(18, 14, 46, 54), GOLD)
    r.part(m_rect(22, 34, 42, 46), PURPLE)
    r.part(m_poly([(18, 14), (24, 6), (32, 12), (40, 6), (46, 14)]), GOLD, tone="hi")


DRAW = {name: globals()[name] for name in STORY_PROPS}


def build() -> Image.Image:
    out = Image.new("RGBA", (1024, 192), (0, 0, 0, 0))
    for name, (frame_i, *_rest) in STORY_PROPS.items():
        r = Rig(64, 64, OUT)
        DRAW[name](r)
        out.paste(r.render(), ((frame_i % 16) * 64, (frame_i // 16) * 64))
    return out


def png_bytes(img: Image.Image) -> bytes:
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return buf.getvalue()


if __name__ == "__main__":
    data = png_bytes(build())
    if "--check" in sys.argv:
        ok = os.path.exists(OUT_PATH) and open(OUT_PATH, "rb").read() == data
        print("ok" if ok else "stale: StoryProps.png")
        sys.exit(0 if ok else 1)
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    with open(OUT_PATH, "wb") as f:
        f.write(data)
    print("wrote", os.path.relpath(OUT_PATH, ROOT))
