class_name LookCatalog
## Every look option (generated .tres under player/look/), the default look
## (today's hero) and the palette a look draws with. Add an option = rerun
## tools/art/make_looks.py; ids live in the generated LookTables.

const DIR := "res://player/look/"
const SLOTS := 64

static var _cache := {}
static var _outfits: Array = []


static func categories() -> PackedStringArray:
	return PackedStringArray(LookTables.CATEGORIES)


static func ids(cat: String) -> PackedStringArray:
	return PackedStringArray(LookTables.IDS.get(cat, []))


static func default_id(cat: String) -> String:
	var list: Array = LookTables.IDS.get(cat, [])
	return str(list[0]) if not list.is_empty() else ""


static func defaults() -> Dictionary:
	var d := {}
	for cat in LookTables.CATEGORIES:
		d[cat] = default_id(cat)
	return d


static func has(cat: String, id: String) -> bool:
	return LookTables.IDS.has(cat) and (LookTables.IDS[cat] as Array).has(id)


## The option, or the category's default for an unknown id (null for an
## unknown category).
static func get_option(cat: String, id: String) -> LookOption:
	if not LookTables.IDS.has(cat):
		return null
	if not has(cat, id):
		id = default_id(cat)
	var key := cat + "/" + id
	if not _cache.has(key):
		_cache[key] = load(DIR + key + ".tres")
	return _cache[key]


static func outfits() -> Array:
	if _outfits.is_empty():
		for id in LookTables.OUTFITS:
			var o := load(DIR + "outfits/" + str(id) + ".tres") as LookOutfit
			if o:
				_outfits.append(o)
	return _outfits


## A complete look: every category present, every id known.
static func sanitize(look) -> Dictionary:
	var clean := defaults()
	if look is Dictionary:
		for cat in clean:
			if look.has(cat) and has(cat, str(look[cat])) and typeof(look[cat]) == TYPE_STRING:
				clean[cat] = look[cat]
	return clean


## A random look. With `body` ("girl" / "boy") it keeps that body and only
## picks that body's items and neutral ones.
static func random_look(rng: RandomNumberGenerator, body: String = "") -> Dictionary:
	var look := {}
	for cat in LookTables.CATEGORIES:
		var list: Array = Array(ids_for(cat, body)) if body != "" else LookTables.IDS[cat]
		look[cat] = str(list[rng.randi_range(0, list.size() - 1)])
	if body != "":
		look["body"] = body
	return look


## "girl", "boy" or "" (neutral).
static func gender_of(cat: String, id: String) -> String:
	return str((LookTables.GENDER.get(cat, {}) as Dictionary).get(id, ""))


## The ids a `body` gets in the editor: its own and the neutral ones (all of
## them with show_all, or with no body).
static func ids_for(cat: String, body: String, show_all: bool = false) -> PackedStringArray:
	if show_all or body == "" or cat == "body":
		return ids(cat)
	var out := PackedStringArray()
	for id in ids(cat):
		var g := gender_of(cat, id)
		if g == "" or g == body:
			out.append(id)
	return out


static func outfits_for(body: String, show_all: bool = false) -> Array:
	if show_all or body == "":
		return outfits()
	return outfits().filter(func(o: LookOutfit) -> bool: return o.gender == "" or o.gender == body)


## Girl <-> Boy: the new body, and every item that belongs to the other body
## swapped for its counterpart (LookTables.BODY_SWAP, else the first item that
## suits). Neutral items are left alone.
static func swap_for_body(look: Dictionary, body: String) -> Dictionary:
	var out := sanitize(look)
	out["body"] = body
	for cat in out:
		if cat == "body":
			continue
		var id: String = out[cat]
		var g := gender_of(cat, id)
		if g == "" or g == body:
			continue
		var to := str((LookTables.BODY_SWAP.get(cat, {}) as Dictionary).get(id, ""))
		if to == "" or not has(cat, to) or (gender_of(cat, to) != "" and gender_of(cat, to) != body):
			to = default_id(cat) if gender_of(cat, default_id(cat)) in ["", body] else ids_for(cat, body)[0]
		out[cat] = to
	return out


## 64x1 palette for the shader: the base palette with each colour option's
## ramp written over its slots.
static func palette_image(look: Dictionary) -> Image:
	var img := Image.create(SLOTS, 1, false, Image.FORMAT_RGBA8)
	var base: Array = LookTables.BASE_PALETTE
	for i in mini(base.size(), SLOTS):
		img.set_pixel(i, 0, _byte_color(base[i]))
	var clean := sanitize(look)
	for cat in LookTables.SLOT_BASE:
		var o := get_option(cat, clean[cat])
		var first: int = LookTables.SLOT_BASE[cat]
		for i in mini(o.colors.size(), int(LookTables.RAMP_LEN[cat])):
			img.set_pixel(first + i, 0, _byte_color(o.colors[i]))
	return img


static func is_girl(look: Dictionary) -> bool:
	return str(look.get("body", "")) == "girl"


## The girl's body is narrower below the neck: a point at frame-x `x` (0-63)
## of body frame `frame` moves this many px (weapon grip, held items).
static func girl_shift_x(frame: int, x: float) -> float:
	var facing: String = LookTables.FACING_OF.get(frame, "down")
	var cx: float = LookTables.GIRL_CX.get(facing, 32)
	var dx := 0.0
	for c in LookTables.GIRL_DROP.get(facing, []):
		if c < cx and x < c:
			dx += 1.0
		elif c >= cx and x > c:
			dx -= 1.0
	return dx


## Rounds to the nearest 8-bit value (Image.set_pixel truncates, and the
## .tres floats sit a hair under the exact byte).
static func _byte_color(c: Color) -> Color:
	return Color8(roundi(c.r * 255.0), roundi(c.g * 255.0), roundi(c.b * 255.0), roundi(c.a * 255.0))
