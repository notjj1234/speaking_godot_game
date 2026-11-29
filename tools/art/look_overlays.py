"""Hats, face gear, neckwear and back items for the hero's looks.

Each item draws one picture per facing (down / up / side) into a Canvas, in
reference-frame pixels (head centre x 32 down/up, 33.5 side; head top row 9;
eyes on row 22). make_looks.py pastes it on all 33 frames at HEAD_OFFSET and
outlines it where it meets the background. Colours are palette slots: fixed
overlay colours (FIXED) or a body part's ramp (hair, cape, metal) so a crown
follows the buckle metal and cat ears follow the hair.
"""
from __future__ import annotations

import math

import make_looks as M

# Fixed overlay colours -> slots 34.. (dark, mid, light per ramp).
FIXED = {
	"black": ["24222e", "3c3a4c", "5c5a72"],
	"white": ["a8b0c0", "dce2ec", "ffffff"],
	"red": ["6e1820", "a82a34", "e04a50"],
	"blue": ["1e2a6e", "3048a8", "5a7ce0"],
	"purple": ["3a1c5e", "5e30a0", "9060d8"],
	"brown": ["4a2c1c", "7a4a2c", "b07a48"],
	"gold": ["a86a18", "e8b030", "fff070"],
	"pink": ["a83a70", "e070a8", "ffb0d8"],
	"green": ["1e5a2a", "34903c", "70d070"],
	"glass": ["5a8ab8", "8ac8f0", "cfeeff"],
}
FIXED_COLORS: list[str] = []
RAMP: dict[str, tuple[int, int, int]] = {}
for _name, _ramp in FIXED.items():
	base = M.S_FIXED + len(FIXED_COLORS)
	FIXED_COLORS.extend(_ramp)
	RAMP[_name] = (base, base + 1, base + 2)
assert len(FIXED_COLORS) <= M.SLOTS - M.S_FIXED
RAMP["hair"] = (M.S_HAIR + 1, M.S_HAIR + 3, M.S_HAIR + 4)
RAMP["cape"] = (M.S_CAPE, M.S_CAPE + 1, M.S_CAPE + 2)
RAMP["metal"] = (M.S_METAL, M.S_METAL + 1, M.S_METAL + 2)
SHADE = M.S_SKIN + 3
OUT = M.S_OUTLINE

CX = {"down": 32.0, "up": 32.0, "side": 33.5}


class Canvas:
	def __init__(self, facing: str):
		self.facing = facing
		self.px: dict[tuple[int, int], int] = {}
		self.cx = CX[facing]

	def put(self, x, y, slot):
		self.px[(int(x), int(y))] = slot

	def clear(self, x, y):
		self.px.pop((int(x), int(y)), None)

	def ellipse(self, cx, cy, rx, ry, ramp, y0=-99, y1=99, light=(-0.35, -0.25), dark=0.45):
		"""Filled ellipse lit from the top left, only rows y0..y1."""
		r = RAMP[ramp] if isinstance(ramp, str) else ramp
		for y in range(int(math.floor(cy - ry)), int(math.ceil(cy + ry)) + 1):
			if not (y0 <= y <= y1):
				continue
			for x in range(int(math.floor(cx - rx)), int(math.ceil(cx + rx)) + 1):
				dx, dy = (x + 0.5 - cx - 0.5) / rx, (y + 0.5 - cy - 0.5) / ry
				if dx * dx + dy * dy > 1.0:
					continue
				slot = r[1]
				if dx < light[0] and dy < light[1]:
					slot = r[2]
				elif dx > dark:
					slot = r[0]
				self.put(x, y, slot)

	def oval(self, cx, cy, rx, ry, angle_deg, ramp, carve=None):
		"""Rotated filled ellipse lit from the top. carve(u, v) -> True skips a
		pixel (u along the long axis -1..1, v across it -1..1)."""
		r = RAMP[ramp] if isinstance(ramp, str) else ramp
		a = math.radians(angle_deg)
		ca, sa = math.cos(a), math.sin(a)
		ext = int(max(rx, ry)) + 2
		for y in range(int(cy) - ext, int(cy) + ext + 1):
			for x in range(int(cx) - ext, int(cx) + ext + 1):
				dx, dy = x + 0.5 - cx, y + 0.5 - cy
				u = (dx * ca + dy * sa) / rx
				v = (-dx * sa + dy * ca) / ry
				if u * u + v * v > 1.0:
					continue
				if carve and carve(u, v):
					continue
				slot = r[1]
				if v < -0.35:
					slot = r[2]
				elif v > 0.45:
					slot = r[0]
				self.put(x, y, slot)

	def rect(self, x0, y0, x1, y1, slot):
		for y in range(int(y0), int(y1) + 1):
			for x in range(int(x0), int(x1) + 1):
				self.put(x, y, slot)

	def hband(self, x0, x1, y, ramp, light_left=True):
		r = RAMP[ramp]
		n = x1 - x0 + 1
		for i, x in enumerate(range(int(x0), int(x1) + 1)):
			slot = r[2] if light_left and i < n // 3 else (r[0] if i > n * 2 // 3 else r[1])
			self.put(x, y, slot)

	def art(self, x0, y0, text: str, legend: dict[str, int]):
		for j, row in enumerate(text.strip("\n").split("\n")):
			for i, ch in enumerate(row):
				if ch == ".":
					continue
				if ch == "_":
					self.clear(x0 + i, y0 + j)
					continue
				self.put(x0 + i, y0 + j, legend[ch])

	def mirror_x(self):
		"""Flip the drawing around the head centre (for symmetric helpers)."""
		c = self.cx * 2
		self.px = {(int(c - 1 - x), y): s for (x, y), s in self.px.items()}


