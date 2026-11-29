"""Hairstyles for the hero's looks, built from the original mop (make_looks.py).

A style is a list of operations run on every frame's parts map:
  trim   - drop hair outside an ellipse (keeps the mop's own shading inside)
  shave  - hair inside a region becomes shaded skin (bald, mohawk sides)
  curls  - grow a scalloped ring of curls around the hair
  piece  - paste a small drawing (ponytail, buns, braids...) per facing
then the antenna strand is removed, new edges get the outline colour and
stray outline pixels are cleaned. Drawings are in frame pixels of the facing's
reference frame (0 down, 3 up, 6 side) and move with HEAD_OFFSET per frame.

Piece letters: . keep   _ clear   O outline   1-6 hair (dark -> light)
               a b c skin (dark -> light)   e face shade
"""
from __future__ import annotations

import make_looks as M

FW = M.FW
HAIR = set(range(M.S_HAIR, M.S_HAIR + 6))
CAPE = set(range(M.S_CAPE, M.S_CAPE + 3))
# A new hair / skin pixel may only replace these (never the face, eyes, shirt,
# gloves, belt or legs: arms in front of the head stay in front).
WRITABLE = {M.S_CLEAR, M.S_OUTLINE} | HAIR | CAPE
FACE = {M.S_SKIN, M.S_SKIN + 1, M.S_SKIN + 2, M.S_SKIN + 3, M.S_SKIN + 4, M.S_IRIS, M.S_EYE_WHITE}
LETTER = {"O": M.S_OUTLINE, "a": M.S_SKIN, "b": M.S_SKIN + 1, "c": M.S_SKIN + 2, "e": M.S_SKIN + 3}
for _i in range(6):
	LETTER[str(_i + 1)] = M.S_HAIR + _i

# Head geometry per facing in reference-frame pixels.
HEAD = {
	"down": {"top": 9, "bottom": 22, "left": 23, "right": 41, "cx": 32.0, "cy": 15.5},
	"up": {"top": 9, "bottom": 23, "left": 23, "right": 41, "cx": 32.0, "cy": 15.5},
	"side": {"top": 9, "bottom": 21, "left": 25, "right": 42, "cx": 33.5, "cy": 15.0},
}
NECK = {"down": 24, "up": 24, "side": 23}  # rows at or below this aren't head


def _rows(text: str) -> list[str]:
	return [r for r in text.strip("\n").split("\n")]


class Frame:
	"""One frame's slots plus what changed (for outlining)."""

	def __init__(self, slots, orig, facing: str, dy: int):
		self.s = slots
		self.orig = orig
		self.facing = facing
		self.dy = dy
		self.changed: set[tuple[int, int]] = set()

	def get(self, x, y):
		return self.s[y][x] if 0 <= x < FW and 0 <= y < FW else M.S_CLEAR

	def put(self, x, y, slot, force=False):
		if not (0 <= x < FW and 0 <= y < FW):
			return
		if not force and self.orig[y][x] not in WRITABLE:
			return
		if self.s[y][x] != slot:
			self.s[y][x] = slot
			self.changed.add((x, y))


# ------------------------------------------------------------------ operations
def op_trim(fr: Frame, spec: dict) -> None:
	"""Hair outside the ellipse (per facing: cx, cy, rx, ry) is cut away."""
	e = spec.get(fr.facing)
	if not e:
		return
	cx, cy, rx, ry = e
	cy += fr.dy
	for y in range(0, NECK[fr.facing] + fr.dy):
		for x in range(FW):
			if fr.get(x, y) in HAIR and ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 > 1.0:
				fr.put(x, y, M.S_CLEAR)


def op_shave(fr: Frame, spec: dict) -> None:
	"""Hair in the region becomes skin, lit from the top left. spec[facing] is
	a predicate (x, y) -> bool in reference coordinates, or True for all."""
	region = spec.get(fr.facing)
	if region is None:
		return
	h = HEAD[fr.facing]
	cx, cy = h["cx"], h["cy"] + fr.dy
	eye = _eye_columns(fr)
	for y in range(0, NECK[fr.facing] + fr.dy):
		for x in range(FW):
			if fr.get(x, y) not in HAIR:
				continue
			if region is not True and not region(x, y - fr.dy):
				continue
			if (x, y + 1) in eye:
				fr.put(x, y, M.S_OUTLINE)  # an eyelid where the fringe was
				continue
			edge = any(fr.get(x + ax, y + ay) in (M.S_OUTLINE, M.S_CLEAR) for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)))
			lit = (x - cx) < -1 and (y - cy) < -1 and ((x - cx) ** 2 + (y - cy) ** 2) < 30
			slot = M.S_SKIN if edge else (M.S_SKIN + 2 if lit else M.S_SKIN + 1)
			fr.put(x, y, slot)


