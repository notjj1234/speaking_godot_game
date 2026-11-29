"""Hero looks: everything the camp mirror can change, derived from PlayerSprite03.

The hero is drawn through a palette shader (player/look/hero_palette.gdshader):
every pixel of a *parts map* stores a palette slot in its red channel, and the
look picks the colours of each slot. So a colour option is just a ramp, and a
shape option (hairstyle, hat, glasses...) is a parts map drawn in slot letters.

    python tools/art/make_looks.py              # write maps, overlays, icons, .tres
    python tools/art/make_looks.py --check      # assert the default look == PlayerSprite03
    python tools/art/make_looks.py --preview DIR  # contact sheets to inspect

Never writes PlayerSprite02.png / PlayerSprite03.png.

How shapes stay aligned: the head is rigid in this sheet. Every frame's head is
the facing's idle reference frame (0 down, 3 up, 6 side) moved down 0-2 px, so
a hat drawn once per facing is pasted at HEAD_OFFSET[frame] on all 33 frames.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import look_data  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "player/Sprites/PlayerSprite03.png"
SPRITES = ROOT / "player/Sprites/look"
RES = ROOT / "player/look"
FW = 64
FRAMES = 33
COLS = 16

FACING_FRAMES = {
	"down": [0, 1, 2, 9, 10, 11, 12, 21, 22, 23, 30],
	"up": [3, 4, 5, 13, 14, 15, 16, 24, 25, 26, 31],
	"side": [6, 7, 8, 17, 18, 19, 20, 27, 28, 29, 32],
}
REF = {"down": 0, "up": 3, "side": 6}
FACING_OF = {f: k for k, fs in FACING_FRAMES.items() for f in fs}

# ---------------------------------------------------------------- palette slots
S_CLEAR = 0
S_OUTLINE = 1
S_HAIR = 2  # 2..7, dark -> light
S_CAPE = 8  # 8..10
S_SKIN = 11  # 11..13 tones, 14 face shade, 15 blush / mouth
S_SHIRT = 16  # 16..19
S_PANTS = 20  # 20..22
S_BOOTS = 23  # 23..25 (boots + belt)
S_GLOVES = 26  # 26..28
S_IRIS = 29
S_EYE_WHITE = 30
S_METAL = 31  # 31..33
S_FIXED = 34  # 34..63: fixed overlay colours (FIXED_COLORS order)
SLOTS = 64

HAIR_SRC = ["3b0404", "730e1d", "a30a0a", "ac3232", "d95763", "eb8e97"]
CAPE_SRC = ["323c39", "356c56", "37946e"]
SKIN_SRC = ["ffa88d", "ffcc9f", "ffe6c4"]
SHIRT_SRC = ["88949a", "9badb7", "c7d1d7", "ffffff"]
PANTS_SRC = ["383d3d", "515454", "696a6a"]
LEATHER_SRC = ["663931", "8f563b", "d9a066"]
METAL_SRC = ["df7126", "eeb52f", "fbf236"]
OUTLINE = "150918"
FACE_SHADE, BLUSH = "a30a0a", "d95763"
IRIS, EYE_WHITE = "37946e", "9badb7"


def rgb(h: str) -> tuple[int, int, int]:
	return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def hexof(c) -> str:
	return "%02x%02x%02x" % tuple(c[:3])


def frame_origin(f: int) -> tuple[int, int]:
	return (f % COLS) * FW, (f // COLS) * FW


def load_frames(path: Path = SRC) -> list[list[list[tuple]]]:
	"""frames[f][y][x] = RGBA tuple."""
	im = Image.open(path).convert("RGBA")
	px = im.load()
	out = []
	for f in range(FRAMES):
		ox, oy = frame_origin(f)
		out.append([[px[ox + x, oy + y] for x in range(FW)] for y in range(FW)])
	return out


# --------------------------------------------------------------- head offsets
HEAD_ROWS = range(6, 24)


def head_offsets(frames) -> dict[int, int]:
	"""dy per frame so the facing's reference head lines up (rigid match)."""
	out = {}
	for facing, fs in FACING_FRAMES.items():
		ref = frames[REF[facing]]
		pts = [(x, y, ref[y][x]) for y in HEAD_ROWS for x in range(FW) if ref[y][x][3]]
		for f in fs:
			fr = frames[f]
			best = None
			for dy in range(-3, 4):
				m = sum(1 for x, y, c in pts if 0 <= y + dy < FW and fr[y + dy][x] == c)
				if best is None or m > best[0]:
					best = (m, dy)
			out[f] = best[1]
	return out


def face_boxes(frames) -> dict[str, tuple[int, int, int, int] | None]:
	"""Per facing: bbox (x0, y0, x1, y1 inclusive) of skin in the reference
	head, grown by 1. None when the face is hidden (up)."""
	skin = {rgb(h) for h in SKIN_SRC}
	out = {}
	for facing, ref_f in REF.items():
		ref = frames[ref_f]
		pts = [(x, y) for y in range(0, 32) for x in range(FW) if ref[y][x][3] and ref[y][x][:3] in skin]
		if len(pts) < 4:
			out[facing] = None
			continue
		xs = [p[0] for p in pts]
		ys = [p[1] for p in pts]
		out[facing] = (min(xs) - 1, min(ys) - 1, max(xs) + 1, max(ys) + 1)
	return out