def L(**kw) -> dict[str, int]:
	"""Legend helper: L(k="black0", y="gold2") -> {'k': slot, ...}."""
	out = {"O": OUT}
	for ch, name in kw.items():
		ramp, idx = name[:-1], int(name[-1])
		out[ch] = RAMP[ramp][idx]
	return out


# ------------------------------------------------------------------------ hats
def hat_cap(c: Canvas):
	cx = c.cx
	c.ellipse(cx, 13, 9.5, 7, "blue", y1=12)
	c.hband(int(cx - 9), int(cx + 9), 12, "blue")
	if c.facing == "down":
		c.hband(int(cx - 10), int(cx + 10), 13, "blue")
		for x in range(int(cx - 8), int(cx + 9)):
			c.put(x, 14, RAMP["blue"][0])
	elif c.facing == "side":
		for x in range(int(cx), int(cx + 12)):
			c.put(x, 13, RAMP["blue"][1])
			c.put(x, 14, RAMP["blue"][0])
	c.put(cx, 6, RAMP["white"][2])


def hat_beanie(c: Canvas):
	cx = c.cx
	c.ellipse(cx, 14, 10, 8, "green", y1=13)
	for x in range(int(cx - 10), int(cx + 11)):
		for y in (13, 14):
			c.put(x, y, RAMP["white"][1] if (x + y) % 2 else RAMP["white"][2])
	c.ellipse(cx, 5, 2.2, 2.2, "white")


def hat_wizard(c: Canvas, ramp="purple", star="gold"):
	cx = c.cx
	tip = cx + (4 if c.facing != "up" else -4) if c.facing != "side" else cx - 6
	for y in range(0, 12):
		t = y / 11.0
		half = 1 + t * 7.5
		mid = tip + (cx - tip) * t
		for x in range(int(mid - half), int(mid + half) + 1):
			slot = RAMP[ramp][1]
			if x < mid - half * 0.3:
				slot = RAMP[ramp][2]
			elif x > mid + half * 0.5:
				slot = RAMP[ramp][0]
			c.put(x, y, slot)
	c.ellipse(cx, 12.5, 13, 2.2, ramp)
	if c.facing != "up":
		for (x, y) in ((cx - 2, 6), (cx + 2, 9), (cx - 4, 10)):
			c.put(x, y, RAMP[star][2])
		c.put(cx + 1, 4, RAMP[star][1])


def hat_witch(c: Canvas):
	hat_wizard(c, ramp="black", star="purple")
	cx = c.cx
	c.hband(int(cx - 7), int(cx + 7), 11, "purple")


def hat_crown(c: Canvas):
	cx = c.cx
	legend = L(m="metal0", M="metal1", n="metal2", r="red1", b="blue2", w="white2")
	if c.facing == "side":
		c.art(int(cx - 7), 5, """
m.....M......m.
mM...nMn....Mm.
MMm.mMMMm..mMM.
nMMMMMMMMMMMMMM
nMrMMbMMMrMMbMm
mmmmmmmmmmmmmmm
""", legend)
	else:
		c.art(int(cx - 9), 5, """
m.....M.....M.....m
mM...nMn...nMn...Mm
MMm.mMMMm.mMMMm.mMM
nMMMMMMMMMMMMMMMMMM
nMMrMMMbMMMrMMMbMMm
mmmmmmmmmmmmmmmmmmm
""", legend)


def hat_tiara(c: Canvas):
	cx = c.cx
	legend = L(m="metal0", M="metal1", n="metal2", p="pink2")
	if c.facing == "up":
		c.art(int(cx - 8), 11, """
mMMMMMMMMMMMMMMMm
""", legend)
	elif c.facing == "side":
		c.art(int(cx - 2), 9, """
..nM.....
.mMpM....
mMMMMMMMm
""", legend)
	else:
		c.art(int(cx - 8), 8, """
.......nM........
......mMpM.......
mMMMMMMMMMMMMMMMm
""", legend)


def hat_tophat(c: Canvas):
	cx = c.cx
	c.rect(cx - 6, 0, cx + 5, 10, RAMP["black"][1])
	for y in range(0, 11):
		c.put(cx - 6, y, RAMP["black"][2])
		c.put(cx - 5, y, RAMP["black"][2])
		c.put(cx + 5, y, RAMP["black"][0])
	c.hband(int(cx - 6), int(cx + 5), 8, "red")
	c.hband(int(cx - 6), int(cx + 5), 9, "red")
	c.ellipse(cx - 0.5, 11.5, 11.5, 1.6, "black")


def hat_cowboy(c: Canvas):
	cx = c.cx
	c.ellipse(cx, 9.5, 7, 5, "brown", y1=10)
	c.put(cx, 5, OUT)
	c.put(cx - 1, 5, RAMP["brown"][0])
	c.hband(int(cx - 7), int(cx + 7), 9, "black")
	c.ellipse(cx, 11.5, 14, 2, "brown")
	for s in (-1, 1):
		c.put(cx + s * 14, 9, RAMP["brown"][1])
		c.put(cx + s * 13, 10, RAMP["brown"][1])
		c.put(cx + s * 14, 10, RAMP["brown"][1])


