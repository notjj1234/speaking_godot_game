"""Body type (Girl / Boy) and bottoms (pants, shorts, skirts) for the hero's looks.

- "body": the boy is PlayerSprite03 (the mop parts map). The girl is her own
  body map built from it per frame (girl_body): a slimmer figure (a few
  columns taken out of everything below the chin, so shoulders, chest, arms
  and stance narrow together and the head reads bigger), a waist, slimmer
  legs and daintier boots; a narrower head and face with a tapered jaw
  (girl_head), the boy's eyes with lash flicks, and pink lipstick. Every hairstyle and
  bottom is generated again on her body (parts_<style>_girl.png,
  bottom_<id>_girl.png); the boy's files are untouched.
- "bottom": skirts and shorts generated PER FRAME from the labelled pants
  pixels, so walk / attack / stun legs are covered without hand painting.
  Skirt pixels use the pants slots (they follow the pants colour) and only
  paint over pants, leg outline or background, never cape, shirt, gloves or
  boots, so the cape still hides the hips in up / side frames.
"""
from __future__ import annotations

import make_looks as M

PANTS = set(range(M.S_PANTS, M.S_PANTS + 3))
SKIN_TONES = (M.S_SKIN, M.S_SKIN + 1, M.S_SKIN + 2)
BOOTS = set(range(M.S_BOOTS, M.S_BOOTS + 3))
OUT = M.S_OUTLINE
CLEAR = M.S_CLEAR
NEIGH = ((1, 0), (-1, 0), (0, 1), (0, -1))
# Body parts a skirt must never cover (or erase the outline of).
PROTECT = (set(range(M.S_CAPE, M.S_CAPE + 3)) | set(range(M.S_SHIRT, M.S_SHIRT + 4))
	| set(range(M.S_GLOVES, M.S_GLOVES + 3)) | set(range(M.S_METAL, M.S_METAL + 3))
	| BOOTS | {M.S_SKIN, M.S_SKIN + 1, M.S_SKIN + 2, M.S_SKIN + 3, M.S_SKIN + 4})


# ------------------------------------------------------------------- girl body
# Lashes, in reference-frame pixels (eyes on row 22: down x 28-30 / 33-35, side x 36-38).
# Stun frame 30 has shut eyes (a line on row 22): the lashes sit on that line.
# Her eyes are the boy's eyes; only a small flick at each eye's outer top
# corner (2 px facing down, 1 px side) says "lashes". They are drawn by
# girl_head, after the hair and the narrowing, so no hairstyle trims them.
LASHES = {
	"down": [(27, 21), (26, 20), (36, 21), (37, 20)],
	"side": [(34, 21)],
	"up": [],
}
LASH_OVERRIDES = {30: [(27, 22), (26, 21), (36, 22), (37, 21)]}

# Her head: narrower and softer than his. Above the neck these columns are
# taken out (girl_head): facing down / up one cheek column each side, between
# the eyes (28-29 / 34-35) and the face edge, so face and hair dome are both
# 2 px narrower; facing sideways one at the back of the skull (so behind her
# head moves 1 px in, like her body below the neck: braids, wings and cape
# don't kink) and one cheek column in front of the ear (her eye, nose and
# mouth move 1 px back, the same eye). Run AFTER each
# girl layer is drawn (body, hairstyles, worn items), so they stay aligned.
HEAD_DROP = {"down": [27, 36], "up": [27, 36], "side": [28, 33]}
HEAD_CX = {"down": 32, "up": 32, "side": 29}
# Facing down her jaw tapers: this face row (above the chin row) loses its
# outer face pixel on each side.
CHIN_TAPER_ROW = 26

