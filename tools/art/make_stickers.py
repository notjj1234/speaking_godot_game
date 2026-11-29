"""Title-screen stickers in the game's pixel style.

Writes gui/title_decor/stickers/<id>.png and gui/title_decor/sticker_tables.gd
(class_name StickerTables). Every sticker gets the same sticker look: a 1 px
white rim and the #150918 outline around its silhouette.

Sources:
- crops of the game's own art (enemies, items, weapons, the chest, NPCs, the
  hero in every outfit) - authentic by construction;
- small drawings below (hearts, stars, gifts...), in the hero sheet's colours;
- rare ones (unlocked from chests and bosses): gold / rainbow versions and
  trophies. "bob" stickers bounce gently on the title screen.

Run from tools/art:  python make_stickers.py
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "gui/title_decor/stickers"
TABLES = ROOT / "gui/title_decor/sticker_tables.gd"
OUTLINE = (0x15, 0x09, 0x18, 255)
WHITE = (255, 255, 255, 255)
NL = chr(10)

PAL = {
	"O": "150918", "W": "ffffff", "w": "dce2ec", "s": "9badb7", "S": "5c5a72",
	"r": "a30a0a", "R": "d95763", "q": "ac3232", "p": "eb8e97", "P": "ffb0d8",
	"y": "fbf236", "Y": "eeb52f", "o": "df7126", "n": "8f563b", "N": "663931", "t": "d9a066",
	"g": "70d070", "G": "34903c", "h": "1e5a2a", "b": "5a7ce0", "B": "3048a8", "c": "8ac8f0", "C": "cfeeff",
	"v": "9060d8", "V": "5e30a0", "k": "3c3a4c", "K": "24222e", "m": "ffe6c4", "M": "ffcc9f",
}

GOLD = ["a86a18", "df7126", "eeb52f", "fbf236", "fff8b0"]
RAINBOW = ["e04a50", "df7126", "fbf236", "70d070", "5a7ce0", "9060d8"]


def rgb(h: str) -> tuple[int, int, int, int]:
	return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


# ---------------------------------------------------------------- drawings
DRAW = {
	"heart": """
.qq.qq.
qRRqRRq
qRWRRRq
qRRRRRq
.qRRRq.
..qRq..
...q...
""",
	"star": """
....Y....
....Y....
...YyY...
YYYYyyYYY
.YyyyyyY.
..YyyyY..
..YyYyY..
.YY...YY.
.Y.....Y.
""",
	"sparkle": """
...y...
...y...
..yWy..
yyWWWyy
..yWy..
...y...
...y...
""",
	"rainbow": """
....rrrrrr....
..rroooooorr..
.roooyyyyooor.
roYyyggggyyYor
roygggbbgggyor
roygbb..bbgyor
WWWgb....bgWWW
WWWWW....WWWWW
""",
	"sun": """
....y..y....
.y..yyyy..y.
..yyYyyYyy..
..yYyyyyYy..
yyyyyyyyyyyy
..yyyyyyyy..
..yYyyyyYy..
..yyYYYYyy..
.y..yyyy..y.
....y..y....
""",
	"moon": """
...YYYY.
..YyyY..
.YyyY...
.YyY....
YyyY....
YyyY....
YyyyY...
.YyyyY..
.YyyyyYY
..YYyyY.
....YY..
""",
	"cloud": """
....wwww....
...wWWWWw...
.wwWWWWWWw..
wWWWWWWWWWww
wWWWWWWWWWWw
.wsswwsswws.
""",
	"flower": """
..PP.PP..
.PPPPPPP.
..PPyPP..
.PPyyyPP.
..PPyPP..
.PPPPPPP.
..PP.PP..
....G....
..GGG....
....G.GG.
....GG...
""",
	"mushroom": """
...rrrrr...
.rrWrrRrrr.
rRRRRrWWrRr
rWWRRRWWRRr
rRRRRRRRRRr
...wmmmw...
...wmmmw...
...wmmmw...
....www....
""",
	"note": """