def eye_rows(frames, boxes) -> dict[str, tuple[int, int] | None]:
	"""Per facing: the rows (inclusive) holding eye whites in the reference face."""
	white = rgb(EYE_WHITE)
	out = {}
	for facing, ref_f in REF.items():
		box = boxes[facing]
		ref = frames[ref_f]
		ys = [y for y in range(64) for x in range(64) if box and box[0] <= x <= box[2] and box[1] <= y <= box[3] and ref[y][x][3] and ref[y][x][:3] == white]
		out[facing] = (min(ys) - 1, max(ys) + 1) if ys else None
	return out


# ------------------------------------------------------------------- labelling
# {frame: {(x, y): slot}} for pixels the rules get wrong (filled in after
# inspecting the label sheet).
LABEL_OVERRIDES: dict[int, dict[tuple[int, int], int]] = {
	# Stun (down): his shut eyes are drawn in the hair's #a30a0a.
	30: {(28, 22): S_SKIN + 3, (29, 22): S_SKIN + 3, (34, 22): S_SKIN + 3, (35, 22): S_SKIN + 3},
}


def _components(fr, colours: set) -> list[list[tuple[int, int]]]:
	seen = set()
	comps = []
	for y in range(FW):
		for x in range(FW):
			if (x, y) in seen or not fr[y][x][3] or fr[y][x][:3] not in colours:
				continue
			stack = [(x, y)]
			seen.add((x, y))
			comp = []
			while stack:
				a, b = stack.pop()
				comp.append((a, b))
				for dx in (-1, 0, 1):
					for dy in (-1, 0, 1):
						n = (a + dx, b + dy)
						if 0 <= n[0] < FW and 0 <= n[1] < FW and n not in seen:
							c = fr[n[1]][n[0]]
							if c[3] and c[:3] in colours:
								seen.add(n)
								stack.append(n)
			comps.append(comp)
	return comps


def label(frames) -> list[list[list[int]]]:
	"""slots[f][y][x] for PlayerSprite03 (the default "mop" parts map)."""
	offsets = head_offsets(frames)
	boxes = face_boxes(frames)
	eyes = eye_rows(frames, boxes)
	unique = {rgb(OUTLINE): S_OUTLINE}
	for i, h in enumerate(HAIR_SRC):
		unique[rgb(h)] = S_HAIR + i
	for i, h in enumerate(CAPE_SRC):
		unique[rgb(h)] = S_CAPE + i
	for i, h in enumerate(SKIN_SRC):
		unique[rgb(h)] = S_SKIN + i
	for i, h in enumerate(SHIRT_SRC):
		unique[rgb(h)] = S_SHIRT + i
	for i, h in enumerate(PANTS_SRC):
		unique[rgb(h)] = S_PANTS + i
	for i, h in enumerate(METAL_SRC):
		unique[rgb(h)] = S_METAL + i
	leather = {rgb(h): i for i, h in enumerate(LEATHER_SRC)}
	skin = {rgb(h) for h in SKIN_SRC}
	out = []
	for f in range(FRAMES):
		fr = frames[f]
		slots = [[S_CLEAR] * FW for _ in range(FW)]
		box = boxes[FACING_OF[f]]
		rows = eyes[FACING_OF[f]]
		dy = offsets[f]

		def in_eyes(x, y):
			return in_face(x, y) and rows is not None and rows[0] + dy <= y <= rows[1] + dy

		def in_face(x, y):
			return box is not None and box[0] <= x <= box[2] and box[1] + dy <= y <= box[3] + dy

		def touches_skin(x, y):
			for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				nx, ny = x + ax, y + ay
				if 0 <= nx < FW and 0 <= ny < FW and fr[ny][nx][3] and fr[ny][nx][:3] in skin:
					return True
			return False

		# Leather: boots are the low components, a lone scrap at belt height is
		# the belt (follows boots), the rest are gloves.
		leather_slot = {}
		for comp in _components(fr, set(leather)):
			top = min(p[1] for p in comp)
			belt = len(comp) <= 5 and 35 <= top <= 40
			base = S_BOOTS if top >= 45 or belt else S_GLOVES
			for x, y in comp:
				leather_slot[(x, y)] = base + leather[fr[y][x][:3]]
		for y in range(FW):
			for x in range(FW):
				c = fr[y][x]
				if not c[3]:
					continue
				if c[3] != 255:
					raise SystemExit("frame %d (%d,%d): partial alpha %d" % (f, x, y, c[3]))
				h = hexof(c)
				if (x, y) in leather_slot:
					s = leather_slot[(x, y)]
				elif h in (FACE_SHADE, BLUSH) and in_face(x, y) and touches_skin(x, y):
					s = S_SKIN + 3 if h == FACE_SHADE else S_SKIN + 4
				elif h == IRIS and in_eyes(x, y):
					s = S_IRIS
				elif h == EYE_WHITE and in_eyes(x, y):
					s = S_EYE_WHITE
				elif c[:3] in unique:
					s = unique[c[:3]]
				else:
					raise SystemExit("frame %d (%d,%d): unknown colour #%s" % (f, x, y, h))
				slots[y][x] = s
		# Jaw and cheek shading below the eyes: face-shade / blush pixels that
		# touch the face already found are face too (spread until stable).
		if rows is not None:
			changed = True
			while changed:
				changed = False
				for y in range(rows[1] + dy, FW):
					for x in range(FW):
						h = hexof(fr[y][x]) if fr[y][x][3] else ""
						if h not in (FACE_SHADE, BLUSH) or slots[y][x] in (S_SKIN + 3, S_SKIN + 4) or not in_face(x, y):
							continue
						for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
							nx, ny = x + ax, y + ay
							if 0 <= nx < FW and 0 <= ny < FW and slots[ny][nx] in (S_SKIN + 3, S_SKIN + 4):
								slots[y][x] = S_SKIN + 3 if h == FACE_SHADE else S_SKIN + 4
								changed = True
								break
		for (x, y), s in LABEL_OVERRIDES.get(f, {}).items():
			slots[y][x] = s
		out.append(slots)
	return out


