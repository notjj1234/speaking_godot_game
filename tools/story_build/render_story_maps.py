"""render_story_maps.py — preview PNGs of the story regions (tiles + props,
entities as labelled dots). Writes tools/story_build/preview/<id>.png.

    py tools/story_build/render_story_maps.py [id ...]
"""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_story_maps as B  # noqa: E402

ROOT = B.ROOT
TILES = Image.open(os.path.join(ROOT, "tile_maps", "sprites", "Grass-01.png")).convert("RGBA")
PROPS = Image.open(os.path.join(ROOT, "props", "Sprites", "Props.png")).convert("RGBA")
STORY = Image.open(os.path.join(ROOT, "story", "props", "StoryProps.png")).convert("RGBA")
COLORS = {"npc": (80, 160, 255), "monster": (230, 60, 60), "interact": (255, 210, 60), "exit": (255, 255, 255),
          "marker": (180, 180, 180), "spawn": (60, 230, 90)}


def render(map_id):
    m = B.parse(os.path.join(B.MAPS_DIR, map_id + ".txt"))
    lay, errors = B.layout(m)
    if lay is None:
        print(map_id, errors)
        return
    ents, _ = B.entities(m, lay)
    img = Image.new("RGBA", (lay["W"] * 32, lay["H"] * 32), (0, 0, 0, 255))
    for x, y, ax, ay in lay["cells"]:
        img.alpha_composite(TILES.crop((ax * 32, ay * 32, ax * 32 + 32, ay * 32 + 32)), (x * 32, y * 32))
    tint = m["tint"]
    px = img.load()
    for yy in range(img.height):
        for xx in range(img.width):
            r, g, b, a = px[xx, yy]
            px[xx, yy] = (int(r * tint[0]), int(g * tint[1]), int(b * tint[2]), a)
    for p in sorted(lay["props"], key=lambda p: p["y"]):
        sheet = STORY if p["sheet"] == "story" else PROPS
        f = p["frame"]
        cell = sheet.crop(((f % 16) * 64, (f // 16) * 64, (f % 16) * 64 + 64, (f // 16) * 64 + 64))
        cx = p["x"] * 32 + p["w"] * 16
        top = p["y"] * 32 - (0 if p["flat"] else 16) - 32 + (32 if p["flat"] else 16)
        img.alpha_composite(cell, (int(cx - 32), int(p["y"] * 32 + (0 if p["flat"] else 16) - 48)))
    d = ImageDraw.Draw(img)
    for e in ents:
        c = COLORS.get(e["kind"], (255, 0, 255))
        if e["kind"] == "exit":
            d.rectangle([e["x"] * 32, e["y"] * 32, (e["x"] + e["w"]) * 32 - 1, (e["y"] + e["h"]) * 32 - 1], outline=c, width=2)
            continue
        x, y = e["x"] * 32 + 16, e["y"] * 32 + 16
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=c, outline=(0, 0, 0))
        d.text((x + 7, y - 6), e.get("name", e.get("encounter", e["kind"])), fill=(255, 255, 255))
    out = os.path.join(HERE, "preview")
    os.makedirs(out, exist_ok=True)
    img.save(os.path.join(out, map_id + ".png"))
    print("preview", map_id)


if __name__ == "__main__":
    ids = sys.argv[1:] or sorted(os.path.splitext(f)[0] for f in os.listdir(B.MAPS_DIR) if f.endswith(".txt"))
    for i in ids:
        render(i)