# The girl's figure: rows from the neck down lose these columns (outer parts
# slide in towards the middle), then the waist and legs are eroded 1 px.
# Above it her head is narrowed by girl_head (HEAD_DROP), not by these.
NECK_ROW = {"down": 28, "up": 28, "side": 28}
# Her mouth (reference-frame pixels, the blush slot on the boy) gets lipstick.
MOUTH = {"down": [(31, 25), (32, 25)], "side": [(39, 25)], "up": []}
GIRL_DROP = {"down": [23, 27, 37, 41], "up": [23, 27, 37, 41], "side": [27, 39]}
GIRL_CX = {"down": 32, "up": 32, "side": 33}
SKIN_ALL = {M.S_SKIN, M.S_SKIN + 1, M.S_SKIN + 2, M.S_SKIN + 3, M.S_SKIN + 4}
# Rosy pink lipstick: the mid pink of look_overlays.FIXED (ramp 7, slot 56;
# every fixed slot is taken, so it shares the pink accessories' colour).
LIPSTICK = M.S_FIXED + 7 * 3 + 1


def _drop_cols(s, y0: int, cols: list[int], cx: int) -> None:
	nl = len([c for c in cols if c < cx])
	nr = len(cols) - nl
	for y in range(max(y0, 0), M.FW):
		row = s[y]
		left = [row[x] for x in range(cx) if x not in cols]
		right = [row[x] for x in range(cx, M.FW) if x not in cols]
		s[y] = [CLEAR] * nl + left + right + [CLEAR] * nr


def _drop_cols_merge(s, y1: int, cols: list[int], cx: int) -> None:
	"""Like _drop_cols for rows above y1, but a dropped pixel survives in its
	outer neighbour's place when that neighbour is empty (thin rims, strands
	and brim edges don't vanish with their column)."""
	for y in range(0, min(y1, M.FW)):
		row = s[y][:]
		for c in sorted(cols, key=lambda c: abs(c - cx), reverse=True):
			o = c - 1 if c < cx else c + 1
			if 0 <= o < M.FW and row[o] == CLEAR and row[c] != CLEAR:
				row[o] = row[c]
		s[y] = row
	_drop_cols_rows(s, 0, y1, cols, cx)


def _drop_cols_rows(s, y0: int, y1: int, cols: list[int], cx: int) -> None:
	nl = len([c for c in cols if c < cx])
	nr = len(cols) - nl
	for y in range(max(y0, 0), min(y1, M.FW)):
		row = s[y]
		left = [row[x] for x in range(cx) if x not in cols]
		right = [row[x] for x in range(cx, M.FW) if x not in cols]
		s[y] = [CLEAR] * nl + left + right + [CLEAR] * nr


def _chin(s, y: int) -> None:
	"""The jaw tapers: the face row's outer pixel on each side becomes what is
	beside it (cape, hair), its neighbour the face shade."""
	xs = [x for x in range(20, 44) if s[y][x] in SKIN_ALL]
	if len(xs) < 6:
		return
	a, b = xs[0], xs[-1]
	s[y][a] = s[y][a - 1]
	s[y][b] = s[y][b + 1]
	s[y][a + 1] = M.S_SKIN + 3
	s[y][b - 1] = M.S_SKIN + 3


def _seams(cols: list[int], cx: int) -> set[int]:
	"""Columns (after the drop) where pixels that weren't neighbours now meet."""
	out = set()
	for c in cols:
		out.update((c, c + 1) if c < cx else (c - 1, c))
	return out


def _reoutline(s, y1: int, seams: set[int], under=None) -> None:
	"""A dropped column can take an edge's outline with it: a coloured pixel at
	a seam that now meets the background becomes outline. The background is
	clear in `s` and (for a worn item) clear in `under`, the body below it."""
	add = []
	for y in range(0, min(y1 + 1, M.FW)):
		# The rows where the narrowed head meets the neck shift against each
		# other: check every column there.
		for x in (range(M.FW) if y >= y1 - 1 else seams):
			if s[y][x] in (CLEAR, OUT):
				continue
			for ax, ay in NEIGH:
				nx, ny = x + ax, y + ay
				if 0 <= nx < M.FW and 0 <= ny < M.FW and s[ny][nx] == CLEAR 						and (under is None or under[ny][nx] == CLEAR):
					add.append((x, y))
					break
	for x, y in add:
		s[y][x] = OUT