def hat_pirate(c: Canvas):
	cx = c.cx
	legend = L(k="black0", K="black1", m="black2", y="gold1", w="white2")
	if c.facing == "side":
		c.art(int(cx - 9), 5, """
.....kKKKKK......
...kKKmmKKKKk....
.kKKmmKKKKKKKKk..
kKKKKKKKKKKKKKKKy
yyKKKKKKKKKKKKyy.
..yyyyyyyyyyyy...
""", legend)
	else:
		c.art(int(cx - 12), 4, """
.........kKKKKKk.........
.....kKKKKmmKKKKKKk......
.yKKKKKmmKKKwwKKKKKKKKy..
yKKKKKKKKKKwwwwKKKKKKKKKy
.yyKKKKKKKKKwwKKKKKKKKyy.
...yyyKKKKKKKKKKKKKyyy...
......yyyyyyyyyyyyy......
""", legend)
		if c.facing == "up":
			for (x, y) in list(c.px):
				if c.px[(x, y)] == RAMP["white"][2]:
					c.put(x, y, RAMP["black"][1])


def hat_viking(c: Canvas):
	cx = c.cx
	c.ellipse(cx, 14, 10, 8, "metal", y1=13)
	c.hband(int(cx - 10), int(cx + 10), 13, "brown")
	c.hband(int(cx - 10), int(cx + 10), 14, "brown")
	horn = L(w="white0", W="white1", X="white2")
	left = """
X..
WX.
WW.
.WW
.wW
"""
	right = """
..X
.XW
.WW
WW.
Ww.
"""
	if c.facing == "side":
		c.art(int(cx - 3), 3, left, horn)
	else:
		# The horn roots sit on the helmet's rim (they used to float 2 px off).
		c.art(int(cx - 11), 6, left, horn)
		c.art(int(cx + 9), 6, right, horn)


def hat_knight(c: Canvas):
	cx = c.cx
	c.ellipse(cx, 16, 10.5, 13, "white", y1=24)
	if c.facing == "down":
		for x in range(int(cx - 7), int(cx + 7)):
			c.put(x, 22, RAMP["black"][0])
		c.put(cx - 1, 23, RAMP["black"][1])
		c.put(cx, 23, RAMP["black"][1])
		for y in range(17, 25):
			c.put(cx, y, RAMP["white"][0])
	elif c.facing == "side":
		for x in range(int(cx + 2), int(cx + 11)):
			c.put(x, 22, RAMP["black"][0])
	plume = L(r="red0", R="red1", S="red2")
	c.art(int(cx - 2), 0, """
.SR.
SRRr
RRrr
.Rr.
""", plume)


def hat_bandana(c: Canvas):
	cx = c.cx
	c.ellipse(cx, 15, 10, 7.5, "blue", y1=14)
	for (x, y) in ((cx - 5, 10), (cx + 2, 9), (cx - 1, 13), (cx + 5, 12)):
		c.put(x, y, RAMP["white"][2])
	knot = L(r="blue0", R="blue1", S="blue2")
	if c.facing == "side":
		c.art(int(cx - 13), 12, """
...rR
.rRRR
rRS..
RR...
""", knot)
	elif c.facing == "up":
		c.art(int(cx - 2), 14, """
rRSR
.RR.
rR.R
R...
""", knot)
	else:
		c.art(int(cx + 9), 12, """
Rr..
RRSr
..RR
...R
""", knot)


def hat_headband(c: Canvas):
	cx = c.cx
	if c.facing == "side":
		c.hband(int(cx - 8), int(cx + 8), 16, "blue")
		c.hband(int(cx - 8), int(cx + 8), 17, "blue")
		c.art(int(cx - 12), 16, """
.rRR
rRS.
RR..
""", L(r="blue0", R="blue1", S="blue2"))
	else:
		c.hband(int(cx - 9), int(cx + 9), 17, "blue")
		c.hband(int(cx - 9), int(cx + 9), 18, "blue")
		if c.facing == "down":
			c.put(cx, 17, RAMP["white"][2])
			c.put(cx - 1, 17, RAMP["white"][2])
			c.put(cx, 18, RAMP["white"][2])
			c.put(cx - 1, 18, RAMP["white"][2])


def hat_flower(c: Canvas):
	cx = c.cx
	legend = L(p="pink1", P="pink2", y="gold2", g="green1", G="green0")
	x0 = int(cx + 4) if c.facing != "side" else int(cx - 2)
	if c.facing == "up":
		x0 = int(cx - 9)
	c.art(x0, 6, """
.pPp.
pPyPp
.pPp.
..gG.
.Gg..
""", legend)