....kkk
....kKk
....k..
....k..
....k..
.kkkk..
kKKKk..
kKKk...
.kk....
""",
	"balloon": """
..RRRR..
.RWRRRR.
RWRRRRRR
RRRRRRRR
RRRRRRRq
.RRRRRq.
..qRRq..
...qq...
....k...
...k....
....k...
.....k..
""",
	"cake": """
....y.......
....r.......
...wWw......
..wWWWWWw...
.pPPPPPPPPp.
.pRpRpRpRpp.
.WWWWWWWWWW.
.nnnnnnnnnn.
.ttttttttttN
.nnnnnnnnnnN
""",
	"crown": """
y...y...y
Yy.YyY.yY
YyyYyYyyY
YyYyrYyYY
YYYYYYYYY
YrYbYgYrY
YYYYYYYYY
""",
	"bubble": """
.wwwwwwww.
wWWWWkWWWw
wWWWWkWWWw
wWWWWkWWWw
wWWWWWWWWw
wWWWWkWWWw
.wwwwwwww.
...ww.....
..w.......
""",
	"trophy": """
YyyyyyyyY
YyWyyyyyY
YYyyyyyYY
Y.YyyyY.Y
.YYYyYYY.
...YYY...
....Y....
...YYY...
..YyyyY..
..YYYYY..
""",
	"diamond": """
.CCCCCC.
CWCCcCCc
CCcccccB
.CccccB.
..CccB..
...CB...
""",
}


def gift(box: str, ribbon: str) -> str:
	t = """