# --------------------------------------------------------------------- palette
def default_palette() -> list[str | None]:
	pal: list[str | None] = [None] * SLOTS
	pal[S_OUTLINE] = OUTLINE
	for i, h in enumerate(HAIR_SRC):
		pal[S_HAIR + i] = h
	for i, h in enumerate(CAPE_SRC):
		pal[S_CAPE + i] = h
	for i, h in enumerate(SKIN_SRC + [FACE_SHADE, BLUSH]):
		pal[S_SKIN + i] = h
	for i, h in enumerate(SHIRT_SRC):
		pal[S_SHIRT + i] = h
	for i, h in enumerate(PANTS_SRC):
		pal[S_PANTS + i] = h
	for i, h in enumerate(LEATHER_SRC):
		pal[S_BOOTS + i] = h
		pal[S_GLOVES + i] = h
	pal[S_IRIS] = IRIS
	pal[S_EYE_WHITE] = EYE_WHITE
	for i, h in enumerate(METAL_SRC):
		pal[S_METAL + i] = h
	return pal


def palette_for(look: dict[str, str]) -> list[str | None]:
	"""The default palette with each colour category's chosen ramp applied."""
	pal = default_palette()
	for cat, (options, base, n) in look_data.COLOR_CATEGORIES.items():
		want = look.get(cat)
		for oid, _name, ramp in options:
			if oid == want:
				for i, h in enumerate(ramp.split()[:n]):
					pal[base + i] = h
	return pal


def strip(slots_frames, pal, frames=(0, 6, 3), scale=3) -> Image.Image:
	"""A few frames side by side, scaled (for contact sheets)."""
	full = render(slots_frames, pal)
	out = Image.new("RGBA", (len(frames) * 48 * scale, 56 * scale), (0, 0, 0, 0))
	for i, f in enumerate(frames):
		ox, oy = frame_origin(f)
		cell = full.crop((ox + 8, oy + 4, ox + 56, oy + 60)).resize((48 * scale, 56 * scale), Image.NEAREST)
		out.paste(cell, (i * 48 * scale, 0), cell)
	return out


def color_sheet(slots_frames) -> Image.Image:
	"""Every colour option: one row per category, frames down/side/up each."""
	cats = look_data.COLOR_CATEGORIES
	cell = strip(slots_frames, default_palette())
	cols = max(len(v[0]) for v in cats.values())
	sheet = Image.new("RGBA", (cols * cell.width, len(cats) * cell.height), (70, 74, 100, 255))
	for r, (cat, (options, _b, _n)) in enumerate(cats.items()):
		for c, (oid, _name, _ramp) in enumerate(options):
			im = strip(slots_frames, palette_for({cat: oid}))
			sheet.paste(im, (c * cell.width, r * cell.height), im)
	return sheet


def render(slots_frames, pal) -> Image.Image:
	im = Image.new("RGBA", (COLS * FW, 3 * FW), (0, 0, 0, 0))
	px = im.load()
	for f, slots in enumerate(slots_frames):
		ox, oy = frame_origin(f)
		for y in range(FW):
			for x in range(FW):
				s = slots[y][x]
				if s:
					px[ox + x, oy + y] = rgb(pal[s]) + (255,)
	return im


def parts_image(slots_frames) -> Image.Image:
	"""The map the shader reads: R = slot, A = 255 where solid."""
	im = Image.new("RGBA", (COLS * FW, 3 * FW), (0, 0, 0, 0))
	px = im.load()
	for f, slots in enumerate(slots_frames):
		ox, oy = frame_origin(f)
		for y in range(FW):
			for x in range(FW):
				if slots[y][x]:
					px[ox + x, oy + y] = (slots[y][x], 0, 0, 255)
	return im


# --------------------------------------------------------------------- preview
DEBUG = {
	S_OUTLINE: "000000", S_IRIS: "00ffff", S_EYE_WHITE: "ffffff",
	S_SKIN + 3: "ff00ff", S_SKIN + 4: "ff80ff",
}
for _i in range(6):
	DEBUG[S_HAIR + _i] = ["602000", "803000", "a04000", "c05000", "e06000", "ff7000"][_i]