def hat_party(c: Canvas):
	cx = c.cx
	tip_x = cx + 2
	for y in range(1, 11):
		t = (y - 1) / 9.0
		half = 0.5 + t * 5
		for x in range(int(tip_x - half), int(tip_x + half) + 1):
			band = ((y + 1) // 2) % 2
			slot = RAMP["pink"][1] if band else RAMP["gold"][1]
			if x > tip_x + half * 0.5:
				slot = RAMP["pink"][0] if band else RAMP["gold"][0]
			c.put(x, y, slot)
	c.ellipse(tip_x, 0.5, 1.4, 1.4, "white")


def hat_cat(c: Canvas):
	cx = c.cx
	legend = L(h="hair0", H="hair1", J="hair2", p="pink1")
	left = """
H....
HJ...
HpH..
HppH.
HHHHH
"""
	right = """
....H
...JH
..HpH
.HppH
HHHHH
"""
	if c.facing == "up":
		left = left.replace("p", "H")
		right = right.replace("p", "H")
	if c.facing == "side":
		c.art(int(cx - 6), 5, left, legend)
		c.art(int(cx + 1), 5, right, legend)
	else:
		c.art(int(cx - 9), 6, left, legend)
		c.art(int(cx + 4), 6, right, legend)


def hat_bunny(c: Canvas):
	cx = c.cx
	legend = L(w="white0", W="white1", X="white2", p="pink1")
	ear = """
.XW.
XWWw
XpWw
XpWw
XpWw
XpWw
XpWw
.XWw
.XWw
"""
	if c.facing == "up":
		ear = ear.replace("p", "W")
	if c.facing == "side":
		c.art(int(cx - 5), 0, ear, legend)
		c.art(int(cx - 1), 1, ear, legend)
	else:
		c.art(int(cx - 6), 0, ear, legend)
		c.art(int(cx + 2), 0, ear, legend)


HATS = [
	("cap", "Cap", hat_cap), ("beanie", "Beanie", hat_beanie), ("wizard", "Wizard", hat_wizard),
	("witch", "Witch", hat_witch), ("crown", "Crown", hat_crown), ("tiara", "Tiara", hat_tiara),
	("tophat", "Top Hat", hat_tophat), ("cowboy", "Cowboy", hat_cowboy), ("pirate", "Pirate", hat_pirate),
	("viking", "Viking", hat_viking), ("knight", "Knight Helm", hat_knight), ("bandana", "Bandana", hat_bandana),
	("headband", "Headband", hat_headband), ("flower", "Flower", hat_flower), ("party", "Party Hat", hat_party),
	("cat", "Cat Ears", hat_cat), ("bunny", "Bunny Ears", hat_bunny),
]


def _flip(text: str) -> str:
	rows = [r for r in text.strip("\n").split("\n")]
	w = max(len(r) for r in rows)
	return "\n" + "\n".join(r.ljust(w, ".")[::-1] for r in rows) + "\n"


# --------------------------------------------------- girl update: more hats
BOW = """
.rr...rr.
rpPr.rPpr
rpPPrPPpr
rpprrrppr
.rr.r.rr.
"""


def hat_bow(c: Canvas):
	legend = L(r="pink0", p="pink1", P="pink2")
	x0 = int(c.cx - 4) if c.facing != "side" else int(c.cx - 7)
	c.art(x0, 7, BOW, legend)


def hat_ribbon(c: Canvas):
	cx = c.cx
	c.hband(int(cx - 9), int(cx + 9), 11, "red")
	legend = L(r="red0", R="red1", S="red2")
	x0 = int(cx + 4) if c.facing == "down" else (int(cx - 8) if c.facing == "up" else int(cx - 1))
	c.art(x0, 8, """
r.r
RSR
r.r
""", legend)


def hat_clip(c: Canvas):
	legend = L(y="gold1", Y="gold2")
	x0 = {"down": 25, "up": 36, "side": 30}[c.facing]
	c.art(x0, 13, """
.Y.
YyY
.Y.
""", legend)


FLOWERS = {
	"p": """
.P.
PyP
.P.
""",
	"w": """
.w.
wyw
.w.
""",
	"y": """
.y.
ygy
.y.
""",
}


def hat_flower_crown(c: Canvas):
	cx = c.cx
	legend = L(P="pink1", w="white2", y="gold2", g="green1", G="green0")
	x = int(cx - 9)
	i = 0
	while x <= int(cx + 7):
		# Follow the round head: lower at the sides.
		y = 9 + int(round(((x + 1 - cx) / 9.0) ** 2 * 4))
		c.art(x, y, FLOWERS["pwy"[i % 3]], legend)
		if x + 3 <= int(cx + 9):
			yl = 9 + int(round(((x + 3 - cx) / 9.0) ** 2 * 4))
			c.put(x + 3, yl + 1, legend["g"])
			c.put(x + 3, yl + 2, legend["G"])
		x += 4
		i += 1


def hat_headscarf(c: Canvas):
	cx = c.cx
	c.ellipse(cx, 14, 10.5, 8, "purple", y1=14)
	c.hband(int(cx - 10), int(cx + 10), 14, "purple")
	legend = L(r="purple0", R="purple1", S="purple2")
	if c.facing == "side":
		c.art(int(cx - 13), 13, """
.SR
SRr
.Rr
..r
""", legend)
	elif c.facing == "up":
		c.art(int(cx - 2), 15, """
SRRr
.RR.
.Rr.
.r..
""", legend)
	for x in range(int(cx - 6), int(cx + 7), 3):
		c.put(x, 10, RAMP["white"][2])


HATS += [
	("bow", "Big Bow", hat_bow), ("ribbon", "Ribbon", hat_ribbon), ("clip", "Star Clip", hat_clip),
	("flower_crown", "Flower Crown", hat_flower_crown), ("headscarf", "Headscarf", hat_headscarf),
]


# ------------------------------------------------------------------------ face
# Down: eyes at x 28-29 and 34-35 on row 22. Side: eye at x 36-37.
def face_glasses(c: Canvas, rim="black", round_=False):
	if c.facing == "up":
		return
	r = RAMP[rim][1]
	if c.facing == "side":
		for (x, y) in ((35, 21), (36, 21), (37, 21), (38, 21), (35, 23), (36, 23), (37, 23), (38, 23), (38, 22), (35, 22)):
			c.put(x, y, r)
		c.put(34, 21, r)
		c.put(33, 21, r)
		return
	for x0 in (27, 33):
		for x in range(x0, x0 + 4):
			if not round_ or x not in (x0, x0 + 3):
				c.put(x, 21, r)
				c.put(x, 23, r)
		for y in ((22,) if round_ else (21, 22, 23)):
			c.put(x0, y, r)
			c.put(x0 + 3, y, r)
	c.put(31, 22, r)
	c.put(32, 22, r)
	c.put(26, 21, r)
	c.put(37, 21, r)


def face_round(c: Canvas):
	face_glasses(c, rim="gold", round_=True)


def face_sunglasses(c: Canvas):
	if c.facing == "up":
		return
	k = RAMP["black"]
	if c.facing == "side":
		c.rect(35, 21, 38, 22, k[0])
		c.put(36, 21, k[2])
		c.put(34, 21, k[1])
		c.put(33, 21, k[1])
		return
	c.rect(27, 21, 30, 23, k[0])
	c.rect(33, 21, 36, 23, k[0])
	c.put(28, 21, k[2])
	c.put(34, 21, k[2])
	c.put(31, 21, k[1])
	c.put(32, 21, k[1])
	c.put(26, 21, k[1])
	c.put(37, 21, k[1])


def face_goggles(c: Canvas):
	cx = c.cx
	strap = RAMP["brown"]
	if c.facing == "up":
		for x in range(int(cx - 10), int(cx + 10)):
			c.put(x, 20, strap[1])
			c.put(x, 21, strap[0])
		return
	if c.facing == "side":
		for x in range(int(cx - 9), 35):
			c.put(x, 20, strap[1])
			c.put(x, 21, strap[0])
		c.ellipse(37, 21.5, 2.2, 2.2, "glass")
		return
	for x in range(23, 42):
		c.put(x, 20, strap[1])
	c.ellipse(28.5, 21.5, 2.6, 2.4, "glass")
	c.ellipse(34.5, 21.5, 2.6, 2.4, "glass")
	c.put(31, 21, strap[0])
	c.put(32, 21, strap[0])


def face_monocle(c: Canvas):
	if c.facing == "up":
		return
	g = RAMP["gold"][1]
	x0 = 33 if c.facing == "down" else 35
	for (x, y) in ((x0, 21), (x0 + 1, 20), (x0 + 2, 20), (x0 + 3, 21), (x0 + 3, 22), (x0 + 3, 23), (x0, 22), (x0, 23), (x0 + 1, 24), (x0 + 2, 24)):
		c.put(x, y, g)
	for y in range(25, 29):
		c.put(x0 + 3, y, RAMP["gold"][0])


def face_eyepatch(c: Canvas):
	if c.facing == "up":
		cx = c.cx
		for i in range(12):
			c.put(int(cx - 6 + i), 12 + i // 2, RAMP["black"][1])
		return
	k = RAMP["black"]
	if c.facing == "side":
		for i in range(10):
			c.put(36 - i, 21 - i // 2, k[1])
		c.rect(35, 21, 38, 23, k[0])
		return
	c.rect(27, 21, 30, 23, k[0])
	c.put(28, 24, k[0])
	c.put(29, 24, k[0])
	for i in range(8):
		c.put(31 + i, 20 - i, k[1])
	for i in range(3):
		c.put(26 - i, 20 - i, k[1])


def face_ninja(c: Canvas):
	if c.facing == "up":
		cx = c.cx
		c.art(int(cx - 2), 22, """
kKKk
.KK.
KK.K
""", L(k="black0", K="black1"))
		return
	k = RAMP["black"]
	if c.facing == "side":
		c.rect(33, 24, 39, 27, k[1])
		for x in range(33, 40):
			c.put(x, 24, k[2])
		return
	c.rect(26, 24, 37, 27, k[1])
	for x in range(26, 38):
		c.put(x, 24, k[2])
	c.put(31, 25, k[0])
	c.put(32, 25, k[0])


def face_moustache(c: Canvas):
	if c.facing == "up":
		return
	h = RAMP["hair"]
	if c.facing == "side":
		c.art(36, 24, """
HHH.
.hhH
""", {"H": M.S_HAIR + 1, "h": M.S_HAIR, "O": OUT})
		return
	c.art(28, 24, """
.HH..HH.
HhhHHhhH
H......H
""", {"H": M.S_HAIR + 1, "h": M.S_HAIR, "O": OUT})


def face_freckles(c: Canvas):
	if c.facing == "up":
		return
	if c.facing == "side":
		for (x, y) in ((35, 24), (37, 24), (36, 25)):
			c.put(x, y, SHADE)
		return
	for (x, y) in ((27, 24), (29, 24), (28, 25), (34, 24), (36, 24), (35, 25)):
		c.put(x, y, SHADE)


FACES = [
	("glasses", "Glasses", face_glasses), ("round", "Round Glasses", face_round),
	("sunglasses", "Sunglasses", face_sunglasses), ("goggles", "Goggles", face_goggles),
	("monocle", "Monocle", face_monocle), ("eyepatch", "Eyepatch", face_eyepatch),
	("ninja", "Ninja Mask", face_ninja), ("moustache", "Moustache", face_moustache),
	("freckles", "Freckles", face_freckles),
]


def face_rosy(c: Canvas):
	if c.facing == "up":
		return
	p = RAMP["pink"][1]
	pts = ((34, 24), (35, 24)) if c.facing == "side" else ((27, 24), (28, 24), (35, 24), (36, 24))
	for x, y in pts:
		c.put(x, y, p)


HEART = """
R.R
rRr
.r.
"""


def face_hearts(c: Canvas):
	if c.facing == "up":
		return
	legend = L(r="red1", R="red2")
	if c.facing == "side":
		c.art(34, 24, HEART, legend)
		return
	c.art(25, 24, HEART, legend)
	c.art(35, 24, HEART, legend)


def face_star(c: Canvas):
	if c.facing == "up":
		return
	legend = L(y="gold1", Y="gold2")
	x0 = 38 if c.facing == "side" else 36
	c.art(x0, 23, """
.Y.
YyY
.Y.
""", legend)


FACES += [("rosy", "Rosy Cheeks", face_rosy), ("hearts", "Heart Cheeks", face_hearts), ("star", "Star Sticker", face_star)]


# ------------------------------------------------------------------------ neck
def neck_scarf(c: Canvas):
	cx = c.cx
	legend = L(r="red0", R="red1", S="red2", w="white2")
	if c.facing == "up":
		c.art(int(cx - 9), 23, """
.rRRRRRRRRRRRRRRr.
rRRwRRRwRRRwRRRwRr
.rrrrrrrrrrrrrrrr.
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx - 6), 23, """
.RRRRRRRRRR.
rSRRwRRRwRRr
.rrrrrrrrrr.
rRS.........
RRw.........
rR..........
""", legend)
		return
	c.art(int(cx - 9), 23, """
.RRRRRRRRRRRRRRRR.
rSRRwRRRwRRRwRRRRr
.rrrrrrrrrrrrrrrr.
............RSRr..
............RwRr..
............RRr...
............Rr....
""", legend)


def neck_bowtie(c: Canvas):
	cx = c.cx
	legend = L(r="red0", R="red1", S="red2")
	if c.facing == "up":
		c.art(int(cx - 6), 24, """
rrrrrrrrrrrr
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx + 2), 26, """
SR.
RRr
Sr.
""", legend)
		return
	c.art(int(cx - 4), 26, """
SR..RS..
SRRrRRr.
SR..Rr..
""", legend)


def neck_necklace(c: Canvas):
	cx = c.cx
	legend = L(m="metal0", M="metal1", n="metal2", p="pink2", P="pink1")
	if c.facing == "up":
		c.art(int(cx - 6), 24, """
M.M.M.M.M.M.
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx), 26, """
M.M.M
....nM
....pP
""", legend)
		return
	c.art(int(cx - 6), 26, """
M..........M
.M........M.
..M.M..M.M..
.....nM.....
.....pP.....
""", legend)


def neck_medal(c: Canvas):
	cx = c.cx
	legend = L(m="metal0", M="metal1", n="metal2", b="blue1", B="blue2", r="red1")
	if c.facing == "up":
		c.art(int(cx - 6), 24, """
bbbbbbbbbbbb
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx + 1), 26, """
Bb.
Bb.
nMm
MMm
.m.
""", legend)
		return
	c.art(int(cx - 2), 26, """
Br.b
.Bb.
.Bb.
nMMm
MnMm
MMMm
.mm.
""", legend)


def neck_bell(c: Canvas):
	cx = c.cx
	legend = L(r="red0", R="red1", S="red2", y="gold0", Y="gold1", Z="gold2")
	if c.facing == "up":
		c.art(int(cx - 7), 24, """
rRRRRRRRRRRRRr
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx - 5), 25, """
SRRRRRRRRr
....ZY....
....YYy...
""", legend)
		return
	c.art(int(cx - 7), 25, """
SRRRRRRRRRRRRr
.....ZYY......
.....YYYy.....
......yy......
""", legend)


def _lowered(draw, down=4, side=3, up=0):
	"""Neck items sit on the collar, below the chin (rows 27+ facing down)."""
	def wrapped(c: Canvas):
		draw(c)
		shift = {"down": down, "side": side, "up": up}[c.facing]
		c.px = {(x, y + shift): s for (x, y), s in c.px.items()}
	return wrapped


NECKS = [
	("scarf", "Scarf", _lowered(neck_scarf)), ("bowtie", "Bow Tie", _lowered(neck_bowtie)),
	("necklace", "Necklace", _lowered(neck_necklace)), ("medal", "Medal", _lowered(neck_medal)),
	("bell", "Bell", _lowered(neck_bell)),
]


def neck_pearls(c: Canvas):
	cx = c.cx
	legend = L(m="white0", M="white1", n="white2")
	if c.facing == "up":
		c.art(int(cx - 6), 24, """
M.M.M.M.M.M.
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx), 26, """
n.n.n
....nM
""", legend)
		return
	c.art(int(cx - 6), 26, """
n..........n
.n........n.
..n.n..n.n..
.....nn.....
""", legend)


