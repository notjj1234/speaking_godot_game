"""Erase the sword drawn into the hero's sprite sheet.

PlayerSprite02.png has a sword baked into it: a sheathed sword on his back in
every pose and the blade in his hand in the attack frames. Weapons are now a
separate sprite (player/Scripts/player_weapon.gd), so this writes
PlayerSprite03.png with the sword removed. 02 is left untouched.

Each frame lists line segments (frame pixel coords) covering the sword. Inside
a segment's band, only sword-palette pixels are erased. Erased pixels that sit
inside the body are refilled from the surrounding colours; the rest become
transparent and the body edge next to them gets an outline again.

    python tools/art/strip_baked_sword.py [--preview out.png]
"""
import math
import sys
from collections import Counter
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "player/Sprites/PlayerSprite02.png"
DST = ROOT / "player/Sprites/PlayerSprite03.png"
FW = 64
COLS = 16

OUTLINE = (0x15, 0x09, 0x18)
STEEL = {(0x9b, 0xad, 0xb7), (0xc7, 0xd1, 0xd7), (0xff, 0xff, 0xff), (0x88, 0x94, 0x9a),
         (0x69, 0x6a, 0x6a), (0x51, 0x54, 0x54)}
SHEATH = {(0x3d, 0x20, 0x24), (0x66, 0x39, 0x31), (0x8f, 0x56, 0x3b)}
OUTLINES = {OUTLINE}

# (x0, y0, x1, y1, radius, palette) - palette "sheath" erases steel + leather,
# "blade" erases steel only (so the brown hand holding it survives).
DOWN = [(45.5, 12.5, 43, 25.5, 2.0, "sheath")]
SIDE = [(20.5, 15, 23.5, 28, 2.0, "sheath")]
UP = [(46, 13.5, 33.5, 39.5, 2.2, "sheath"), (41, 24, 45.5, 24, 1.3, "sheath")]
UP_ATTACK = [(41.5, 24, 34, 40.5, 2.2, "sheath")]

SEGMENTS = {
	21: [(54.5, 15.5, 42, 29, 2.6, "blade"), (40, 27.5, 44, 31.5, 1.2, "blade")],
	22: [(26.5, 38, 57.5, 38, 2.6, "blade")],
	23: [(16.5, 39.5, 16.5, 61, 2.6, "blade")],
	24: UP_ATTACK + [(53.5, 10.5, 42.5, 23.5, 2.6, "blade")],
	25: UP_ATTACK + [(41, 21.5, 52.5, 21.5, 2.6, "blade")],
	26: UP_ATTACK + [(19.5, 9, 19.5, 28, 2.6, "blade")],
	27: [(42.5, 9.5, 42.5, 28.5, 2.6, "blade"), (39.5, 28.5, 46.5, 28.5, 1.0, "blade")],
	28: [(53, 22.5, 39.5, 37, 2.6, "blade")],
	29: [(40.5, 38.5, 57, 38.5, 2.6, "blade"), (39.5, 34.5, 39.5, 41.5, 1.0, "blade")],
}
GROUPS = {"down": [0, 1, 2, 9, 10, 11, 12, 30], "side": [6, 7, 8, 17, 18, 19, 20, 32],
          "up": [3, 4, 5, 13, 14, 15, 16, 31]}
GROUP_SEGS = {"down": DOWN, "side": SIDE, "up": UP}
REF = {"down": 0, "side": 6, "up": 3}
SEAM = (0x3d, 0x20, 0x24)  # only appears on the sheath: used to find walk-frame bob


def _dist(px, py, x0, y0, x1, y1):
	dx, dy = x1 - x0, y1 - y0
	l2 = dx * dx + dy * dy
	t = 0.0 if l2 == 0 else max(0.0, min(1.0, ((px - x0) * dx + (py - y0) * dy) / l2))
	cx, cy = x0 + t * dx, y0 + t * dy
	return math.hypot(px - cx, py - cy)