def girl_head(frames_slots, offsets, body: bool = True, under=None) -> list[list[list[int]]]:
	"""Her narrower head on any girl layer (body map / hairstyle / worn item),
	frame by frame: HEAD_DROP above the neck, seams outlined again; on body
	maps the chin tapers and the lashes go on. `under` (worn items): the
	narrowed body solid under every hairstyle, per frame."""
	out = []
	for f in range(M.FRAMES):
		s = [row[:] for row in frames_slots[f]]
		facing = M.FACING_OF[f]
		dy = offsets[f]
		neck = NECK_ROW[facing] + dy
		_drop_cols_merge(s, neck, HEAD_DROP[facing], HEAD_CX[facing])
		_reoutline(s, neck, _seams(HEAD_DROP[facing], HEAD_CX[facing]), under[f] if under else None)
		if body:
			if facing == "down":
				_chin(s, CHIN_TAPER_ROW + dy)
			_lashes(s, f, dy)
		out.append(s)
	return out


def _erode_rows(s, y0: int, y1: int, k: int, minrun: int = 6) -> None:
	"""Every horizontal run of solid pixels at least `minrun` wide loses k px
	at each end; the new ends become outline."""
	for y in range(max(y0, 0), min(y1, M.FW)):
		row = s[y]
		x = 0
		runs = []
		while x < M.FW:
			if row[x] != CLEAR:
				a = x
				while x < M.FW and row[x] != CLEAR:
					x += 1
				runs.append((a, x - 1))
			else:
				x += 1
		for a, b in runs:
			if b - a + 1 < minrun:
				continue
			kk = min(k, (b - a + 1 - 4) // 2)
			if kk <= 0:
				continue
			for i in range(kk):
				row[a + i] = CLEAR
				row[b - i] = CLEAR
			row[a + kk] = OUT
			row[b - kk] = OUT


def _girl_eyes(s, f: int, dy: int) -> None:
	"""Lipstick: the same mouth as the boy's, in a rosy pink (a fixed colour,
	so it reads on every skin tone). Only where the boy has his mouth."""
	for x, y in MOUTH[M.FACING_OF[f]]:
		if s[y + dy][x] == M.S_SKIN + 4:
			s[y + dy][x] = LIPSTICK


def _lashes(s, f: int, dy: int) -> None:
	"""Eyelash flicks at the eyes' outer corners; the eyes stay the boy's."""
	eye = any(s[y][x] in (M.S_IRIS, M.S_EYE_WHITE) for y in range(M.FW) for x in range(M.FW))
	if eye or f in LASH_OVERRIDES:
		for x, y in LASH_OVERRIDES.get(f, [(lx, ly + dy) for lx, ly in LASHES[M.FACING_OF[f]]]):
			s[y][x] = OUT


def _reattach(s, y0: int) -> None:
	"""Narrowing can cut a small piece (a cape tip) off the body: join it back
	with one outline pixel, or drop it when no single pixel can."""
	seen = set()
	pieces = []
	for y in range(M.FW):
		for x in range(M.FW):
			if s[y][x] == CLEAR or (x, y) in seen:
				continue
			stack = [(x, y)]
			seen.add((x, y))
			comp = []
			while stack:
				p = stack.pop()
				comp.append(p)
				for ax, ay in NEIGH:
					q = (p[0] + ax, p[1] + ay)
					if 0 <= q[0] < M.FW and 0 <= q[1] < M.FW and q not in seen and s[q[1]][q[0]] != CLEAR:
						seen.add(q)
						stack.append(q)
			pieces.append(comp)
	if len(pieces) < 2:
		return
	pieces.sort(key=len, reverse=True)
	main = set(pieces[0])
	for comp in pieces[1:]:
		if len(comp) > 12 or min(p[1] for p in comp) < y0:
			continue  # the antenna strand and anything big are the sheet's own
		bridge = None
		for px, py in comp:
			for ax, ay in NEIGH:
				q = (px + ax, py + ay)
				if not (0 <= q[0] < M.FW and 0 <= q[1] < M.FW) or s[q[1]][q[0]] != CLEAR:
					continue
				if any((q[0] + bx, q[1] + by) in main for bx, by in NEIGH):
					bridge = q
					break
			if bridge:
				break
		if bridge:
			s[bridge[1]][bridge[0]] = OUT
			main.update(comp)
			main.add(bridge)
		else:
			for px, py in comp:
				s[py][px] = CLEAR


def girl_body(mop, offsets) -> list[list[list[int]]]:
	"""The girl's body map, frame by frame, from the boy's (the mop)."""
	out = []
	for f in range(M.FRAMES):
		s = [row[:] for row in mop[f]]
		facing = M.FACING_OF[f]
		dy = offsets[f]
		neck = NECK_ROW[facing] + dy
		_drop_cols(s, neck, GIRL_DROP[facing], GIRL_CX[facing])
		_erode_rows(s, neck + 11, neck + 14, 1)  # the waist
		_erode_rows(s, neck + 15, M.FW, 1, minrun=5)  # slimmer legs, smaller boots
		_girl_eyes(s, f, dy)
		_reattach(s, neck)
		out.append(s)
	return out


# --------------------------------------------------------------------- bottoms
def _pants_rows(body) -> dict[int, list[int]]:
	rows: dict[int, list[int]] = {}
	for y in range(30, M.FW):
		xs = [x for x in range(M.FW) if body[y][x] in PANTS]
		if xs:
			rows[y] = xs
	return rows


METAL = set(range(M.S_METAL, M.S_METAL + 3))


def _hip(body, rows) -> int:
	"""First leg row: just below the belt (buckle / strap), or the top pants row
	when no belt shows (facing up the cape hides it; pants start at the hem)."""
	belt = [y for y in range(33, 42) for x in range(M.FW) if body[y][x] in METAL or body[y][x] in BOOTS]
	if belt:
		return max(belt) + 1
	return max(min(rows), 39)


def _writable(body, x, y) -> bool:
	s = body[y][x]
	if s in PANTS or s == CLEAR:
		return True
	if s != OUT:
		return False
	# A leg outline may go; the cape's / shirt's / boots' outline may not.
	for ax, ay in NEIGH:
		nx, ny = x + ax, y + ay
		if 0 <= nx < M.FW and 0 <= ny < M.FW and body[ny][nx] in PROTECT:
			return False
	return True


def _shade(i: int, n: int, y: int, hem: int, pleats: bool, x: int) -> int:
	if y == hem:
		return OUT
	if pleats and y > hem - 3 and x % 3 == 0:
		return M.S_PANTS
	if i < max(1, n // 3):
		return M.S_PANTS + 2
	if i > n * 2 // 3:
		return M.S_PANTS
	return M.S_PANTS + 1


def skirt(body, length: int, flare: float, pleats: bool = True) -> list[list[int]]:
	"""One frame's skirt over `body` (that frame's slots)."""
	slots = [[CLEAR] * M.FW for _ in range(M.FW)]
	rows = _pants_rows(body)
	if not rows:
		return slots
	hip = _hip(body, rows)
	hem = min(hip + length - 1, M.FW - 2)
	near = [y for y in rows if y >= hip]
	if not near:
		return slots
	lo, hi = min(rows[min(near)]), max(rows[min(near)])
	for y in range(hip, hem + 1):
		if y in rows:
			lo, hi = min(lo, min(rows[y])), max(hi, max(rows[y]))
		grow = int((y - hip) * flare)
		x0, x1 = lo - grow, hi + grow
		n = x1 - x0 + 1
		for i, x in enumerate(range(x0, x1 + 1)):
			if 0 <= x < M.FW and _writable(body, x, y):
				slots[y][x] = _shade(i, n, y, hem, pleats, x)
	_outline(slots, body)
	_bare_legs(slots, body, rows, hem + 1)
	return slots


def _bare_legs(slots, body, rows, start: int) -> None:
	"""Pants below `start` become bare skin (lit from the left), so a skirt
	never reads as trousers; a leg pixel on the sprite edge becomes outline."""
	for y, xs in rows.items():
		if y < start:
			continue
		n = len(xs)
		for i, x in enumerate(sorted(xs)):
			if slots[y][x] != CLEAR:
				continue
			if any(not (0 <= x + ax < M.FW and 0 <= y + ay < M.FW) or body[y + ay][x + ax] == CLEAR for ax, ay in NEIGH):
				slots[y][x] = OUT
				continue
			slots[y][x] = SKIN_TONES[2] if i < max(1, n // 3) else (SKIN_TONES[0] if i > n * 2 // 3 else SKIN_TONES[1])


def shorts(body, length: int = 4, pocket: bool = False) -> list[list[int]]:
	"""Lower-leg pants become skin (`length` rows below the belt stay pants).
	Cargo shorts are longer and get a dark pocket on each outer thigh."""
	slots = [[CLEAR] * M.FW for _ in range(M.FW)]
	rows = _pants_rows(body)
	if not rows:
		return slots
	hip = _hip(body, rows)
	# Short legs (facing up, the cape hides the hips): end above the boots.
	length = max(2, min(length, max(rows) - hip - 1))
	_bare_legs(slots, body, rows, hip + length)
	if pocket:
		for y in (hip + 2, hip + 3):
			xs = sorted(rows.get(y, []))
			if len(xs) >= 6:
				for x in (xs[1], xs[-2]):
					slots[y][x] = M.S_PANTS
	# A cuff line where the shorts end.
	y = hip + length
	if y in rows:
		for x in rows[y]:
			edge = any(not (0 <= x + ax < M.FW and 0 <= y + ay < M.FW) or body[y + ay][x + ax] == CLEAR for ax, ay in NEIGH)
			slots[y][x] = OUT if edge else M.S_PANTS
	return slots


def rolled(body) -> list[list[int]]:
	"""Full pants rolled up: the bottom 2 pants rows of each leg column turn
	into a light cuff with a dark crease above it."""
	slots = [[CLEAR] * M.FW for _ in range(M.FW)]
	rows = _pants_rows(body)
	if not rows:
		return slots
	low: dict[int, int] = {}
	for y, xs in rows.items():
		for x in xs:
			low[x] = max(low.get(x, 0), y)
	for x, yb in low.items():
		for y, s in ((yb, M.S_PANTS + 2), (yb - 1, M.S_PANTS + 2), (yb - 2, OUT)):
			# Pixels on the leg's edge keep their outline.
			edge = any(not (0 <= x + ax < M.FW) or body[y + ay][x + ax] == CLEAR for ax, ay in NEIGH)
			if body[y][x] in PANTS and not edge:
				slots[y][x] = s
	return slots


def _outline(slots, body) -> None:
	add = []
	for y in range(M.FW):
		for x in range(M.FW):
			if slots[y][x] in (CLEAR, OUT):
				continue
			for ax, ay in NEIGH:
				nx, ny = x + ax, y + ay
				if not (0 <= nx < M.FW and 0 <= ny < M.FW):
					continue
				if slots[ny][nx] == CLEAR and body[ny][nx] in (CLEAR, OUT) and _writable(body, nx, ny):
					# Below the hem the legs carry on: outline only open background
					# or the leg's own outline, never the legs themselves.
					add.append((nx, ny))
	for x, y in add:
		slots[y][x] = OUT


BOTTOMS = [
	("pants", "Pants", None),
	("shorts", "Shorts", lambda b: shorts(b)),
	("skirt", "Skirt", lambda b: skirt(b, 6, 0.5)),
	("long_skirt", "Long Skirt", lambda b: skirt(b, 10, 0.45)),
	("tutu", "Tutu", lambda b: skirt(b, 5, 1.2, pleats=False)),
	("cargo", "Cargo Shorts", lambda b: shorts(b, 7, pocket=True)),
	("rolled", "Rolled Pants", lambda b: rolled(b)),
]


def build_bottom(make, body_maps) -> list[list[list[int]]]:
	"""Per frame: the bottom drawn over the frame's body. A skirt must fit every
	hairstyle, but hair never reaches the legs, so the mop's frame is enough."""
	return [make(body_maps[f]) for f in range(M.FRAMES)]


BODIES = [("boy", "Boy"), ("girl", "Girl")]