def neck_choker(c: Canvas):
	cx = c.cx
	legend = L(k="black1", K="black2", r="pink1")
	if c.facing == "up":
		c.art(int(cx - 5), 24, """
kkkkkkkkkk
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx - 2), 25, """
kkkKk
...r.
""", legend)
		return
	c.art(int(cx - 5), 25, """
kkkkKKkkkk
....rr....
""", legend)


NECKS += [("pearls", "Pearls", _lowered(neck_pearls)), ("choker", "Choker", _lowered(neck_choker))]


# ------------------------------------------------------------------------ back
# Down / side: drawn behind the body (only what sticks out shows). Up: in front.
def _wings(c: Canvas, parts):
	"""parts = [(dx, dy, rx, ry, angle, ramp, carve)] for the right-hand wing
	(dx from the spine); mirrored to the left. Side view: one wing, behind."""
	cx = c.cx
	sides = (1, -1) if c.facing != "side" else (-1,)
	for side in sides:
		for dx, dy, rx, ry, ang, ramp, carve in parts:
			x = cx + side * dx - (6 if c.facing == "side" else 0)
			c.oval(x, dy, rx, ry, -ang * side, ramp, carve)


def _feathers(u, v):
	# Scalloped trailing edge.
	return v > 0.55 and (int((u + 1) * 6) % 2 == 0)


def _membrane(u, v):
	# Bat wing: notches along the bottom edge.
	return v > 0.2 and abs(((u + 1) * 3) % 1 - 0.5) < 0.5 * (v - 0.2) * 2.2


def back_angel(c):
	_wings(c, [(13, 20, 10, 5, 28, "white", _feathers), (11, 25, 7, 4, 10, "white", _feathers)])


def back_bat(c):
	_wings(c, [(13, 20, 11, 6, 22, "black", _membrane)])


def back_butterfly(c):
	_wings(c, [(12, 17, 9, 7, 30, "blue", None), (10, 27, 6, 5, -20, "purple", None)])
	if c.facing != "side":
		for side in (1, -1):
			c.put(c.cx + side * 15 - (1 if side < 0 else 0), 15, RAMP["gold"][2])
			c.put(c.cx + side * 16 - (1 if side < 0 else 0), 15, RAMP["gold"][2])


def back_fairy(c):
	_wings(c, [(12, 16, 11, 4, 40, "glass", None), (10, 25, 7, 3, -25, "glass", None)])


def back_backpack(c: Canvas):
	cx = c.cx
	legend = L(n="brown0", N="brown1", b="brown2", y="gold1", k="black1")
	if c.facing == "up":
		c.art(int(cx - 7), 27, """
.nNNNNNNNNNNNn.
nNbbbbbbbbbbbNn
nNbNNNNNNNNNbNn
nNNNNNyyNNNNNNn
nNNNNNNNNNNNNNn
nNbNNNNNNNNNbNn
nNNNNNNNNNNNNNn
nNNNNNNNNNNNNNn
.nnnnnnnnnnnnn.
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx - 12), 27, """
.nNNNn
nNbbNn
nNNNNn
nNyyNn
nNNNNn
nNNNNn
nNNNNn
.nnnn.
""", legend)
		return
	c.art(int(cx - 10), 26, """
.nNNNNNNNNNNNNNNNNn.
nNbbbbbbbbbbbbbbbbNn
nNNNNNNNNNNNNNNNNNNn
""", legend)