...RR.RR...
..R..R..R..
...RRRRR...
BBBBBRBBBBB
BbbbbRbbbbB
BBBBBRBBBBB
.bbbbRbbbb.
.bbbbRbbbb.
.bbbbRbbbb.
.BBBBRBBBB.
"""
	return t.replace("B", box.upper()).replace("b", box).replace("R", ribbon)


GIFTS = {"gift_red": ("q", "y"), "gift_blue": ("b", "W"), "gift_green": ("g", "R"), "gift_purple": ("v", "y")}
for _gid, (_box, _rib) in GIFTS.items():
	DRAW[_gid] = gift(_box, _rib)
# gift() letters: box dark = upper letter, so map those too.
PAL["Q"] = "6e1820"


def draw(text: str) -> Image.Image:
	rows = [r for r in text.strip(NL).split(NL)]
	w = max(len(r) for r in rows)
	im = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
	for y, row in enumerate(rows):
		for x, ch in enumerate(row):
			if ch != "." and ch in PAL:
				im.putpixel((x, y), rgb(PAL[ch]))
	return im


# ------------------------------------------------------------------ crops
def trim(im: Image.Image) -> Image.Image:
	box = im.getbbox()
	return im.crop(box) if box else im


def cell(path: str, col: int, row: int, w: int, h: int) -> Image.Image:
	im = Image.open(ROOT / path).convert("RGBA")
	return trim(im.crop((col * w, row * h, col * w + w, row * h + h)))


def tint(im: Image.Image, ramp: list[str]) -> Image.Image:
	"""Recolour by brightness onto a ramp (gold, rainbow rows...)."""
	out = im.copy()
	px = out.load()
	cols = [rgb(h) for h in ramp]
	for y in range(out.height):
		for x in range(out.width):
			r, g, b, a = px[x, y]
			if not a or (r, g, b) == OUTLINE[:3]:
				continue
			lum = (r * 3 + g * 5 + b * 2) / 2550.0
			px[x, y] = cols[min(len(cols) - 1, int(lum * len(cols)))]
	return out


def rainbow_rows(im: Image.Image) -> Image.Image:
	out = im.copy()
	px = out.load()
	h = out.height
	for y in range(h):
		c = rgb(RAINBOW[min(len(RAINBOW) - 1, y * len(RAINBOW) // h)])
		for x in range(out.width):
			if px[x, y][3] and px[x, y][:3] != OUTLINE[:3]:
				px[x, y] = c
	return out


def sticker(im: Image.Image) -> Image.Image:
	"""1 px white rim, then the outline, around the silhouette."""
	w, h = im.width + 4, im.height + 4
	base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	base.alpha_composite(im, (2, 2))
	src = base.load()
	solid = {(x, y) for y in range(h) for x in range(w) if src[x, y][3]}

	def grow(s):
		return s | {(x + dx, y + dy) for (x, y) in s for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
			if 0 <= x + dx < w and 0 <= y + dy < h}
	rim = grow(solid) - solid
	edge = grow(solid | rim) - solid - rim
	out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	px = out.load()
	for p in edge:
		px[p] = OUTLINE
	for p in rim:
		px[p] = WHITE
	out.alpha_composite(base)
	return out


def on_top(base: Image.Image, hat: Image.Image) -> Image.Image:
	"""Stack `hat` over the top middle of `base` (a crown on the slime king)."""
	w = max(base.width, hat.width)
	h = base.height + hat.height - 2
	out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	out.alpha_composite(base, ((w - base.width) // 2, hat.height - 2))
	out.alpha_composite(hat, ((w - hat.width) // 2, 0))
	return out


# ------------------------------------------------------------------ catalog
def catalog() -> list[tuple[str, str, Image.Image, bool, bool]]:
	"""(id, name, image, rare, bob) in tray order."""
	S: list[tuple[str, str, Image.Image, bool, bool]] = []

	def add(sid, name, im, rare=False, bob=False):
		S.append((sid, name, im, rare, bob))
	for sid, name in (("heart", "Heart"), ("star", "Star"), ("sparkle", "Sparkle"), ("rainbow", "Rainbow"),
			("sun", "Sun"), ("moon", "Moon"), ("cloud", "Cloud"), ("flower", "Flower"), ("mushroom", "Mushroom"),
			("note", "Music Note"), ("balloon", "Balloon"), ("cake", "Cake"), ("crown", "Crown"), ("bubble", "Shout")):
		add(sid, name, draw(DRAW[sid]), bob=sid in ("sparkle", "balloon"))
	for gid, name in (("gift_red", "Red Gift"), ("gift_blue", "Blue Gift"), ("gift_green", "Green Gift"),
			("gift_purple", "Purple Gift")):
		add(gid, name, draw(DRAW[gid]), bob=True)
	enemies = [("slime", "Slime", "enemies/slime/Slime.png", 64, 64), ("beetle", "Beetle", "enemies/beetle/Beetle.png", 64, 64),
		("goblin", "Goblin", "enemies/goblin/goblin.png", 64, 64), ("bandit", "Bandit", "enemies/bandit/bandit.png", 64, 64),
		("skeleton", "Skeleton", "enemies/skeleton/skeleton.png", 64, 64), ("orc", "Orc", "enemies/orc/orc.png", 64, 64)]
	crops = {}
	for sid, name, path, w, h in enemies:
		crops[sid] = cell(path, 0, 0, w, h)
		add(sid, name, crops[sid])
	for sid, name, col in (("gem", "Gem", 0), ("potion", "Potion", 1), ("stone", "Stone", 2), ("apple", "Apple", 6),
			("key", "Key", 7)):
		crops[sid] = cell("items/Sprites/items.png", col, 0, 32, 32)
		add(sid, name, crops[sid])
	for wid in ("stick", "sword", "spear", "axe", "staff", "hammer"):
		crops["w_" + wid] = trim(Image.open(ROOT / ("items/weapons/sprites/%s.png" % wid)).convert("RGBA"))
		add("w_" + wid, wid.capitalize(), crops["w_" + wid])
	crops["chest"] = cell("interactables/treasure_chest/treasure-chest.png", 0, 0, 64, 64)
	add("chest", "Chest", crops["chest"])
	for nid, name, path in (("smith", "Smith", "npc/sprites/npc_sprite.png"), ("trainer", "Trainer", "npc/sprites/npc_sprite_02.png"),
			("cook", "Cook", "npc/sprites/npc_sprite_03.png")):
		add("npc_" + nid, name, cell(path, 0, 0, 40, 64))
	for nid, name in (("tailor", "Mira"), ("collector", "Pip"), ("scout", "Wren"), ("bard", "Lyra")):
		add("npc_" + nid, name, cell("npc/sprites/hero_style/%s.png" % nid, 0, 0, 64, 64))
	import look_data
	for oid, name, _look in look_data.OUTFITS:
		add("hero_" + oid, name, trim(Image.open(ROOT / ("player/Sprites/look/icon_outfit_%s.png" % oid)).convert("RGBA")))
	# Rare: from chests and bosses.
	add("gift_gold", "Golden Gift", tint(draw(DRAW["gift_red"]), GOLD), rare=True, bob=True)
	add("gift_rainbow", "Rainbow Gift", rainbow_rows(draw(DRAW["gift_blue"])), rare=True, bob=True)
	add("gold_heart", "Gold Heart", tint(draw(DRAW["heart"]), GOLD), rare=True)
	add("gold_star", "Gold Star", tint(draw(DRAW["star"]), GOLD), rare=True, bob=True)
	add("rainbow_star", "Rainbow Star", rainbow_rows(draw(DRAW["star"])), rare=True, bob=True)
	add("trophy", "Trophy", draw(DRAW["trophy"]), rare=True)
	add("diamond", "Diamond", draw(DRAW["diamond"]), rare=True, bob=True)
	add("gold_slime", "Gold Slime", tint(crops["slime"], GOLD), rare=True)
	add("king_slime", "Slime King", on_top(crops["slime"], draw(DRAW["crown"])), rare=True)
	add("gold_sword", "Gold Sword", tint(crops["w_sword"], GOLD), rare=True)
	add("gold_chest", "Gold Chest", tint(crops["chest"], GOLD), rare=True)
	add("gold_gem", "Gold Gem", tint(crops["gem"], GOLD), rare=True)
	add("gold_crown", "Big Crown", draw(DRAW["crown"]).resize((18, 14), Image.NEAREST), rare=True)
	add("ghost_skeleton", "Ghost Bones", tint(crops["skeleton"], ["5a8ab8", "8ac8f0", "cfeeff", "ffffff"]), rare=True)
	return S


def tables_gd(items) -> str:
	ids = [s[0] for s in items]
	lines = [
		"class_name StickerTables",
		"## GENERATED by tools/art/make_stickers.py - do not edit by hand.",
		"",
		"const DIR := \"res://gui/title_decor/stickers/\"",
		"const IDS := [%s]" % ", ".join('"%s"' % i for i in ids),
		"const NAMES := {%s}" % ", ".join('"%s": "%s"' % (s[0], s[1]) for s in items),
		"const RARE := [%s]" % ", ".join('"%s"' % s[0] for s in items if s[3]),
		"const BOB := [%s]" % ", ".join('"%s"' % s[0] for s in items if s[4]),
	]
	return NL.join(lines) + NL


def main() -> int:
	OUT.mkdir(parents=True, exist_ok=True)
	items = catalog()
	seen = set()
	for sid, name, im, _rare, _bob in items:
		assert sid not in seen, sid
		assert all(ord(ch) < 128 for ch in name), name
		seen.add(sid)
		sticker(im).save(OUT / ("%s.png" % sid))
	TABLES.write_text(tables_gd(items), encoding="utf-8", newline=NL)
	print("wrote %d stickers (%d rare)" % (len(items), sum(1 for s in items if s[3])))
	return 0


if __name__ == "__main__":
	sys.exit(main())