def _seam_box(px, f):
	x0, y0 = (f % COLS) * FW, (f // COLS) * FW
	pts = [(x, y) for y in range(FW) for x in range(FW)
	       if px[x0 + x, y0 + y][3] and px[x0 + x, y0 + y][:3] == SEAM]
	if not pts:
		return None
	return min(p[0] for p in pts), min(p[1] for p in pts)


def segments_for(px, f):
	if f in SEGMENTS:
		return SEGMENTS[f]
	for g, frames in GROUPS.items():
		if f in frames:
			ref, cur = _seam_box(px, REF[g]), _seam_box(px, f)
			ox, oy = (0, 0) if not ref or not cur else (cur[0] - ref[0], cur[1] - ref[1])
			return [(a + ox, b + oy, c + ox, d + oy, r, pal) for a, b, c, d, r, pal in GROUP_SEGS[g]]
	return []


def strip_frame(px, f, segs):
	bx, by = (f % COLS) * FW, (f // COLS) * FW
	erased = set()
	for y in range(FW):
		for x in range(FW):
			p = px[bx + x, by + y]
			if not p[3]:
				continue
			for x0, y0, x1, y1, r, pal in segs:
				if _dist(x + 0.5, y + 0.5, x0, y0, x1, y1) > r:
					continue
				kill = STEEL | OUTLINES | (SHEATH if pal == "sheath" else set())
				if p[:3] in kill:
					erased.add((x, y))
				break
	if not erased:
		return
	for x, y in erased:
		px[bx + x, by + y] = (0, 0, 0, 0)

	def solid(x, y):
		return 0 <= x < FW and 0 <= y < FW and (x, y) not in erased and px[bx + x, by + y][3] > 0

	# Inside the body: body pixels on both sides in at least two of the four
	# directions (the sword's own axis is all hole, so it never counts).
	def inside(x, y):
		hits = 0
		for dx, dy in ((1, 0), (0, 1), (1, 1), (1, -1)):
			a = any(solid(x + dx * k, y + dy * k) for k in range(1, 8))
			b = any(solid(x - dx * k, y - dy * k) for k in range(1, 8))
			hits += 1 if a and b else 0
		return hits >= 2

	fill = [p for p in erased if inside(*p)]
	todo = set(fill)
	filled = {}
	for _ in range(12):
		if not todo:
			break
		nxt = set()
		for x, y in todo:
			votes = Counter()
			for dx in (-1, 0, 1):
				for dy in (-1, 0, 1):
					if dx == 0 and dy == 0:
						continue
					q = (x + dx, y + dy)
					if q in filled:
						votes[filled[q]] += 1
					elif solid(*q):
						c = px[bx + q[0], by + q[1]][:3]
						votes[c] += 1 if c in OUTLINES else 2
			body = Counter({c: n for c, n in votes.items() if c not in OUTLINES}) or votes
			if body:
				filled[(x, y)] = body.most_common(1)[0][0]
			else:
				nxt.add((x, y))
		todo = nxt
	for (x, y), c in filled.items():
		px[bx + x, by + y] = c + (255,)

	# Re-outline body pixels left touching the hole.
	gone = erased - set(filled)
	edge = set()
	for x, y in gone:
		for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
			q = (x + dx, y + dy)
			if 0 <= q[0] < FW and 0 <= q[1] < FW and q not in gone:
				p = px[bx + q[0], by + q[1]]
				if p[3] and p[:3] not in OUTLINES:
					edge.add(q)
	for x, y in edge:
		px[bx + x, by + y] = OUTLINE + (255,)


def strip(src=SRC):
	im = Image.open(src).convert("RGBA")
	px = im.load()
	frames = (im.width // FW) * (im.height // FW)
	plan = {f: segments_for(px, f) for f in range(frames)}
	for f, segs in plan.items():
		strip_frame(px, f, segs)
	return im


def preview(before, after, out, frames=range(33), scale=4):
	cols = 11
	rows = math.ceil(len(frames) / cols)
	sheet = Image.new("RGBA", (cols * FW * scale, rows * FW * 2 * scale), (70, 70, 100, 255))
	for i, f in enumerate(frames):
		x0, y0 = (f % COLS) * FW, (f // COLS) * FW
		for k, im in enumerate((before, after)):
			c = im.crop((x0, y0, x0 + FW, y0 + FW)).resize((FW * scale, FW * scale), Image.NEAREST)
			bg = Image.new("RGBA", c.size, (70, 70, 100, 255))
			bg.alpha_composite(c)
			sheet.paste(bg, ((i % cols) * FW * scale, ((i // cols) * 2 + k) * FW * scale))
	sheet.save(out)


if __name__ == "__main__":
	result = strip()
	result.save(DST)
	print("✅ wrote", DST)
	if "--preview" in sys.argv:
		preview(Image.open(SRC).convert("RGBA"), result, sys.argv[sys.argv.index("--preview") + 1])
