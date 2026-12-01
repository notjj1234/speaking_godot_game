"""build_story_bosses.py — story mode's six bosses (docs/story_mode/PLAN.md §5, milestone 10).

Story battles and the overworld only ever show a monster's front frame, so
each story boss is ONE 128 px frame: a horde boss's frame 0, recoloured
(hue / saturation / value moved per boss; the 1 px outline kept), plus the
story boss's own mark drawn on with the pixel rig: the Tollmaster's coin
sack, the Rootkeeper's leaf crown and roots, the Flood Crown's wave crown and
drops, the Bone Champion's plume, Sable's cape and the Marshal's iron crown.

Writes story/monsters/<id>.png (128x128). GENERATED: edit this script, never
the PNGs. The horde boss sheets are read, never written.

    py tools/story_build/build_story_bosses.py            # write all six
    py tools/story_build/build_story_bosses.py --check    # exit 1 if stale
    py tools/story_build/build_story_bosses.py --preview out.png
"""
from __future__ import annotations

import colorsys
import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "art_build"))
from pixrig import Mat, Rig, m_ellipse, m_line, m_poly, m_rect  # noqa: E402
from PIL import Image  # noqa: E402

OUT_DIR = os.path.join(ROOT, "story", "monsters")
CELL = 128
OUTLINE = (0x15, 0x09, 0x18)

GOLD = Mat("#ffe27a", "#eeb52f", "#a8781e")
LEAF = Mat("#a2d050", "#5e9e36", "#2e5e22")
BARK = Mat("#8e5e38", "#654227", "#3e2717")
WATER = Mat("#cfeeff", "#6ab4f0", "#2e6eb8")
PLUME = Mat("#f0605a", "#c23434", "#7a1c22")
SACK = Mat("#c8a868", "#9a7c44", "#6a5028")
CAPE = Mat("#9a5ad0", "#6a3a9e", "#3e2266")
IRON = Mat("#b8bec4", "#7e848a", "#4a4e54")
RUBY = Mat("#ff7a8a", "#d02a44", "#7a1226")

# id: (source sheet, hframes, (hue shift 0-1, sat mult, val mult))
BOSSES = {
    "tollmaster": ("enemies/bosses/orc_warlord.png", 8, (0.10, 0.9, 1.05)),
    "rootkeeper": ("enemies/bosses/slime_king.png", 16, (-0.42, 0.75, 0.85)),
    "flood_crown": ("enemies/bosses/slime_king.png", 16, (-0.15, 1.1, 1.05)),
    "bone_champion": ("enemies/bosses/bone_captain.png", 8, (0.08, 1.2, 1.0)),
    "sable": ("enemies/bosses/frost_bandit.png", 8, (0.25, 0.6, 0.7)),
    "varl": ("enemies/bosses/orc_warlord.png", 8, (0.0, 0.25, 0.8)),
}


def frame0(path: str, hframes: int) -> Image.Image:
    src = Image.open(os.path.join(ROOT, path)).convert("RGBA")
    return src.crop((0, 0, src.width // hframes, src.width // hframes))


def recolour(img: Image.Image, shift) -> Image.Image:
    dh, sm, vm = shift
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0 or (r, g, b) == OUTLINE:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            h = (h + dh) % 1.0
            s = max(0.0, min(1.0, s * sm))
            v = max(0.0, min(1.0, v * vm))
            nr, ng, nb = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    return out


def bbox(img: Image.Image):
    return img.getbbox() or (0, 0, CELL, CELL)


def mark(boss_id: str, box) -> Image.Image:
    x0, y0, x1, y1 = box
    cx = (x0 + x1) // 2
    r = Rig(CELL, CELL, "#150918")
    if boss_id == "tollmaster":
        r.part(m_ellipse(x1 - 10, y1 - 22, 10, 9), SACK, shade="round")
        r.part(m_rect(x1 - 13, y1 - 33, x1 - 7, y1 - 30), SACK, tone="lo")
        for i, (dx, dy) in enumerate(((-4, -22), (2, -24), (-1, -18))):
            r.part(m_ellipse(x1 - 10 + dx, y1 + dy, 2, 2), GOLD)
    elif boss_id == "rootkeeper":
        for dx in (-14, -6, 4, 12):
            r.part(m_poly([(cx + dx - 3, y0 + 6), (cx + dx, y0 - 4), (cx + dx + 3, y0 + 6)]), LEAF)
        for dx in (-20, 20):
            r.part(m_line(cx + dx, y1 - 4, cx + dx * 1.4, y1 + 2, 2), BARK)
    elif boss_id == "flood_crown":
        for dx in (-12, 0, 12):
            r.part(m_poly([(cx + dx - 5, y0 + 6), (cx + dx, y0 - 5), (cx + dx + 5, y0 + 6)]), WATER, rim=True)
        for (dx, dy) in ((-26, 10), (24, 18), (-20, 30)):
            r.part(m_ellipse(cx + dx, y0 + dy, 2, 3), WATER)
    elif boss_id == "bone_champion":
        r.part(m_poly([(cx - 2, y0 + 4), (cx + 4, y0 - 10), (cx + 14, y0 - 6), (cx + 6, y0 + 4)]), PLUME, shade="round")
    elif boss_id == "sable":
        r.part(m_poly([(x0 + 4, y0 + 30), (x1 - 4, y0 + 30), (x1 + 2, y1 - 4), (x0 - 2, y1 - 4)]), CAPE)
        r.part(m_ellipse(cx, y0 + 30, 3, 3), RUBY)
    elif boss_id == "varl":
        base = y0 + 2
        r.part(m_rect(cx - 14, base, cx + 14, base + 5), IRON)
        for dx in (-12, -4, 4, 12):
            r.part(m_poly([(cx + dx - 3, base), (cx + dx, base - 9), (cx + dx + 3, base)]), IRON)
        r.part(m_ellipse(cx, base + 2, 2, 2), RUBY)
    return r.render()


def build(boss_id: str) -> Image.Image:
    path, hframes, shift = BOSSES[boss_id]
    body = recolour(frame0(path, hframes), shift)
    over = mark(boss_id, bbox(body))
    out = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    if boss_id == "sable":
        out.alpha_composite(over)  # the cape hangs behind
        out.alpha_composite(body)
    else:
        out.alpha_composite(body)
        out.alpha_composite(over)
    return out


def png(img: Image.Image) -> bytes:
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return buf.getvalue()


def main() -> int:
    check = "--check" in sys.argv
    if "--preview" in sys.argv:
        dst = sys.argv[sys.argv.index("--preview") + 1]
        sheet = Image.new("RGBA", (CELL * len(BOSSES), CELL), (90, 130, 80, 255))
        for i, b in enumerate(BOSSES):
            sheet.alpha_composite(build(b), (i * CELL, 0))
        sheet.save(dst)
        print("preview", dst)
        return 0
    os.makedirs(OUT_DIR, exist_ok=True)
    stale = []
    for b in BOSSES:
        data = png(build(b))
        path = os.path.join(OUT_DIR, b + ".png")
        if check:
            if not os.path.exists(path) or open(path, "rb").read() != data:
                stale.append(b)
        else:
            open(path, "wb").write(data)
    if check:
        print("stale: " + ", ".join(stale) if stale else "ok: story bosses up to date")
        return 1 if stale else 0
    print("wrote", len(BOSSES), "story bosses")
    return 0


if __name__ == "__main__":
    sys.exit(main())
