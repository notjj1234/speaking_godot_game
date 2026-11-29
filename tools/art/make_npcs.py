"""Hero-style NPCs: fixed looks rendered with the hero's look pipeline.

For each NPC in look_data.NPC_LOOKS this writes
  npc/sprites/hero_style/<id>.png          1024x192, the hero's 16x3 grid
  npc/sprites/portraits/<id>_portrait.png  400x148, 4 frames of 100x148
The portrait is the NPC's head and shoulders from frame 0 at 3x on a card
like the other portraits. DialogSystem cycles its frames while she talks:
0 neutral, 1 mouth open, 2 blink, 3 big smile.

Run from tools/art:  python make_npcs.py   (never touches the hero's PNGs)
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

import make_looks as M
import look_body
import look_data

OUT_SHEETS = M.ROOT / "npc/sprites/hero_style"
OUT_PORTRAITS = M.ROOT / "npc/sprites/portraits"
CARD_W, CARD_H = 100, 148
CROP = (16, 3, 48, 46)  # head + shoulders in frame 0 (32x43 -> 96x129)
SCALE = 3
MOUTH = [(31, 25), (32, 25)]
SMILE = [(30, 24), (31, 25), (32, 25), (33, 24)]


def _expression(slots0, kind: str):
	"""A copy of frame 0's slots with the face changed."""
	s = [row[:] for row in slots0]
	if kind == "talk":
		for x, y in MOUTH:
			s[y][x] = M.S_OUTLINE
	elif kind == "blink":
		for y in range(M.FW):
			for x in range(M.FW):
				if s[y][x] in (M.S_IRIS, M.S_EYE_WHITE):
					s[y][x] = M.S_OUTLINE
				elif s[y][x] == M.S_OUTLINE and 20 <= y <= 23 and 28 <= x <= 35 and y == 23:
					s[y][x] = M.S_SKIN + 2  # the lower lid goes: a closed eye is one line
	elif kind == "smile":
		for x, y in SMILE:
			if s[y][x] != look_body.LIPSTICK:  # her lips stay pink, the corners lift
				s[y][x] = M.S_OUTLINE
	return s


def _card(bg: tuple[int, int, int]) -> Image.Image:
	im = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
	px = im.load()
	o = M.rgb(M.OUTLINE) + (255,)
	top = tuple(min(255, c + 40) for c in bg) + (255,)
	for y in range(CARD_H):
		t = y / (CARD_H - 1)
		col = tuple(int(top[i] * (1 - t) + bg[i] * t) for i in range(3)) + (255,)
		for x in range(CARD_W):
			# Rounded corners (radius 6) and a 2 px outline.
			cx = min(x, CARD_W - 1 - x)
			cy = min(y, CARD_H - 1 - y)
			if cx < 6 and cy < 6 and (6 - cx) ** 2 + (6 - cy) ** 2 > 36:
				continue
			edge = cx < 2 or cy < 2 or (cx < 6 and cy < 6 and (6 - cx) ** 2 + (6 - cy) ** 2 > 20)
			px[x, y] = o if edge else col
	return im


def portrait(look: dict, maps, ovs, bg: tuple[int, int, int]) -> Image.Image:
	"""400x148: four expressions of the NPC's frame-0 head and shoulders."""
	pal = M.palette_for(look)
	for i, h in enumerate(M.FIXED_COLORS):
		pal[M.S_FIXED + i] = h
	# The same layers as the sheet (M.render_look): her own body and head.
	girl = look.get("body") == "girl"
	sid = look.get("style", "mop")
	body = maps.get(sid + M.GIRL) if girl and (sid + M.GIRL) in maps else maps.get(sid, maps["mop"])
	layers = []
	for cat in M.OVERLAY_ORDER:
		iid = look.get(cat, "none")
		items = ovs.get(cat, {})
		if girl and (iid + M.GIRL) in items:
			layers.append((cat, items[iid + M.GIRL][1]))
		elif iid in items:
			layers.append((cat, items[iid][1]))
	sheet = Image.new("RGBA", (CARD_W * 4, CARD_H), (0, 0, 0, 0))
	for i, kind in enumerate(("neutral", "talk", "blink", "smile")):
		face = [_expression(body[0], kind) if f == 0 else body[f] for f in range(M.FRAMES)]
		full = M.composite(face, layers, pal)
		bust = full.crop(CROP).resize(((CROP[2] - CROP[0]) * SCALE, (CROP[3] - CROP[1]) * SCALE), Image.NEAREST)
		card = _card(bg)
		mask = Image.new("RGBA", card.size, (0, 0, 0, 0))
		mask.alpha_composite(bust, ((CARD_W - bust.width) // 2, CARD_H - bust.height - 2))
		# Keep the bust inside the card's border.
		inner = card.copy()
		inner.alpha_composite(mask)
		cp, ip = card.load(), inner.load()
		for y in range(CARD_H):
			for x in range(CARD_W):
				if cp[x, y][3] and cp[x, y][:3] != M.rgb(M.OUTLINE):
					cp[x, y] = ip[x, y]
		sheet.alpha_composite(card, (i * CARD_W, 0))
	return sheet


def main() -> int:
	import look_overlays
	M.FIXED_COLORS = list(look_overlays.FIXED_COLORS)
	frames = M.load_frames()
	mop = M.label(frames)
	maps = M.style_maps(frames, mop)
	ovs = M.overlay_maps(frames, mop, maps)
	OUT_SHEETS.mkdir(parents=True, exist_ok=True)
	OUT_PORTRAITS.mkdir(parents=True, exist_ok=True)
	for nid, _name, look, bg in look_data.NPC_LOOKS:
		M.render_look(look, maps, ovs).save(OUT_SHEETS / ("%s.png" % nid))
		portrait(look, maps, ovs, M.rgb(bg)).save(OUT_PORTRAITS / ("%s_portrait.png" % nid))
		print("wrote", nid)
	return 0


if __name__ == "__main__":
	sys.exit(main())