def _eye_columns(fr: Frame) -> set[tuple[int, int]]:
	return {(x, y) for y in range(FW) for x in range(FW) if fr.get(x, y) in (M.S_IRIS, M.S_EYE_WHITE)}


def op_curls(fr: Frame, spec: dict) -> None:
	"""A scalloped ring of curls, `spec['width']` px, above row spec['to']."""
	width = spec.get("width", 2)
	to = spec.get(fr.facing, NECK[fr.facing] - 2) + fr.dy
	solid = {(x, y) for y in range(FW) for x in range(FW) if fr.get(x, y) in HAIR}
	head = {(x, y) for (x, y) in solid if y < to}
	h = HEAD[fr.facing]
	for y in range(0, to):
		for x in range(FW):
			if fr.get(x, y) in HAIR:
				continue
			if fr.orig[y][x] in FACE:
				continue
			d = min((max(abs(x - a), abs(y - b)) for (a, b) in head if abs(x - a) <= width and abs(y - b) <= width), default=99)
			if d > width:
				continue
			# Bumps: the outer ring only every other 2 px along the rim.
			if d == width and ((x + y) // 2) % 2 == 0:
				continue
			if fr.orig[y][x] in FACE or (h["left"] + 2 < x < h["right"] - 2 and y > h["bottom"] - 2 + fr.dy):
				continue
			shade = 1 if (x * 3 + y * 5) % 4 == 0 else (3 if (x + y) % 2 else 2)
			if x < h["cx"] - 2 and y < h["cy"] + fr.dy - 2 and (x + 2 * y) % 5 == 0:
				shade = 4
			fr.put(x, y, M.S_HAIR + shade)


def op_piece(fr: Frame, spec: dict) -> None:
	"""spec[facing] = list of (x0, y0, drawing)."""
	for x0, y0, text in spec.get(fr.facing, []):
		for j, row in enumerate(_rows(text)):
			for i, ch in enumerate(row):
				if ch == ".":
					continue
				x, y = x0 + i, y0 + j + fr.dy
				if ch == "_":
					if fr.get(x, y) in HAIR or fr.get(x, y) == M.S_OUTLINE:
						fr.put(x, y, M.S_CLEAR)
					continue
				fr.put(x, y, LETTER[ch])


def op_spikes(fr: Frame, spec: dict) -> None:
	"""spec[facing] = [(tip_x, tip_y, lean)]: a spike grows down from its tip,
	one px wider each side every 2 rows (shifted by `lean` px per 2 rows),
	until it sinks into the hair."""
	for tx, ty, lean in spec.get(fr.facing, []):
		ty += fr.dy
		for k in range(0, 9):
			y = ty + k
			half = min(k // 2, 2)
			cx = tx + (k // 2) * lean
			row = [fr.get(x, y) for x in range(cx - half, cx + half + 1)]
			if k > 2 and all(v in HAIR for v in row):
				break
			for x in range(cx - half, cx + half + 1):
				if fr.get(x, y) in HAIR and k > 2:
					continue
				shade = 4 if x == cx else (5 if x == cx - 1 else (1 if x == cx + half else 3))
				if k == 0:
					shade = 4
				fr.put(x, y, M.S_HAIR + shade)


def op_darken(fr: Frame, spec: dict) -> None:
	"""Hair a few shades darker (a close crop shows less shine)."""
	steps = int(spec.get("steps", 2))
	for y in range(FW):
		for x in range(FW):
			s = fr.s[y][x]
			if s in HAIR:
				fr.s[y][x] = max(M.S_HAIR, s - steps)


OPS = {"trim": op_trim, "shave": op_shave, "curls": op_curls, "piece": op_piece, "spikes": op_spikes,
	"darken": op_darken}


def _remove_strand(fr: Frame) -> None:
	top = HEAD[fr.facing]["top"] + fr.dy
	for y in range(0, top):
		for x in range(FW):
			if fr.get(x, y) in HAIR and fr.orig[y][x] in HAIR:
				fr.put(x, y, M.S_CLEAR)


def _finish(fr: Frame) -> None:
	"""Outline new edges, then drop outline pixels left floating."""
	limit = NECK[fr.facing] + fr.dy + 12
	# Where hair was cut away next to hair that stays, the cut becomes outline.
	for (x, y) in list(fr.changed):
		if fr.get(x, y) != M.S_CLEAR:
			continue
		if any(fr.get(x + ax, y + ay) not in (M.S_CLEAR, M.S_OUTLINE) for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1))):
			fr.put(x, y, M.S_OUTLINE, force=True)
	for (x, y) in list(fr.changed):
		s = fr.get(x, y)
		if s in (M.S_CLEAR, M.S_OUTLINE):
			continue
		for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
			nx, ny = x + ax, y + ay
			if 0 <= nx < FW and 0 <= ny < FW and fr.get(nx, ny) == M.S_CLEAR:
				fr.put(nx, ny, M.S_OUTLINE, force=True)
	for _ in range(2):
		for y in range(0, min(limit, FW)):
			for x in range(FW):
				if fr.get(x, y) != M.S_OUTLINE:
					continue
				near = any(fr.get(x + ax, y + ay) not in (M.S_CLEAR, M.S_OUTLINE)
					for ax in (-1, 0, 1) for ay in (-1, 0, 1) if ax or ay)
				if not near:
					fr.put(x, y, M.S_CLEAR, force=True)
	# A hair / skin pixel cut off at the frame edge keeps an outline.
	for y in range(FW):
		for x in range(FW):
			s = fr.get(x, y)
			if s in (M.S_CLEAR, M.S_OUTLINE) or (x, y) not in fr.changed:
				continue
			if x in (0, FW - 1) or y in (0, FW - 1):
				fr.put(x, y, M.S_OUTLINE, force=True)


def build_style(mop, offsets, ops: list[tuple[str, dict]]):
	"""The parts map (slots per frame) for a style."""
	out = []
	for f in range(M.FRAMES):
		slots = [row[:] for row in mop[f]]
		fr = Frame(slots, mop[f], M.FACING_OF[f], offsets[f])
		_remove_strand(fr)
		for name, spec in ops:
			OPS[name](fr, spec)
		_finish(fr)
		out.append(fr.s)
	return out


# ------------------------------------------------------------------- the styles
def _not_band(lo: int, hi: int):
	return lambda x, y: not (lo <= x <= hi)


STYLES: list[tuple[str, str, list]] = []  # (id, name, ops); "mop" is the source

STYLES.append(("short", "Short", [
	("trim", {"down": (32, 17.6, 8.3, 6.7), "up": (32, 17.6, 8.3, 7.4), "side": (33.8, 17.2, 7.8, 6.4)}),
]))

STYLES.append(("spiky", "Spiky", [
	("spikes", {
		"down": [(25, 7, -1), (29, 4, 0), (34, 4, 0), (38, 7, 1), (32, 6, 0)],
		"up": [(25, 7, -1), (29, 4, 0), (34, 4, 0), (38, 7, 1), (32, 6, 0)],
		"side": [(27, 6, -1), (31, 4, -1), (36, 4, -1), (40, 6, 0)],
	}),
]))

STYLES.append(("long", "Long", [
	("piece", {
		"down": [(20, 19, """
.2443
24543
24542
2454
2454
2442
2442
2442
.242
.242
.22
..2
"""), (40, 19, """
3442.
34542
2454
.4542
.4542
.2442
.2442
.2442
.242
.242
..22
..2
""")],
		"up": [(22, 20, """
2444444444444444442
2454245424542454242
2454245424542454242
2442244224422442242
2442244224422442242
2442244224422442242
.24424422442244242
.24424422442244242
..242.242.242.242
..22..22..22..22
""")],
		"side": [(21, 15, """
...24
..245
.2454
.2454
24542
24542
24422
24422
2442
2442
2442
.242
.242
..2
""")],
	}),
]))

STYLES.append(("ponytail", "Ponytail", [
	("piece", {
		"up": [(29, 20, """
.11111.
2445442
.24542
.24542
.24542
.24442
..2442
..244
..242
...22
""")],
		"side": [(17, 12, """
.......11
....24411
...24541.
..24542..
.24542...
.2454....
24542....
2454.....
2442.....
2442.....
.242.....
.22......
""")],
	}),
]))

BUN = """
.2444.
244554
244454
244444
.2442.
"""

STYLES.append(("buns", "Buns", [
	("piece", {
		"down": [(22, 6, BUN), (36, 6, BUN)],
		"up": [(22, 6, BUN), (36, 6, BUN)],
		"side": [(24, 5, BUN)],
	}),
]))

TAIL_L = """
.....1124444
...24455444.
..245542....
.2454.......
.2454.......
.2442.......
..242.......
..242.......
...22.......
"""
TAIL_R = """
4444211.....
.44455442...
....245542..
.......4542.
.......4542.
.......2442.
.......242..
.......242..
.......22...
"""

STYLES.append(("pigtails", "Pigtails", [
	("piece", {
		"down": [(14, 11, TAIL_L), (38, 11, TAIL_R)],
		"up": [(14, 11, TAIL_L), (38, 11, TAIL_R)],
		"side": [(16, 11, TAIL_L)],
	}),
]))

STYLES.append(("braids", "Braids", [
	("piece", {
		"down": [(20, 20, """
.24
244
.42
244
.42
244
.42
244
.42
.11
.4.
"""), (42, 20, """
42.
442
24.
442
24.
442
24.
442
24.
11.
.4.
""")],
		"up": [(25, 22, """
.24
244
.42
244
.42
244
.42
244
.42
.11
.4.
"""), (37, 22, """
42.
442
24.
442
24.
442
24.
442
24.
11.
.4.
""")],
		"side": [(23, 19, """
.24
244
.42
244
.42
244
.42
244
.42
.11
.4.
""")],
	}),
]))

STYLES.append(("bob", "Bob", [
	("piece", {
		"down": [(21, 18, """
.244
2454
2454
2454
2442
2442
2442
.222
"""), (40, 18, """
442.
4542
4542
4542
2442
2442
2442
222.
""")],
		"up": [(23, 22, """
2444444444444444442
2454245424542454242
2442244224422442242
.22222222222222222
""")],
		"side": [(22, 16, """
..244
.2454
24542
24542
24422
24422
.2222
""")],
	}),
]))

STYLES.append(("curly", "Curly", [
	("curls", {"width": 2, "down": 21, "up": 24, "side": 21}),
]))

CREST = """
...4...
..454..
..454..
.24542.
.24542.
2445442
2445442
2444442
2444442
"""

STYLES.append(("mohawk", "Mohawk", [
	("shave", {"down": _not_band(29, 35), "up": _not_band(29, 35), "side": lambda x, y: y > 12}),
	("piece", {
		"down": [(29, 2, CREST)],
		"up": [(29, 2, CREST)],
		"side": [(25, 5, """
....4.....4....
...454...454...
..24544.24544..
.2454454454442.
244454444544442
.2444444444442.
""")],
	}),
]))

STYLES.append(("bald", "Bald", [
	("shave", {"down": True, "up": True, "side": True}),
]))


# ---------------------------------------------------- more styles (girl update)
def _mirror(text: str) -> str:
	"""Flip a drawing left-right (pads rows to the same width first)."""
	rows = _rows(text)
	w = max(len(r) for r in rows)
	return "\n" + "\n".join(r.ljust(w, ".")[::-1] for r in rows) + "\n"


WAVE_L = """
..2443
.24543
.2454.
24542.
2454..
.2454.
.24542
24542.
2454..
.2454.
..242.
...2..
"""
WAVE_UP = """
2444444444444444442
2454245424542454242
2454245424542454242
2442244224422442242
.24422442244224422.
.24424422442244242.
2442244224422442242
2442244224422442242
.24424422442244242.
..242.242.242.242..
...2...2...2...2...
"""
WAVE_SIDE = """
...24
..245
.2454
.2454
24542
.2454
.24542
24542
2442.
.2442
..242
..22.
...2.
"""

STYLES.append(("waves", "Long Waves", [
	("piece", {
		"down": [(19, 19, WAVE_L), (40, 19, _mirror(WAVE_L))],
		"up": [(22, 20, WAVE_UP)],
		"side": [(21, 15, WAVE_SIDE)],
	}),
]))

HIME_L = """
2444
2454
2454
2454
2454
2454
2442
2442
2442
2442
2222
"""
HIME_UP = """
2444444444444444442
2454245424542454242
2454245424542454242
2442244224422442242
2442244224422442242
2442244224422442242
2442244224422442242
2442244224422442242
2222222222222222222
"""
HIME_SIDE = """
..244
.2454
24542
24542
24542
24422
24422
24422
24422
22222
"""

STYLES.append(("hime", "Hime Cut", [
	("piece", {
		"down": [(20, 19, HIME_L), (40, 19, _mirror(HIME_L))],
		"up": [(22, 20, HIME_UP)],
		"side": [(21, 15, HIME_SIDE)],
	}),
]))

BRAID = """
.24
244
.42
244
.42
244
.42
244
.42
244
.42
.11
.4.
"""

STYLES.append(("side_braid", "Side Braid", [
	("piece", {
		"down": [(42, 20, _mirror(BRAID))],
		"up": [(25, 22, BRAID)],
		"side": [(23, 19, BRAID)],
	}),
]))

TOP_TIE = """
..2442..
.244542.
..1111..
"""

STYLES.append(("high_tail", "High Ponytail", [
	("piece", {
		"down": [(28, 7, TOP_TIE), (38, 8, """
.24....
24542..
.24542.
..2454.
..2454.
..2442.
..2442.
...242.
...22..
""")],
		"up": [(28, 7, TOP_TIE), (29, 10, """
.24542.
.24542.
.24542.
..2454.
..2454.
..2442.
..2442.
..2442.
...242.
...22..
""")],
		"side": [(20, 8, """
.......2442
.....244542
....24542..
...24542...
..24542....
..2454.....
.24542.....
.2454......
.2442......
.2442......
..242......
..22.......
""")],
	}),
]))

TWIN_L = """
.....1124444
...24455444.
..245542....
.2454.......
.2454.......
.24542......
.24542......
..2454......
..2454......
..2442......
..2442......
...242......
...242......
...22.......
"""

STYLES.append(("twin_long", "Long Twintails", [
	("piece", {
		"down": [(14, 11, TWIN_L), (38, 11, _mirror(TWIN_L))],
		"up": [(14, 11, TWIN_L), (38, 11, _mirror(TWIN_L))],
		"side": [(16, 11, TWIN_L)],
	}),
]))

STYLES.append(("pixie", "Pixie", [
	("trim", {"down": (32, 17.4, 8.0, 6.3), "up": (32, 17.4, 8.0, 7.0), "side": (33.6, 17.0, 7.5, 6.1)}),
	("spikes", {"down": [(36, 7, 1)], "up": [(28, 7, -1)], "side": [(38, 7, 1)]}),
]))

STYLES.append(("side_bun", "Side Bun", [
	("piece", {
		"down": [(36, 7, BUN)],
		"up": [(22, 7, BUN)],
		"side": [(24, 7, BUN)],
	}),
]))

STYLES.append(("afro", "Big Curls", [
	("curls", {"width": 3, "down": 21, "up": 24, "side": 21}),
]))


# ---------------------------------------------------- boy styles (gender update)
STYLES.append(("quiff", "Quiff", [
	("trim", {"down": (32, 17.6, 8.3, 6.7), "up": (32, 17.6, 8.3, 7.4), "side": (33.8, 17.2, 7.8, 6.4)}),
	("spikes", {"down": [(33, 8, 1)], "up": [(32, 9, 0)], "side": [(37, 8, 1)]}),
]))

STYLES.append(("buzz", "Buzz Cut", [
	("trim", {"down": (32, 17.9, 8.0, 6.3), "up": (32, 17.9, 8.0, 7.0), "side": (33.8, 17.5, 7.5, 6.0)}),
	("darken", {"steps": 2}),
]))