for _i in range(3):
	DEBUG[S_CAPE + _i] = ["004000", "006000", "008000"][_i]
	DEBUG[S_SKIN + _i] = ["c0a080", "d0b090", "e0c0a0"][_i]
	DEBUG[S_PANTS + _i] = ["202060", "303080", "4040a0"][_i]
	DEBUG[S_BOOTS + _i] = ["600000", "900000", "c00000"][_i]
	DEBUG[S_GLOVES + _i] = ["606000", "909000", "c0c000"][_i]
	DEBUG[S_METAL + _i] = ["ff8000", "ffb000", "ffe000"][_i]
for _i in range(4):
	DEBUG[S_SHIRT + _i] = ["707070", "909090", "b0b0b0", "d0d0d0"][_i]


def label_sheet(slots_frames, scale: int = 4) -> Image.Image:
	pal = [DEBUG.get(s, "ff0000") for s in range(SLOTS)]
	return render(slots_frames, pal).resize((COLS * FW * scale, 3 * FW * scale), Image.NEAREST)


# ------------------------------------------------------------------- resources
CATEGORIES = ["hair", "style", "skin", "eyes", "cape", "shirt", "pants", "boots", "gloves",
	"metal", "hat", "face", "neck", "back", "body", "bottom"]
# Overlay layers in drawing order ("back" sits behind the body unless facing up).
OVERLAY_ORDER = ("back", "body", "bottom", "neck", "face", "hat")
# The first option of these overlay categories is "no overlay" (today's hero).
DEFAULT_SHAPE = {"hat": ("none", "None"), "face": ("none", "None"), "neck": ("none", "None"),
	"back": ("none", "None"), "body": ("boy", "Boy"), "bottom": ("pants", "Pants")}
ICON_BOX = {"back": (8, 0, 56, 48), "neck": (20, 14, 44, 38), "bottom": (16, 34, 48, 58)}
OPTION_SCRIPT = "res://player/look/look_option.gd"
OUTFIT_SCRIPT = "res://player/look/look_outfit.gd"


def _color_literal(hexes: list[str]) -> str:
	vals = []
	for h in hexes:
		r, g, b = rgb(h)
		vals.append("%s, %s, %s, 1" % (_f(r), _f(g), _f(b)))
	return "PackedColorArray(%s)" % ", ".join(vals)