def back_quiver(c: Canvas):
	cx = c.cx
	legend = L(n="brown0", N="brown1", b="brown2", w="white2", W="white1", r="red1", k="black1")
	art = """
.w..W..w.
.wW.WW.w.
..r..r.r.
..k.k.k..
.nNNNNNn.
.nNbNNNn.
..nNNNNn.
..nNbNNn.
...nNNNn.
...nNNn..
....nNn..
"""
	if c.facing == "up":
		c.art(int(cx - 6), 19, art, legend)
	elif c.facing == "side":
		c.art(int(cx - 12), 16, art, legend)
	else:
		c.art(int(cx + 6), 15, art, legend)


def back_shell(c: Canvas):
	cx = c.cx
	if c.facing == "up":
		c.ellipse(cx, 33, 11, 9, "green")
		for (x, y) in ((cx - 4, 29), (cx + 3, 29), (cx, 33), (cx - 5, 36), (cx + 4, 36)):
			for dx in range(-1, 2):
				c.put(x + dx, y, RAMP["green"][0])
		c.hband(int(cx - 11), int(cx + 11), 33, "brown")
		return
	if c.facing == "side":
		c.ellipse(cx - 7, 32, 6, 9, "green")
		return
	c.ellipse(cx, 31, 13, 9, "green")


BACKS = [
	("backpack", "Backpack", back_backpack), ("quiver", "Quiver", back_quiver),
	("angel", "Angel Wings", back_angel), ("bat", "Bat Wings", back_bat),
	("butterfly", "Butterfly", back_butterfly), ("fairy", "Fairy Wings", back_fairy),
	("shell", "Shell", back_shell),
]

LOOP = """
.rr..
rpPr.
rpPPr
rppr.
.rr..
"""


def back_bigbow(c: Canvas):
	cx = c.cx
	legend = L(r="pink0", p="pink1", P="pink2")
	if c.facing == "up":
		c.art(int(cx - 6), 30, """
.rr.....rr.
rpPr...rPpr
rpPPr.rPPpr
rppPPrPPppr
rpPPr.rPPpr
rpPr.rpr.rPpr
.rr..rpr..rr.
....rp.pr....
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx - 14), 25, LOOP, legend)
		return
	c.art(int(cx - 15), 24, LOOP, legend)
	c.art(int(cx + 10), 24, _flip(LOOP), legend)


BACKS += [("bigbow", "Big Back Bow", back_bigbow)]


# ---------------------------------------------------- boy items (gender update)
def hat_backcap(c: Canvas):
	"""A cap worn backwards: the brim sticks out at the back."""
	cx = c.cx
	c.ellipse(cx, 13, 9.5, 7, "red", y1=12)
	c.hband(int(cx - 9), int(cx + 9), 12, "red")
	if c.facing == "up":
		c.hband(int(cx - 10), int(cx + 10), 13, "red")
		for x in range(int(cx - 8), int(cx + 9)):
			c.put(x, 14, RAMP["red"][0])
	elif c.facing == "side":
		for x in range(int(cx - 12), int(cx - 1)):
			c.put(x, 13, RAMP["red"][1])
			c.put(x, 14, RAMP["red"][0])
	else:
		c.put(cx - 1, 9, RAMP["white"][2])
		c.put(cx, 9, RAMP["white"][2])
	c.put(cx, 6, RAMP["white"][2])


def hat_newsboy(c: Canvas):
	"""A soft flat cap with a short brim."""
	cx = c.cx
	c.ellipse(cx + (1 if c.facing == "side" else 0), 12, 9.6, 6, "brown", y1=12)
	c.hband(int(cx - 9), int(cx + 9), 12, "brown")
	for x in range(int(cx - 8), int(cx + 9), 3):
		c.put(x, 10, RAMP["brown"][0])
	if c.facing == "down":
		for x in range(int(cx - 6), int(cx + 7)):
			c.put(x, 13, RAMP["brown"][0])
	elif c.facing == "side":
		for x in range(int(cx + 3), int(cx + 10)):
			c.put(x, 13, RAMP["brown"][0])
	c.put(cx, 6, RAMP["brown"][2])


def face_warpaint(c: Canvas):
	"""A bold blue stripe on each cheek."""
	if c.facing == "up":
		return
	r = RAMP["blue"][1]
	pts = [(34, 24), (35, 24), (36, 24)] if c.facing == "side" else [(26, 24), (27, 24), (28, 24), (35, 24), (36, 24), (37, 24)]
	for x, y in pts:
		c.put(x, y, r)


def face_plaster(c: Canvas):
	"""A sticking plaster on one cheek."""
	if c.facing == "up":
		return
	legend = {"O": OUT, "w": RAMP["white"][2], "W": RAMP["white"][1]}
	c.art(34 if c.facing == "side" else 34, 24, """
OOOO
OwWO
OOOO
""", legend)


def neck_tie(c: Canvas):
	"""A long red necktie down the shirt front (below the scarf)."""
	cx = c.cx
	legend = L(k="red0", K="red1", S="red2")
	if c.facing == "up":
		c.art(int(cx - 6), 24, """
kkkkkkkkkkkk
""", legend)
		return
	if c.facing == "side":
		c.art(int(cx + 2), 28, """
SK
Kk
Kk
.k
""", legend)
		return
	c.art(int(cx - 2), 28, """
.SK.
.Kk.
.KK.
SKKk
SKKk
.Kk.
""", legend)


def back_shield(c: Canvas):
	"""A round shield on the back: wood, metal rim, gold boss."""
	cx = c.cx
	if c.facing == "up":
		c.ellipse(cx, 32, 9, 9, "metal")
		c.ellipse(cx, 32, 7, 7, "brown")
		c.ellipse(cx, 32, 1.6, 1.6, "gold")
		return
	if c.facing == "side":
		c.ellipse(cx - 9, 31, 3, 9, "metal")
		c.ellipse(cx - 9, 31, 1.6, 7, "brown")
		return
	c.ellipse(cx, 31, 12, 10, "metal")
	c.ellipse(cx, 31, 10, 8, "brown")


def back_dragon(c):
	_wings(c, [(14, 19, 12, 6, 25, "green", _membrane), (10, 27, 6, 3, -15, "green", _membrane)])


HATS += [("backcap", "Backwards Cap", hat_backcap), ("newsboy", "Flat Cap", hat_newsboy)]
FACES += [("warpaint", "War Paint", face_warpaint), ("plaster", "Plaster", face_plaster)]
NECKS += [("tie", "Necktie", _lowered(neck_tie))]
BACKS += [("shield", "Shield", back_shield), ("dragon", "Dragon Wings", back_dragon)]

OVERLAY_CATEGORIES = {"hat": HATS, "face": FACES, "neck": NECKS, "back": BACKS}


# ---------------------------------------------------------------------- build
def build_overlay(draw, mop, offsets) -> list[list[list[int]]]:
	"""Slots per frame for one item: its picture per facing at HEAD_OFFSET,
	outlined where it meets the background (not where it sits on the body).
	`mop` is the body that is solid under every hairstyle (slots, 0 = clear)."""
	pics = {}
	for facing in ("down", "up", "side"):
		cv = Canvas(facing)
		draw(cv)
		pics[facing] = cv.px
	out = []
	for f in range(M.FRAMES):
		facing = M.FACING_OF[f]
		dy = offsets[f]
		slots = [[M.S_CLEAR] * M.FW for _ in range(M.FW)]
		for (x, y), s in pics[facing].items():
			yy = y + dy
			if 0 <= x < M.FW and 0 <= yy < M.FW:
				slots[yy][x] = s
		body = mop[f]
		add = []
		for y in range(M.FW):
			for x in range(M.FW):
				if slots[y][x] in (M.S_CLEAR, OUT):
					continue
				for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
					nx, ny = x + ax, y + ay
					if not (0 <= nx < M.FW and 0 <= ny < M.FW):
						continue
					if slots[ny][nx] == M.S_CLEAR and body[ny][nx] == M.S_CLEAR:
						add.append((nx, ny))
		for (x, y) in add:
			slots[y][x] = OUT
		# Pixels on the frame border can't be outlined outside: make them outline.
		for y in range(M.FW):
			for x in range(M.FW):
				if slots[y][x] not in (M.S_CLEAR, OUT) and (x in (0, M.FW - 1) or y in (0, M.FW - 1)):
					slots[y][x] = OUT
		out.append(slots)
	return out