def _f(v: int) -> str:
	return ("%.6f" % (v / 255.0)).rstrip("0").rstrip(".") if v not in (0, 255) else str(v // 255)


def option_tres(cat: str, oid: str, name: str, colors: list[str] | None = None,
		parts: str | None = None, overlay: str | None = None, icon: str | None = None,
		parts_girl: str | None = None, overlay_girl: str | None = None) -> str:
	ext = ['[ext_resource type="Script" path="%s" id="1"]' % OPTION_SCRIPT]
	body = ["script = ExtResource(\"1\")", 'id = "%s"' % oid, 'display_name = "%s"' % name, 'category = "%s"' % cat]
	gender = look_data.GENDER.get(cat, {}).get(oid, "")
	if gender:
		body.append('gender = "%s"' % gender)
	n = 2
	for key, path in (("parts", parts), ("overlay", overlay), ("icon", icon), ("parts_girl", parts_girl),
			("overlay_girl", overlay_girl)):
		if path:
			ext.append('[ext_resource type="Texture2D" path="%s" id="%d"]' % (path, n))
			body.append('%s = ExtResource("%d")' % (key, n))
			n += 1
	if colors:
		body.append("colors = " + _color_literal(colors))
	return _tres("LookOption", n, ext, body)


def _tres(script_class: str, steps: int, ext: list[str], body: list[str]) -> str:
	nl = "\n"
	head = '[gd_resource type="Resource" script_class="%s" load_steps=%d format=3]' % (script_class, steps)
	return head + nl + nl + nl.join(ext) + nl + nl + "[resource]" + nl + nl.join(body) + nl


def outfit_tres(oid: str, name: str, look: dict[str, str], icon: str | None) -> str:
	ext = ['[ext_resource type="Script" path="%s" id="1"]' % OUTFIT_SCRIPT]
	body = ["script = ExtResource(\"1\")", 'id = "%s"' % oid, 'display_name = "%s"' % name]
	if look.get("body"):
		body.append('gender = "%s"' % look["body"])
	n = 2
	if icon:
		ext.append('[ext_resource type="Texture2D" path="%s" id="2"]' % icon)
		body.append('icon = ExtResource("2")')
		n = 3
	pairs = ", ".join('"%s": "%s"' % (k, v) for k, v in look.items())
	body.append("look = {%s}" % pairs)
	return _tres("LookOutfit", n, ext, body)


def tables_gd(ids: dict[str, list[str]], outfits: list[str], base_palette: list[str | None]) -> str:
	lines = [
		"class_name LookTables",
		"## GENERATED by tools/art/make_looks.py - do not edit by hand.",
		"## Option ids per category (first = default), outfit ids, palette slots.",
		"",
		"const CATEGORIES := %s" % _gd_list(CATEGORIES),
		"const IDS := {",
	]
	for cat in CATEGORIES:
		lines.append('	"%s": %s,' % (cat, _gd_list(ids[cat])))
	lines.append("}")
	lines.append("const OUTFITS := %s" % _gd_list(outfits))
	lines.extend(gender_tables(ids))
	bases = {cat: (base, n) for cat, (_o, base, n) in look_data.COLOR_CATEGORIES.items()}
	lines.append("## First palette slot and ramp length of each colour category.")
	lines.append("const SLOT_BASE := {%s}" % ", ".join('"%s": %d' % (c, b[0]) for c, b in bases.items()))
	lines.append("const RAMP_LEN := {%s}" % ", ".join('"%s": %d' % (c, b[1]) for c, b in bases.items()))
	lines.append("## The palette before any option is applied (today's hero + fixed colours).")
	cols = []
	for h in base_palette:
		if h is None:
			cols.append("Color(0, 0, 0, 0)")
		else:
			r, g, b = rgb(h)
			cols.append("Color8(%d, %d, %d)" % (r, g, b))
	lines.append("const BASE_PALETTE: Array[Color] = [%s]" % ", ".join(cols))
	import look_body
	lines.append("## The girl's body (look_body.girl_body): columns taken out below the neck")
	lines.append("## per facing (things outside a dropped column slide 1 px towards GIRL_CX).")
	lines.append("const GIRL_DROP := {%s}" % ", ".join('"%s": %s' % (k, v) for k, v in look_body.GIRL_DROP.items()))
	lines.append("const GIRL_CX := {%s}" % ", ".join('"%s": %d' % (k, v) for k, v in look_body.GIRL_CX.items()))
	lines.append("const FACING_OF := {%s}" % ", ".join('%d: "%s"' % (f, FACING_OF[f]) for f in range(FRAMES)))
	lines.append("## Her narrower head (look_body.girl_head): columns taken out above the neck.")
	lines.append("const HEAD_DROP := {%s}" % ", ".join('"%s": %s' % (k, v) for k, v in look_body.HEAD_DROP.items()))
	return "\n".join(lines) + "\n"


def gender_tables(ids: dict[str, list[str]]) -> list[str]:
	"""GENDER / OUTFIT_GENDER / BODY_SWAP for LookTables, checked: every tag
	names a real option, every swap goes from a body item to a real option
	that doesn't belong to the same body."""
	for cat, tags in look_data.GENDER.items():
		for oid, g in tags.items():
			assert oid in ids[cat], "GENDER: unknown %s/%s" % (cat, oid)
			assert g in ("girl", "boy"), g
	for cat, swaps in look_data.BODY_SWAP.items():
		tags = look_data.GENDER.get(cat, {})
		for a, b in swaps.items():
			assert a in ids[cat] and b in ids[cat], "BODY_SWAP: unknown %s %s -> %s" % (cat, a, b)
			assert tags.get(a) and tags.get(b, "") != tags[a], "BODY_SWAP: %s %s -> %s keeps the body" % (cat, a, b)
	out = ["## Girl / boy items (look_data.GENDER); anything absent is neutral."]
	out.append("const GENDER := {%s}" % ", ".join('"%s": {%s}' % (cat, ", ".join('"%s": "%s"' % kv for kv in tags.items()))
		for cat, tags in look_data.GENDER.items()))
	og = {oid: look["body"] for oid, _n, look in look_data.OUTFITS if look.get("body")}
	out.append("const OUTFIT_GENDER := {%s}" % ", ".join('"%s": "%s"' % kv for kv in og.items()))
	out.append("## Switching Girl / Boy: body-specific item -> its counterpart (look_data.BODY_SWAP).")
	out.append("const BODY_SWAP := {%s}" % ", ".join('"%s": {%s}' % (cat, ", ".join('"%s": "%s"' % kv for kv in sw.items()))
		for cat, sw in look_data.BODY_SWAP.items()))
	return out


NL = chr(10)


def _gd_list(items) -> str:
	return "[%s]" % ", ".join('"%s"' % i for i in items)


def res_path(p: Path) -> str:
	return "res://" + p.relative_to(ROOT).as_posix()


def write_resources(shape_options: dict[str, list[dict]], outfits: list[dict]) -> None:
	"""One .tres per option and outfit, plus look_tables.gd."""
	ids: dict[str, list[str]] = {}
	for cat in CATEGORIES:
		d = RES / cat
		d.mkdir(parents=True, exist_ok=True)
		for old in d.glob("*.tres"):
			old.unlink()
		ids[cat] = []
		if cat in look_data.COLOR_CATEGORIES:
			for oid, name, ramp in look_data.COLOR_CATEGORIES[cat][0]:
				(d / ("%s.tres" % oid)).write_text(option_tres(cat, oid, name, colors=ramp.split()), encoding="utf-8", newline=NL)
				ids[cat].append(oid)
		else:
			for opt in shape_options.get(cat, []):
				(d / ("%s.tres" % opt["id"])).write_text(option_tres(cat, opt["id"], opt["name"], parts=opt.get("parts"),
					overlay=opt.get("overlay"), icon=opt.get("icon"), parts_girl=opt.get("parts_girl"),
					overlay_girl=opt.get("overlay_girl")), encoding="utf-8", newline=NL)
				ids[cat].append(opt["id"])
	od = RES / "outfits"
	od.mkdir(parents=True, exist_ok=True)
	for old in od.glob("*.tres"):
		old.unlink()
	for o in outfits:
		(od / ("%s.tres" % o["id"])).write_text(outfit_tres(o["id"], o["name"], o["look"], o.get("icon")), encoding="utf-8", newline=NL)
	(RES / "look_tables.gd").write_text(tables_gd(ids, [o["id"] for o in outfits], full_base_palette()), encoding="utf-8", newline=NL)


def full_base_palette() -> list[str | None]:
	pal = default_palette()
	for i, h in enumerate(FIXED_COLORS):
		pal[S_FIXED + i] = h
	return pal


# Fixed overlay colours (slots 34+), shared by every hat / face / neck / back drawing.
FIXED_COLORS: list[str] = []



# ---------------------------------------------------------------------- mirror
MIRROR_KEYS = {".": None, "O": OUTLINE, "d": "663931", "w": "8f563b", "h": "d9a066",
	"g": "eeb52f", "y": "fbf236", "b": "5b6ee1", "c": "639bff", "l": "cbdbfc", "W": "ffffff", "k": "3f3f74"}
MIRROR = """
.........OOOOOO.........
.......OOggyyggOO.......
......OgwwwwwwwwgO......
.....OgwOOOOOOOOwgO.....
....OgwOkbbbccllOwgO....
....OwOkbbbcclWWlOwO....
...OgwOkbbbcclWWlOwgO...
...OwOkbbbcclWWllcOwO...
...OwOkbbbcclWlllcOwO...
...OwOkbbccllllcccOwO...
...OwOkbbccllllcccOwO...
...OwOkbbcclllcccbOwO...
...OwOkbbccllcccbbOwO...
...OwOkbbcclccccbbOwO...
...OwOkbbccccccbbbOwO...
...OwOkbbcccccbbbbOwO...
...OwOkbbccccbbbbbOwO...
...OwOkkbbcccbbbbkOwO...
...OgwOkkbbbbbbbkkOwgO..
....OwOOkkkkkkkkOOwO....
....OgwwOOOOOOOOwwgO....
.....OggwwwwwwwwggO.....
......OOOggyyggOOO......
.........OwhwO..........
.........OwhdO..........
.........OwhdO..........
.........OwhdO..........
.........OwhdO..........
.........OwhdO..........
.........OwhdO..........
.........OwhdO..........
........OOwhdOO.........
......OOhhwwwddOO.......
.....OhhwwwwwwdddO......
.....OOOOOOOOOOOOO......
"""


def make_mirror() -> Image.Image:
	rows = [r for r in MIRROR.strip("\n").split("\n")]
	im = Image.new("RGBA", (24, len(rows)), (0, 0, 0, 0))
	for y, row in enumerate(rows):
		for x, ch in enumerate(row):
			h = MIRROR_KEYS.get(ch)
			if h:
				im.putpixel((x, y), rgb(h) + (255,))
	return im


# ------------------------------------------------------------------------ main
def check(slots_frames) -> None:
	src = Image.open(SRC).convert("RGBA")
	got = render(slots_frames, default_palette())
	# Fully transparent pixels count as equal whatever their RGB.
	sp, gp = src.load(), got.load()
	bad = [(x, y) for y in range(src.height) for x in range(src.width) if sp[x, y] != gp[x, y] and (sp[x, y][3] or gp[x, y][3])]
	if bad:
		raise SystemExit("default look != PlayerSprite03: %d pixels differ, first %s" % (len(bad), bad[:5]))
	print("✅ default look is pixel-identical to PlayerSprite03")


GIRL = "@girl"  # key suffix for the girl's version of a style / bottom


def style_maps(frames, mop) -> dict[str, list]:
	"""id -> parts slots for every hairstyle (mop first), then the same on the
	girl's body as "<id>@girl"."""
	import look_shapes
	import look_body
	offsets = head_offsets(frames)
	maps = {"mop": mop}
	for sid, _name, ops in look_shapes.STYLES:
		maps[sid] = look_shapes.build_style(mop, offsets, ops)
	girl = look_body.girl_body(mop, offsets)
	pre = {"mop" + GIRL: girl}
	for sid, _name, ops in look_shapes.STYLES:
		pre[sid + GIRL] = look_shapes.build_style(girl, offsets, ops)
	# Styles are drawn at the boy's coordinates on her body, then her whole
	# head narrows (look_body.girl_head) with the hair on it.
	GIRL_PRE_HEAD.clear()
	GIRL_PRE_HEAD.update(pre)
	for k, v in pre.items():
		maps[k] = look_body.girl_head(v, offsets)
	return maps


# The girl's maps before girl_head (style_maps fills it): worn items are drawn
# against these (as before), and their girl versions narrowed the same way.
GIRL_PRE_HEAD: dict[str, list] = {}
# Worn items that sit on her head get a narrowed girl version.
HEAD_CATS = ("hat", "face", "neck", "back")


def boy_maps(maps: dict[str, list]) -> dict[str, list]:
	return {k: v for k, v in maps.items() if not k.endswith(GIRL)}


def style_names() -> dict[str, str]:
	import look_shapes
	names = {"mop": "Mop"}
	for sid, name, _ops in look_shapes.STYLES:
		names[sid] = name
	return names


def shape_sheet(maps: dict[str, list], frames=(0, 6, 3, 9, 21, 27, 24, 30, 32, 31)) -> Image.Image:
	pal = default_palette()
	rows = [strip(m, pal, frames=frames, scale=3) for m in maps.values()]
	sheet = Image.new("RGBA", (rows[0].width, rows[0].height * len(rows)), (70, 74, 100, 255))
	for i, im in enumerate(rows):
		sheet.paste(im, (0, i * im.height), im)
	return sheet


def icon_for(slots_frames, pal, frame: int = 0, box=(20, 2, 44, 26)) -> Image.Image:
	full = render(slots_frames, pal)
	ox, oy = frame_origin(frame)
	return full.crop((ox + box[0], oy + box[1], ox + box[2], oy + box[3]))


UP_FRAMES = set(FACING_FRAMES["up"])


def common_body(maps: dict[str, list]) -> list:
	"""Per frame, the pixels solid under every hairstyle (others cleared): an
	overlay is outlined wherever any style could leave it on the background."""
	first = next(iter(maps.values()))
	out = []
	for f in range(FRAMES):
		rows = []
		for y in range(FW):
			rows.append([first[f][y][x] if all(m[f][y][x] for m in maps.values()) else S_CLEAR for x in range(FW)])
		out.append(rows)
	return out


def overlay_maps(frames, mop, maps=None) -> dict[str, dict[str, tuple[str, list]]]:
	"""cat -> {id: (name, slots)} for hats, face gear, neck and back items, the
	girl's face and the bottoms (skirts, shorts)."""
	import look_overlays
	import look_body
	offsets = head_offsets(frames)
	maps = maps if maps else style_maps(frames, mop)
	body = common_body({**boy_maps(maps), **GIRL_PRE_HEAD} if GIRL_PRE_HEAD else maps)
	gbody = common_body({k: v for k, v in maps.items() if k.endswith(GIRL)})
	out = {}
	for cat, items in look_overlays.OVERLAY_CATEGORIES.items():
		out[cat] = {}
		for iid, name, draw in items:
			slots = look_overlays.build_overlay(draw, body, offsets)
			out[cat][iid] = (name, slots)
			if cat in HEAD_CATS:
				out[cat][iid + GIRL] = (name, look_body.girl_head(slots, offsets, body=False, under=gbody))
	girl = (maps or {}).get("mop" + GIRL) or look_body.girl_body(mop, offsets)
	out["bottom"] = {}
	for bid, name, make in look_body.BOTTOMS:
		if make:
			out["bottom"][bid] = (name, look_body.build_bottom(make, mop))
			out["bottom"][bid + GIRL] = (name, look_body.build_bottom(make, girl))
	return out


def composite(body_slots, overlays: list[tuple[str, list]], pal) -> Image.Image:
	"""Body + overlays as the game draws them ("back" behind unless facing up)."""
	body = render(body_slots, pal)
	out = Image.new("RGBA", body.size, (0, 0, 0, 0))
	for cat, slots in overlays:
		if cat == "back":
			im = render(slots, pal)
			for f in range(FRAMES):
				if f in UP_FRAMES:
					continue
				ox, oy = frame_origin(f)
				cell = im.crop((ox, oy, ox + FW, oy + FW))
				out.alpha_composite(cell, (ox, oy))
	out.alpha_composite(body)
	for cat, slots in overlays:
		im = render(slots, pal)
		for f in range(FRAMES):
			if cat == "back" and f not in UP_FRAMES:
				continue
			ox, oy = frame_origin(f)
			out.alpha_composite(im.crop((ox, oy, ox + FW, oy + FW)), (ox, oy))
	return out


def overlay_sheet(mop, items: dict, cat: str, frames=(0, 6, 3, 9, 21, 27, 24, 30, 32, 31), scale=3) -> Image.Image:
	pal = full_base_palette()
	rows = []
	for iid, (name, slots) in items.items():
		full = composite(mop, [(cat, slots)], pal)
		row = Image.new("RGBA", (len(frames) * 48 * scale, 60 * scale), (70, 74, 100, 255))
		for i, f in enumerate(frames):
			ox, oy = frame_origin(f)
			cell = full.crop((ox + 8, oy, ox + 56, oy + 60)).resize((48 * scale, 60 * scale), Image.NEAREST)
			row.alpha_composite(cell, (i * 48 * scale, 0))
		rows.append(row)
	sheet = Image.new("RGBA", (rows[0].width, rows[0].height * len(rows)), (70, 74, 100, 255))
	for i, im in enumerate(rows):
		sheet.paste(im, (0, i * im.height))
	return sheet


def render_look(look: dict[str, str], styles: dict[str, list], overlays: dict) -> Image.Image:
	"""The full sheet for a look (style + colours + overlays)."""
	pal = palette_for(look)
	for i, h in enumerate(FIXED_COLORS):
		pal[S_FIXED + i] = h
	girl = look.get("body") == "girl"
	sid = look.get("style", "mop")
	body = styles.get(sid + GIRL) if girl and (sid + GIRL) in styles else styles.get(sid, styles["mop"])
	layers = []
	for cat in OVERLAY_ORDER:
		iid = look.get(cat, "none")
		items = overlays.get(cat, {})
		if girl and (iid + GIRL) in items:
			layers.append((cat, items[iid + GIRL][1]))
		elif iid in items:
			layers.append((cat, items[iid][1]))
	return composite(body, layers, pal)


def outfit_sheet(styles, overlays, scale=3) -> Image.Image:
	cells = []
	for oid, _name, look in look_data.OUTFITS:
		full = render_look(look, styles, overlays)
		row = Image.new("RGBA", (4 * 48 * scale, 60 * scale), (70, 74, 100, 255))
		for i, f in enumerate((0, 6, 3, 21)):
			ox, oy = frame_origin(f)
			cell = full.crop((ox + 8, oy, ox + 56, oy + 60)).resize((48 * scale, 60 * scale), Image.NEAREST)
			row.alpha_composite(cell, (i * 48 * scale, 0))
		cells.append(row)
	sheet = Image.new("RGBA", (cells[0].width * 2, cells[0].height * ((len(cells) + 1) // 2)), (70, 74, 100, 255))
	for i, im in enumerate(cells):
		sheet.paste(im, ((i % 2) * im.width, (i // 2) * im.height))
	return sheet


def main(argv=None) -> int:
	ap = argparse.ArgumentParser()
	ap.add_argument("--check", action="store_true")
	ap.add_argument("--preview", metavar="DIR")
	args = ap.parse_args(argv)
	import look_overlays
	global FIXED_COLORS
	FIXED_COLORS = list(look_overlays.FIXED_COLORS)
	frames = load_frames()
	mop = label(frames)
	check(mop)
	if args.check:
		return 0
	if args.preview:
		out = Path(args.preview)
		out.mkdir(parents=True, exist_ok=True)
		label_sheet(mop).save(out / "labels.png")
		color_sheet(mop).save(out / "colors.png")
		maps = style_maps(frames, mop)
		shape_sheet(boy_maps(maps)).save(out / "styles.png")
		shape_sheet({k: v for k, v in maps.items() if k.endswith(GIRL)}).save(out / "styles_girl.png")
		ovs = overlay_maps(frames, mop, maps)
		for cat, items in ovs.items():
			overlay_sheet(mop, items, cat).save(out / ("%s.png" % cat))
		outfit_sheet(maps, ovs).save(out / "outfits.png")
		print("preview ->", out)
		return 0
	SPRITES.mkdir(parents=True, exist_ok=True)
	styles = []
	names = style_names()
	maps = style_maps(frames, mop)
	for sid, slots in boy_maps(maps).items():
		parts_image(slots).save(SPRITES / ("parts_%s.png" % sid))
		parts_image(maps[sid + GIRL]).save(SPRITES / ("parts_%s_girl.png" % sid))
		icon_for(slots, default_palette()).save(SPRITES / ("icon_style_%s.png" % sid))
		styles.append({"id": sid, "name": names[sid], "parts": res_path(SPRITES / ("parts_%s.png" % sid)),
			"parts_girl": res_path(SPRITES / ("parts_%s_girl.png" % sid)),
			"icon": res_path(SPRITES / ("icon_style_%s.png" % sid))})
	shapes = {
		"style": styles,
	}
	pal = full_base_palette()
	ovs = overlay_maps(frames, mop, maps)
	# Girl / Boy: no overlay, the body map itself changes (parts_girl).
	shapes["body"] = [{"id": "boy", "name": "Boy"}, {"id": "girl", "name": "Girl"}]
	for cat, items in ovs.items():
		box = ICON_BOX.get(cat, (20, 2, 44, 26))
		did, dname = DEFAULT_SHAPE[cat]
		opts = [{"id": did, "name": dname}]
		if cat == "bottom":
			# The default (pants) is today's hero: no overlay, but an icon.
			dicon = SPRITES / ("icon_%s_%s.png" % (cat, did))
			render(mop, pal).crop(box).save(dicon)
			opts[0]["icon"] = res_path(dicon)
		for iid, (name, slots) in items.items():
			if iid.endswith(GIRL):
				continue
			png = SPRITES / ("%s_%s.png" % (cat, iid))
			parts_image(slots).save(png)
			icon = composite(mop, [(cat, slots)], pal)
			icon.crop((box[0], box[1], box[2], box[3])).save(SPRITES / ("icon_%s_%s.png" % (cat, iid)))
			opt = {"id": iid, "name": name, "overlay": res_path(png), "icon": res_path(SPRITES / ("icon_%s_%s.png" % (cat, iid)))}
			if (iid + GIRL) in items:
				gpng = SPRITES / ("%s_%s_girl.png" % (cat, iid))
				parts_image(items[iid + GIRL][1]).save(gpng)
				opt["overlay_girl"] = res_path(gpng)
			opts.append(opt)
		shapes[cat] = opts
	# Girl / Boy icons are the whole hero in the starter look (the face alone
	# is too small to tell apart).
	for opt in shapes["body"]:
		look = look_data.GIRL_STARTER if opt["id"] == "girl" else {}
		png = SPRITES / ("icon_body_%s.png" % opt["id"])
		render_look(look, maps, ovs).crop((12, 0, 52, 56)).save(png)
		opt["icon"] = res_path(png)
	outfits = []
	for oid, name, look in look_data.OUTFITS:
		icon = SPRITES / ("icon_outfit_%s.png" % oid)
		render_look(look, maps, ovs).crop((12, 0, 52, 56)).save(icon)
		outfits.append({"id": oid, "name": name, "look": look, "icon": res_path(icon)})
	write_resources(shapes, outfits)
	make_mirror().save(SPRITES / "mirror.png")
	print("wrote", SPRITES, "and", RES)
	return 0


if __name__ == "__main__":
	sys.exit(main())
