extends Node2D
## Hero looks: hair, hairstyle, skin, eyes, clothes, hats, face gear, neck and
## back items, chosen at the camp mirror (and once before the first Training).
## Drawn through a palette shader from generated parts maps, so the default
## look must be exactly PlayerSprite03.
##   Godot --headless --path <copy> res://tools/tests/test_looks.tscn

const SHEET := "res://player/Sprites/PlayerSprite03.png"
const OUTLINE := Color8(0x15, 0x09, 0x18)
const RAMP_LEN := {"hair": 6, "skin": 5, "eyes": 1, "cape": 3, "shirt": 4, "pants": 3,
	"boots": 3, "gloves": 3, "metal": 3}
const SHAPES := ["style", "hat", "face", "neck", "back"]
const UP_FRAMES := [3, 4, 5, 13, 14, 15, 16, 24, 25, 26, 31]

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _frames(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_test_catalog()
	_test_default_identical()
	_test_every_option_on_palette()
	_test_styles_keep_face()
	_test_overlays()
	_test_body_and_bottoms()
	_test_variety()
	_test_gender()
	_test_floating()
	_test_manager()
	_test_save()
	await _test_rig()
	await _test_screen()
	await _test_hero_type_page()
	await _test_gender_screen()
	await _test_mirror()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


# ------------------------------------------------------------------ helpers
func _img(path: String) -> Image:
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## CPU copy of hero_palette.gdshader: slot in R, alpha in A.
func _shade(parts: Image, palette: Image, x: int, y: int) -> Color:
	var p := parts.get_pixel(x, y)
	if p.a8 == 0:
		return Color(0, 0, 0, 0)
	var c := palette.get_pixel(p.r8, 0)
	return Color(c.r, c.g, c.b, 1.0)


func _frame_rect(f: int) -> Rect2i:
	return Rect2i((f % 16) * 64, (f / 16) * 64, 64, 64)


## Every colour any option can produce, plus the fixed slots.
func _allowed_colors() -> Dictionary:
	var allowed := {}
	var base := LookTables.BASE_PALETTE
	for c in base:
		allowed[c.to_html(false)] = true
	for cat in RAMP_LEN:
		for id in LookCatalog.ids(cat):
			for c in LookCatalog.get_option(cat, id).colors:
				allowed[LookCatalog._byte_color(c).to_html(false)] = true
	return allowed


## Non-outline edge pixels PlayerSprite03 itself has (the hair strand on
## top): fine wherever the mop keeps them.
func _source_edges(path: String = "") -> Dictionary:
	var mop := _img(path if path != "" else LookCatalog.get_option("style", "mop").parts.resource_path)
	var out := {}
	for y in mop.get_height():
		for x in mop.get_width():
			var p := mop.get_pixel(x, y)
			if p.a8 == 0 or p.r8 == 1:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				var r := _frame_rect(x / 64 + (y / 64) * 16)
				if not r.has_point(n) or mop.get_pixelv(n).a8 == 0:
					out[Vector2i(x, y)] = p.r8
	return out


## Checks one map rendered with a palette: outline in every visible frame,
## edges are outline, nothing off-palette. Returns "" or a problem.
## `background`: for overlays, 1 where the body may be see-through (some
## hairstyle leaves it clear); an overlay edge only needs an outline there.
func _audit(parts: Image, palette: Image, allowed: Dictionary, frames: Array, exempt: Dictionary = {}, background: PackedByteArray = PackedByteArray()) -> String:
	var outline := OUTLINE.to_html(false)
	for f in frames:
		var r := _frame_rect(f)
		var has_outline := false
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var c := _shade(parts, palette, x, y)
				if c.a == 0.0:
					continue
				var h := c.to_html(false)
				if not allowed.has(h):
					return "frame %d (%d,%d) off-palette #%s" % [f, x - r.position.x, y - r.position.y, h]
				if h == outline:
					has_outline = true
					continue
				if exempt.get(Vector2i(x, y), -1) == parts.get_pixel(x, y).r8:
					continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = Vector2i(x, y) + d
					var see_through: bool = true
					if r.has_point(n) and not background.is_empty():
						see_through = background[n.y * parts.get_width() + n.x] == 1
					if not r.has_point(n) or (parts.get_pixelv(n).a8 == 0 and see_through):
						return "frame %d (%d,%d) edge is #%s, not outline" % [f, x - r.position.x, y - r.position.y, h]
		# A body map always shows outline; an overlay may sit wholly on the body.
		if not has_outline and background.is_empty():
			return "frame %d has no outline" % f
	return ""


# -------------------------------------------------------------------- tests
func _test_catalog() -> void:
	var cats := LookCatalog.categories()
	_check("catalog: 16 categories", cats.size() == 16, str(cats))
	var ascii_ok := true
	for cat in cats:
		var ids := LookCatalog.ids(cat)
		var unique := {}
		for id in ids:
			unique[id] = true
			var o := LookCatalog.get_option(cat, id)
			if o == null:
				_check("catalog: %s/%s loads" % [cat, id], false)
				continue
			for ch in o.display_name:
				ascii_ok = ascii_ok and ch.unicode_at(0) < 128
			if RAMP_LEN.has(cat):
				_check("catalog: %s/%s ramp has %d colours" % [cat, id, RAMP_LEN[cat]], o.colors.size() == RAMP_LEN[cat], str(o.colors.size()))
		_check("catalog: %s ids are unique" % cat, unique.size() == ids.size())
		_check("catalog: %s has options" % cat, ids.size() >= 1)
		_check("catalog: %s unknown id -> default" % cat, LookCatalog.get_option(cat, "banana").id == ids[0])
	_check("catalog: names are ASCII", ascii_ok)
	_check("catalog: plenty of hair colours", LookCatalog.ids("hair").size() >= 12)
	_check("catalog: plenty of skin tones", LookCatalog.ids("skin").size() >= 8)
	var d := LookCatalog.defaults()
	_check("catalog: defaults are today's hero", d["hair"] == "red" and d["style"] == "mop" and d["cape"] == "green"
		and d["skin"] == "light" and d["hat"] == "none" and d["body"] == "boy" and d["bottom"] == "pants")
	var dirty := {"hair": "blue", "cape": "nope", "wings": "x", "skin": 5}
	var clean := LookCatalog.sanitize(dirty)
	_check("catalog: sanitize keeps good ids", clean["hair"] == "blue")
	_check("catalog: sanitize fixes bad ids and fills gaps", clean["cape"] == "green" and clean["skin"] == "light"
		and clean.size() == cats.size() and not clean.has("wings"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var r := LookCatalog.random_look(rng)
	_check("catalog: a random look is valid", LookCatalog.sanitize(r) == r)
	for o in LookCatalog.outfits():
		_check("catalog: outfit %s is valid" % o.id, o.display_name != "" and LookCatalog.sanitize(o.look).size() == cats.size()
			and _outfit_ids_valid(o.look))


func _outfit_ids_valid(look: Dictionary) -> bool:
	for cat in look:
		if not LookCatalog.has(str(cat), str(look[cat])):
			return false
	return true


func _test_default_identical() -> void:
	var sheet := _img(SHEET)
	var parts := _img(LookCatalog.get_option("style", "mop").parts.resource_path)
	var palette := LookCatalog.palette_image(LookCatalog.defaults())
	var bad := 0
	var first := ""
	for f in 33:
		var r := _frame_rect(f)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var want := sheet.get_pixel(x, y)
				var got := _shade(parts, palette, x, y)
				if want.a8 == 0 and got.a == 0.0:
					continue
				if want.to_html() != got.to_html():
					bad += 1
					if first == "":
						first = "(%d,%d) want %s got %s" % [x, y, want.to_html(), got.to_html()]
	_check("default look is pixel-identical to PlayerSprite03 (33 frames)", bad == 0, "%d differ, first %s" % [bad, first])


func _test_every_option_on_palette() -> void:
	var allowed := _allowed_colors()
	var all_frames := range(33)
	var exempt := _source_edges()
	var mop := _img(LookCatalog.get_option("style", "mop").parts.resource_path)
	for cat in RAMP_LEN:
		var bad := ""
		for id in LookCatalog.ids(cat):
			var look := LookCatalog.defaults()
			look[cat] = id
			bad = _audit(mop, LookCatalog.palette_image(look), allowed, all_frames, exempt)
			if bad != "":
				bad = "%s: %s" % [id, bad]
				break
		_check("palette: every %s option is outlined and on-palette" % cat, bad == "", bad)
	var pal := LookCatalog.palette_image(LookCatalog.defaults())
	for id in LookCatalog.ids("style"):
		var parts := _img(LookCatalog.get_option("style", id).parts.resource_path)
		var bad_style := _audit(parts, pal, allowed, all_frames, exempt)
		_check("style %s: outlined and on-palette" % id, bad_style == "", bad_style)


func _test_styles_keep_face() -> void:
	var mop := _img(LookCatalog.get_option("style", "mop").parts.resource_path)
	var face_slots := [11, 12, 13, 14, 15, 29, 30]
	for id in LookCatalog.ids("style"):
		var parts := _img(LookCatalog.get_option("style", id).parts.resource_path)
		var changed := 0
		for y in mop.get_height():
			for x in mop.get_width():
				var m := mop.get_pixel(x, y)
				if m.a8 and face_slots.has(m.r8) and y % 64 < 34:
					var p := parts.get_pixel(x, y)
					if p.a8 == 0 or p.r8 != m.r8:
						changed += 1
		# Bald / short styles may show forehead where the fringe was, but the
		# eyes and mouth the mop shows must stay.
		_check("style %s: the face is untouched" % id, changed == 0, "%d face pixels changed" % changed)


## 1 where any hairstyle leaves the body clear.
func _background(girl: bool = false) -> PackedByteArray:
	var maps := []
	for id in LookCatalog.ids("style"):
		var o := LookCatalog.get_option("style", id)
		var tex: Texture2D = o.parts_girl if girl and o.parts_girl else o.parts
		maps.append(_img(tex.resource_path))
	var w: int = maps[0].get_width()
	var h: int = maps[0].get_height()
	var bg := PackedByteArray()
	bg.resize(w * h)
	for y in h:
		for x in w:
			var clear := 0
			for m in maps:
				if m.get_pixel(x, y).a8 == 0:
					clear = 1
					break
			bg[y * w + x] = clear
	return bg


func _test_overlays() -> void:
	var allowed := _allowed_colors()
	var pal := LookCatalog.palette_image(LookCatalog.defaults())
	var bg := _background()
	var gbg := _background(true)
	for cat in ["hat", "face", "neck", "back"]:
		for id in LookCatalog.ids(cat):
			var o := LookCatalog.get_option(cat, id)
			if id == "none":
				_check("%s none: no overlay" % cat, o.overlay == null)
				continue
			var img := _img(o.overlay.resource_path)
			var visible_frames := []
			var empty_ok := true
			for f in 33:
				var r := _frame_rect(f)
				var any := not img.get_region(r).is_invisible()
				if cat == "face" and UP_FRAMES.has(f):
					if any:
						visible_frames.append(f)  # a strap seen from behind
				elif not any:
					empty_ok = false
				else:
					visible_frames.append(f)
			_check("%s %s: drawn in every frame it shows in" % [cat, id], empty_ok)
			var bad := _audit(img, pal, allowed, visible_frames, {}, bg)
			_check("%s %s: outlined and on-palette" % [cat, id], bad == "", bad)
			# Her narrower head has its own version of everything worn on it.
			_check("%s %s: has a girl version" % [cat, id], o.overlay_girl != null)
			if o.overlay_girl == null:
				continue
			var gimg := _img(o.overlay_girl.resource_path)
			var gbad := _audit(gimg, pal, allowed, visible_frames, {}, gbg)
			_check("%s %s (girl): outlined and on-palette" % [cat, id], gbad == "", gbad)
			var lost := []
			for f in [0, 3, 6]:
				# Narrowing may join two parts (a strap meets a rim), never split one.
				if _pieces(gimg, _frame_rect(f)) > _pieces(img, _frame_rect(f)):
					lost.append(f)
			_check("%s %s (girl): nothing splits apart" % [cat, id], lost.is_empty(), "frames %s" % str(lost))


const PROTECTED_SLOTS := [8, 9, 10, 16, 17, 18, 19, 23, 24, 25, 26, 27, 28, 31, 32, 33, 11, 12, 13, 14, 15]


## Girl / Boy: the girl is her own slimmer body map (every hairstyle and
## bottom has a girl version); bottoms are overlays right above the body.
func _test_body_and_bottoms() -> void:
	_check("body: boy and girl", LookCatalog.ids("body") == PackedStringArray(["boy", "girl"]), str(LookCatalog.ids("body")))
	for id in ["pants", "shorts", "skirt", "long_skirt", "tutu"]:
		_check("bottom: %s exists" % id, LookCatalog.has("bottom", id))
	_check("body: the boy is today's hero (no overlay)", LookCatalog.get_option("body", "boy").overlay == null)
	_check("bottom: pants are today's hero (no overlay)", LookCatalog.get_option("bottom", "pants").overlay == null)
	var old_look := {"hair": "blue", "style": "long"}
	var clean := LookCatalog.sanitize(old_look)
	_check("body: an old look becomes a boy in pants", clean["body"] == "boy" and clean["bottom"] == "pants")
	var allowed := _allowed_colors()
	var pal := LookCatalog.palette_image(LookCatalog.defaults())
	var mop := _img(LookCatalog.get_option("style", "mop").parts.resource_path)
	var missing := []
	for id in LookCatalog.ids("style"):
		if LookCatalog.get_option("style", id).parts_girl == null:
			missing.append(id)
	_check("body: every hairstyle has a girl version", missing.is_empty(), str(missing))
	var gmop_tex := LookCatalog.get_option("style", "mop").parts_girl
	if gmop_tex == null:
		return
	var gmop := _img(gmop_tex.resource_path)
	# Slimmer: fewer body pixels below the neck in every frame; taller eyes.
	var slim := true
	for f in 33:
		var r := _frame_rect(f)
		var boy_n := 0
		var girl_n := 0
		for y in range(r.position.y + 28, r.end.y):
			for x in range(r.position.x, r.end.x):
				boy_n += 1 if mop.get_pixel(x, y).a8 else 0
				girl_n += 1 if gmop.get_pixel(x, y).a8 else 0
		if girl_n >= boy_n * 0.92:
			slim = false
	_check("body: the girl is slimmer in every frame", slim)
	# Her eyes are the boy's eyes (iris / eye white identical in every frame;
	# facing sideways her narrower head moves them 1 px back), with small lash
	# flicks facing down and sideways, none facing up.
	var same_eyes := true
	for f in 33:
		var r := _frame_rect(f)
		var ok_any := false
		for dx in [0, -1]:
			var same := true
			for y in range(r.position.y, r.position.y + 30):
				for x in range(r.position.x + 1, r.end.x - 1):
					var b := mop.get_pixel(x, y)
					var g := gmop.get_pixel(x + dx, y)
					var be: bool = b.a8 > 0 and b.r8 in [29, 30]
					var ge: bool = g.a8 > 0 and g.r8 in [29, 30]
					if be != ge or (be and b.r8 != g.r8):
						same = false
			ok_any = ok_any or same
		if not ok_any:
			same_eyes = false
	_check("body: the girl's eyes are the boy's eyes", same_eyes)
	# Her mouth is the boy's mouth in lipstick (fixed slot 56 = look_overlays
	# FIXED pink, mid), at the same pixels.
	for f in [0, 6, 9, 17]:
		var r := _frame_rect(f)
		var moved := 0
		var lips := 0
		for y in range(r.position.y + 23, r.position.y + 28):
			for x in range(r.position.x, r.end.x):
				var g := gmop.get_pixel(x, y)
				if g.a8 and g.r8 == 56:
					lips += 1
					# Side view: her face sits 1 px back (look_body.HEAD_DROP).
					var b := mop.get_pixel(x, y)
					var b1 := mop.get_pixel(x + 1, y)
					if not (b.a8 and b.r8 == 15) and not (b1.a8 and b1.r8 == 15):
						moved += 1
		_check("body: frame %d lipstick on the boy's mouth pixels" % f, lips > 0 and moved == 0, "%d lips, %d moved" % [lips, moved])
	# A narrower, softer head: her face and hair dome are 2 px narrower than
	# his (look_body.girl_head), and her jaw tapers to a small chin.
	var face_w := func(img: Image, f: int, row: int) -> int:
		var r := _frame_rect(f)
		var n := 0
		for x in range(r.position.x, r.end.x):
			var p := img.get_pixel(x, r.position.y + row)
			n += 1 if p.a8 and p.r8 in [11, 12, 13, 14, 15, 56] else 0
		return n
	var hair_w := func(img: Image, f: int, row: int) -> int:
		var r := _frame_rect(f)
		var n := 0
		for x in range(r.position.x, r.end.x):
			var p := img.get_pixel(x, r.position.y + row)
			n += 1 if p.a8 and p.r8 >= 2 and p.r8 <= 7 else 0
		return n
	for row in [24, 25]:
		_check("head: face row %d is 2 px narrower" % row, face_w.call(gmop, 0, row) == face_w.call(mop, 0, row) - 2,
			"girl %d boy %d" % [face_w.call(gmop, 0, row), face_w.call(mop, 0, row)])
	_check("head: the jaw tapers (row 26 narrower than row 25)", face_w.call(gmop, 0, 26) < face_w.call(gmop, 0, 25)
		and face_w.call(gmop, 0, 26) < face_w.call(mop, 0, 26), "girl %d boy %d" % [face_w.call(gmop, 0, 26), face_w.call(mop, 0, 26)])
	for f in [0, 3, 6]:
		_check("head: frame %d hair dome is 2 px narrower" % f, hair_w.call(gmop, f, 16) == hair_w.call(mop, f, 16) - 2,
			"girl %d boy %d" % [hair_w.call(gmop, f, 16), hair_w.call(mop, f, 16)])
	_check("head: side face is narrower", face_w.call(gmop, 6, 24) < face_w.call(mop, 6, 24),
		"girl %d boy %d" % [face_w.call(gmop, 6, 24), face_w.call(mop, 6, 24)])
	# (look_body.LASHES, drawn after her head narrows: at the eyes' outer corners.)
	var px_slot := func(img: Image, f: int, x: int, y: int) -> int:
		var r := _frame_rect(f)
		var p := img.get_pixel(r.position.x + x, r.position.y + y)
		return p.r8 if p.a8 else -1
	_check("body: lash flicks facing down", px_slot.call(gmop, 0, 27, 21) == 1 and px_slot.call(gmop, 0, 26, 20) == 1
		and px_slot.call(gmop, 0, 36, 21) == 1 and px_slot.call(gmop, 0, 37, 20) == 1
		and px_slot.call(mop, 0, 26, 20) != 1)
	_check("body: lash flick facing sideways", px_slot.call(gmop, 6, 34, 21) == 1 and px_slot.call(mop, 6, 34, 21) != 1)
	_check("body: lash flicks with shut eyes (stun)", px_slot.call(gmop, 30, 26, 21) == 1 and px_slot.call(gmop, 30, 37, 21) == 1)
	_check("body: no lashes facing up", px_slot.call(gmop, 3, 26, 20) != 1 and px_slot.call(gmop, 3, 37, 20) != 1)
	var gbg := PackedByteArray()
	gbg.resize(gmop.get_width() * gmop.get_height())
	for y in gmop.get_height():
		for x in gmop.get_width():
			gbg[y * gmop.get_width() + x] = 1 if gmop.get_pixel(x, y).a8 == 0 else 0
	var gexempt := _source_edges(gmop_tex.resource_path)
	var face_slots := [11, 12, 13, 14, 15, 29, 30]
	for id in LookCatalog.ids("style"):
		var gparts := _img(LookCatalog.get_option("style", id).parts_girl.resource_path)
		var bad := _audit(gparts, pal, allowed, range(33), gexempt)
		_check("girl style %s: outlined and on-palette" % id, bad == "", bad)
		var changed := 0
		for y in gmop.get_height():
			for x in gmop.get_width():
				var m := gmop.get_pixel(x, y)
				if m.a8 and face_slots.has(m.r8) and y % 64 < 34:
					var p := gparts.get_pixel(x, y)
					if p.a8 == 0 or p.r8 != m.r8:
						changed += 1
		_check("girl style %s: the face is untouched" % id, changed == 0, "%d face pixels changed" % changed)
	var bg := PackedByteArray()
	bg.resize(mop.get_width() * mop.get_height())
	for y in mop.get_height():
		for x in mop.get_width():
			bg[y * mop.get_width() + x] = 1 if mop.get_pixel(x, y).a8 == 0 else 0
	for id in LookCatalog.ids("bottom"):
		if id == "pants":
			continue
		var o := LookCatalog.get_option("bottom", id)
		_check("bottom %s: has a girl version" % id, o.overlay_girl != null)
		for pair in [[o.overlay, mop, bg, "boy"], [o.overlay_girl, gmop, gbg, "girl"]]:
			if pair[0] == null:
				continue
			var img := _img(pair[0].resource_path)
			var body: Image = pair[1]
			var every := true
			var covers := ""
			for f in 33:
				var r := _frame_rect(f)
				if img.get_region(r).is_invisible():
					every = false
				for y in range(r.position.y, r.end.y):
					for x in range(r.position.x, r.end.x):
						var p := img.get_pixel(x, y)
						if p.a8 == 0 or covers != "":
							continue
						var m := body.get_pixel(x, y)
						if m.a8 and PROTECTED_SLOTS.has(m.r8) and not p.r8 in [11, 12, 13]:
							covers = "frame %d (%d,%d) covers slot %d" % [f, x - r.position.x, y - r.position.y, m.r8]
			_check("bottom %s (%s): drawn in every frame" % [id, pair[3]], every)
			_check("bottom %s (%s): never covers cape, shirt, gloves, boots or skin" % [id, pair[3]], covers == "", covers)
			var bad := _audit(img, pal, allowed, range(33), {}, pair[2])
			_check("bottom %s (%s): outlined and on-palette" % [id, pair[3]], bad == "", bad)


func _test_variety() -> void:
	_check("variety: 20+ hairstyles", LookCatalog.ids("style").size() >= 20, str(LookCatalog.ids("style").size()))
	_check("variety: 22+ hats", LookCatalog.ids("hat").size() >= 23, str(LookCatalog.ids("hat").size()))
	_check("variety: 12+ face items", LookCatalog.ids("face").size() >= 13, str(LookCatalog.ids("face").size()))
	_check("variety: 7+ neck items", LookCatalog.ids("neck").size() >= 8, str(LookCatalog.ids("neck").size()))
	_check("variety: 8+ back items", LookCatalog.ids("back").size() >= 9, str(LookCatalog.ids("back").size()))
	_check("variety: 17+ outfits", LookTables.OUTFITS.size() >= 17, str(LookTables.OUTFITS.size()))
	var girly := 0
	for o in LookCatalog.outfits():
		if o.look.get("body", "") == "girl":
			girly += 1
	_check("variety: girl outfits exist", girly >= 6, str(girly))


## Girl / boy / neutral clothing: tags, filtering, Random and the body swap.
func _test_gender() -> void:
	var tags_ok := true
	for cat in LookCatalog.categories():
		for id in LookCatalog.ids(cat):
			var g := LookCatalog.gender_of(cat, id)
			if not g in ["", "girl", "boy"] or LookCatalog.get_option(cat, id).gender != g:
				tags_ok = false
	_check("gender: every option is girl, boy or neutral (and the .tres agrees)", tags_ok)
	_check("gender: skirt is girl", LookCatalog.gender_of("bottom", "skirt") == "girl")
	_check("gender: top hat is boy", LookCatalog.gender_of("hat", "tophat") == "boy")
	_check("gender: colours are neutral", LookCatalog.gender_of("cape", "pink") == "" and LookCatalog.gender_of("hair", "red") == "")
	_check("gender: pants are neutral", LookCatalog.gender_of("bottom", "pants") == "")
	for cat in ["style", "bottom", "hat", "face", "neck", "back"]:
		var boys := 0
		var girls := 0
		var neutral := 0
		for id in LookCatalog.ids(cat):
			match LookCatalog.gender_of(cat, id):
				"boy": boys += 1
				"girl": girls += 1
				_: neutral += 1
		_check("gender: %s has boy, girl and neutral items" % cat, boys >= 2 and girls >= 2 and neutral >= 2,
			"boy %d girl %d neutral %d" % [boys, girls, neutral])
	var boy_outfits := 0
	var outfit_body_ok := true
	for o in LookCatalog.outfits():
		if o.gender == "boy":
			boy_outfits += 1
		if o.gender != str(o.look.get("body", "")) and not (o.gender == "" and not o.look.has("body")):
			outfit_body_ok = false
	_check("gender: 4+ boy outfits", boy_outfits >= 4, str(boy_outfits))
	_check("gender: an outfit's tag matches the body it sets", outfit_body_ok)
	# Filtering.
	for body in ["girl", "boy"]:
		var other := "boy" if body == "girl" else "girl"
		var ok := true
		for cat in LookCatalog.categories():
			if cat == "body":
				continue  # the Girl / Boy chip always lists both
			var mine := LookCatalog.ids_for(cat, body)
			for id in LookCatalog.ids(cat):
				var g := LookCatalog.gender_of(cat, id)
				if (g == other) == mine.has(id):
					ok = false
			if LookCatalog.ids_for(cat, body, true) != LookCatalog.ids(cat):
				ok = false
		_check("filter: a %s sees her/his own and neutral items, never the other's" % body, ok)
		var fits := true
		for o in LookCatalog.outfits_for(body):
			if o.gender == other:
				fits = false
		_check("filter: %s outfits" % body, fits and LookCatalog.outfits_for(body, true).size() == LookCatalog.outfits().size())
	# Random keeps the body and its clothes.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for body in ["girl", "boy"]:
		var other := "boy" if body == "girl" else "girl"
		var ok := true
		for i in 200:
			var r := LookCatalog.random_look(rng, body)
			if r["body"] != body or LookCatalog.sanitize(r) != r:
				ok = false
			for cat in r:
				if LookCatalog.gender_of(cat, r[cat]) == other:
					ok = false
		_check("random: a %s stays a %s in matching clothes (200 rolls)" % [body, body], ok)
	# The body swap.
	var g_look := LookCatalog.defaults()
	g_look.merge({"body": "girl", "style": "long", "bottom": "skirt", "hat": "tiara", "hair": "teal",
		"cape": "pink", "face": "glasses"}, true)
	var b_look := LookCatalog.swap_for_body(g_look, "boy")
	_check("swap: girl -> boy changes her own items", b_look["body"] == "boy" and b_look["style"] == "mop"
		and b_look["bottom"] == "pants" and b_look["hat"] == "crown", str(b_look))
	_check("swap: neutral picks stay", b_look["hair"] == "teal" and b_look["cape"] == "pink" and b_look["face"] == "glasses")
	var back := LookCatalog.swap_for_body(LookCatalog.defaults(), "girl")
	_check("swap: boy -> girl gives long hair", back["body"] == "girl" and back["style"] == "long" and back["bottom"] == "pants")
	var neutral_look := LookCatalog.defaults()
	neutral_look.merge({"style": "bob", "hat": "cap"}, true)
	var n2 := LookCatalog.swap_for_body(neutral_look, "girl")
	n2["body"] = "boy"
	_check("swap: an all-neutral look only changes the body", n2 == neutral_look, str(n2))
	var targets_ok := true
	for cat in LookTables.BODY_SWAP:
		for id in LookTables.BODY_SWAP[cat]:
			var to: String = LookTables.BODY_SWAP[cat][id]
			var from_g := LookCatalog.gender_of(cat, id)
			if not LookCatalog.has(cat, to) or from_g == "" or LookCatalog.gender_of(cat, to) == from_g:
				targets_ok = false
	_check("swap: every target exists and suits the other body", targets_ok)
	var all_swap := true
	for body in ["girl", "boy"]:
		var other := "boy" if body == "girl" else "girl"
		for cat in ["style", "bottom", "hat", "face", "neck", "back"]:
			for id in LookCatalog.ids(cat):
				if LookCatalog.gender_of(cat, id) != other:
					continue
				var l := LookCatalog.defaults()
				l[cat] = id
				var s := LookCatalog.swap_for_body(l, body)
				if LookCatalog.gender_of(cat, s[cat]) == other:
					all_swap = false
	_check("swap: nothing of the other body survives a switch", all_swap)
	# Cross-worn and old looks still load as they are.
	var cross := LookCatalog.defaults()
	cross.merge({"body": "girl", "hat": "tophat", "neck": "tie"}, true)
	_check("save: a cross-worn look is kept by sanitize", LookCatalog.sanitize(cross) == cross)


## Nothing floats: every overlay pixel joins the body (or a piece that does),
## and every hairstyle map is one piece, on both bodies, in all 33 frames.
func _test_floating() -> void:
	var bodies := {"boy": _img(LookCatalog.get_option("style", "mop").parts.resource_path),
		"girl": _img(LookCatalog.get_option("style", "mop").parts_girl.resource_path)}
	for cat in ["hat", "face", "neck", "back", "bottom"]:
		for id in LookCatalog.ids(cat):
			var o := LookCatalog.get_option(cat, id)
			for body in bodies:
				var tex: Texture2D = o.overlay_girl if body == "girl" and o.overlay_girl else o.overlay
				if tex == null:
					continue
				var img := _img(tex.resource_path)
				var bad := []
				for f in 33:
					if _floating_px(img, bodies[body], _frame_rect(f)) > 0:
						bad.append(f)
				_check("floating: %s %s on the %s" % [cat, id, body], bad.is_empty(), "frames %s" % str(bad))
	# Hairstyles: no more loose bits than the boy's own sheet has (its antenna
	# strand is a separate piece in the original art).
	var mop_loose := []
	for f in 33:
		mop_loose.append(_floating_px(bodies["boy"], null, _frame_rect(f)))
	for id in LookCatalog.ids("style"):
		var o := LookCatalog.get_option("style", id)
		for body in ["boy", "girl"]:
			var tex: Texture2D = o.parts_girl if body == "girl" else o.parts
			var img := _img(tex.resource_path)
			var bad := []
			for f in 33:
				if _floating_px(img, null, _frame_rect(f)) > mop_loose[f]:
					bad.append(f)
			_check("floating: style %s on the %s has no loose bits" % [id, body], bad.is_empty(), "frames %s" % str(bad))


## Number of pieces of `img` in rect r (8-connected: a diagonal step reads
## as one line in pixel art).
func _pieces(img: Image, r: Rect2i) -> int:
	var w := r.size.x
	var seen := PackedByteArray()
	seen.resize(w * r.size.y)
	var n := 0
	for y in r.size.y:
		for x in w:
			if seen[y * w + x] or img.get_pixel(r.position.x + x, r.position.y + y).a8 == 0:
				continue
			n += 1
			var stack := [Vector2i(x, y)]
			seen[y * w + x] = 1
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
						Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					var q: Vector2i = p + d
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < r.size.y and not seen[q.y * w + q.x] \
							and img.get_pixel(r.position.x + q.x, r.position.y + q.y).a8 > 0:
						seen[q.y * w + q.x] = 1
						stack.append(q)
	return n


## Pixels of `img` in rect r not 4-connected to the body (or, with no body,
## not in the largest piece).
func _floating_px(img: Image, body, r: Rect2i) -> int:
	var w := r.size.x
	var seen := PackedByteArray()
	seen.resize(w * r.size.y)
	var pieces := []
	for y in r.size.y:
		for x in w:
			if seen[y * w + x] or img.get_pixel(r.position.x + x, r.position.y + y).a8 == 0:
				continue
			var stack := [Vector2i(x, y)]
			seen[y * w + x] = 1
			var n := 0
			var touches := false
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				n += 1
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i.ZERO]:
					var q: Vector2i = p + d
					if q.x < 0 or q.y < 0 or q.x >= w or q.y >= r.size.y:
						continue
					if body != null and (body as Image).get_pixel(r.position.x + q.x, r.position.y + q.y).a8 > 0:
						touches = true
					if d != Vector2i.ZERO and not seen[q.y * w + q.x] \
							and img.get_pixel(r.position.x + q.x, r.position.y + q.y).a8 > 0:
						seen[q.y * w + q.x] = 1
						stack.append(q)
			pieces.append([n, touches])
	var floating := 0
	if body != null:
		for pc in pieces:
			if not pc[1]:
				floating += pc[0]
	else:
		var biggest := 0
		var total := 0
		for pc in pieces:
			biggest = maxi(biggest, pc[0])
			total += pc[0]
		floating = total - biggest
	return floating


func _test_gender_screen() -> void:
	_reset_look()
	PlayerManager.wear({"body": "girl", "style": "long", "bottom": "skirt"})
	var screen := LookScreen.open(self, false)
	await _frames(3)
	screen.choose_category("hat")
	await _frames()
	var btn: Button = screen.show_all_button()
	_check("show all: the chip is there", btn != null and btn.is_visible_in_tree())
	var seen := {}
	for p in screen.page_count():
		screen.show_page(p)
		await _frames()
		for b in screen.option_buttons():
			seen[str(b.get_meta("look_id"))] = true
	_check("show all: off, a girl sees no boy hats", not seen.has("tophat") and seen.has("tiara") and seen.has("cap"), str(seen.keys()))
	if btn:
		btn.pressed.emit()
		await _frames()
	seen = {}
	for p in screen.page_count():
		screen.show_page(p)
		await _frames()
		for b in screen.option_buttons():
			seen[str(b.get_meta("look_id"))] = true
	_check("show all: on, every hat", seen.size() == LookCatalog.ids("hat").size(), "%d / %d" % [seen.size(), LookCatalog.ids("hat").size()])
	screen.set_show_all(false)
	PlayerManager.set_look("hat", "tophat")
	await _frames()
	seen = {}
	var selected := false
	for p in screen.page_count():
		screen.show_page(p)
		await _frames()
		for b in screen.option_buttons():
			seen[str(b.get_meta("look_id"))] = true
	_check("show all: a cross-worn hat still shows", seen.has("tophat"))
	screen.press_random()
	await _frames()
	var a := PlayerManager.appearance
	var ok: bool = a["body"] == "girl"
	for cat in a:
		ok = ok and LookCatalog.gender_of(cat, a[cat]) != "boy"
	_check("random (screen): she stays a girl in girl / neutral clothes", ok, str(a))
	screen.choose_category("body")
	await _frames()
	for b in screen.option_buttons():
		if b.get_meta("look_id") == "boy":
			b.pressed.emit()
	await _frames()
	a = PlayerManager.appearance
	ok = a["body"] == "boy"
	for cat in a:
		ok = ok and LookCatalog.gender_of(cat, a[cat]) != "girl"
	_check("body chip: switching to Boy swaps her own items", ok, str(a))
	_check("look screen: the card fits the view", screen.fits_view())
	screen.press_done()
	await _frames(3)
	_reset_look()


func _reset_look() -> void:
	PlayerManager.appearance = LookCatalog.defaults()
	PlayerManager.look_chosen = true
	PlayerManager.saved_outfits = [{}, {}, {}]
	PlayerManager.appearance_changed.emit()


func _test_manager() -> void:
	_reset_look()
	var heard := [0]
	var on_change := func() -> void: heard[0] += 1
	PlayerManager.appearance_changed.connect(on_change)
	_check("manager: unknown ids are refused", not PlayerManager.set_look("hair", "nope") and PlayerManager.appearance["hair"] == "red")
	_check("manager: unknown categories are refused", not PlayerManager.set_look("wings", "red"))
	_check("manager: set_look changes the look", PlayerManager.set_look("hair", "blue") and PlayerManager.appearance["hair"] == "blue")
	_check("manager: appearance_changed fired", heard[0] == 1, str(heard[0]))
	PlayerManager.wear({"cape": "red", "pants": "navy"})
	_check("manager: wear applies only the given parts", PlayerManager.appearance["cape"] == "red"
		and PlayerManager.appearance["pants"] == "navy" and PlayerManager.appearance["hair"] == "blue")
	PlayerManager.save_outfit(1)
	PlayerManager.set_look("hair", "green")
	PlayerManager.wear(PlayerManager.saved_outfits[1])
	_check("manager: a saved outfit slot comes back", PlayerManager.appearance["hair"] == "blue")
	PlayerManager.appearance_changed.disconnect(on_change)
	_reset_look()


func _test_save() -> void:
	_reset_look()
	PlayerManager.set_look("hair", "pink")
	PlayerManager.save_outfit(0)
	PlayerManager.look_chosen = true
	var saved := PlayerManager.bonfire_save_dict()
	_reset_look()
	PlayerManager.look_chosen = false
	PlayerManager.apply_saved_bonfire(saved)
	_check("save: the look comes back", PlayerManager.appearance["hair"] == "pink")
	_check("save: look_chosen comes back", PlayerManager.look_chosen)
	_check("save: outfit slots come back", PlayerManager.saved_outfits[0].get("hair", "") == "pink")
	PlayerManager.apply_saved_bonfire({"points": 2})
	_check("save: an old save keeps today's hero", PlayerManager.appearance == LookCatalog.defaults())
	_check("save: an old save never forces the picker", PlayerManager.look_chosen)
	PlayerManager.apply_saved_bonfire({"look": {"hair": "zzz", "hat": 3}, "look_chosen": false, "outfits": "junk"})
	_check("save: junk is cleaned", PlayerManager.appearance == LookCatalog.defaults() and not PlayerManager.look_chosen
		and PlayerManager.saved_outfits.size() == 3)
	_check("save: a fresh save starts unchosen", SaveManager.current_save.bonfire.get("look_chosen", true) == false
		or SaveManager.current_save.bonfire.has("look"))
	PlayerManager.set_look("hair", "blue")
	SettingsManager.reset_progress()
	_check("reset: the look returns to today's hero", PlayerManager.appearance == LookCatalog.defaults())
	_check("reset: the picker shows again", not PlayerManager.look_chosen)
	_reset_look()


func _test_rig() -> void:
	_reset_look()
	var player: Player = PlayerManager.player
	var body: Sprite2D = player.sprite
	var look := body.get_node_or_null("Look") as PlayerLook
	_check("rig: Sprite2D/Look exists", look != null)
	if look == null:
		return
	var mat := body.material as ShaderMaterial
	_check("rig: the hero draws through the palette shader", mat != null and mat.shader != null)
	if mat == null:
		return
	_check("rig: default parts map is the mop", mat.get_shader_parameter("parts") == LookCatalog.get_option("style", "mop").parts)
	PlayerManager.set_look("hair", "blue")
	await _frames()
	_check("rig: the shader has a palette texture", mat.get_shader_parameter("palette") == look.palette_texture)
	var pal := look.palette
	var ramp := LookCatalog.get_option("hair", "blue").colors
	var same := pal != null
	for i in ramp.size():
		same = same and pal.get_pixel(2 + i, 0).to_html(false) == LookCatalog._byte_color(ramp[i]).to_html(false)
	_check("rig: hair slots follow the hair option", same)
	var last_style: String = LookCatalog.ids("style")[-1]
	PlayerManager.set_look("style", last_style)
	await _frames()
	_check("rig: a hairstyle swaps the parts map", mat.get_shader_parameter("parts") == LookCatalog.get_option("style", last_style).parts)
	_check("rig: the Look node never flips by itself", look.scale == Vector2.ONE)
	var hat_ids := LookCatalog.ids("hat")
	var hat_layer := look.layer("hat")
	_check("rig: a hat layer exists", hat_layer != null)
	if hat_layer:
		_check("rig: no hat shows nothing", not hat_layer.visible)
		if hat_ids.size() > 1:
			PlayerManager.set_look("hat", hat_ids[1])
			await _frames()
			_check("rig: a hat shows", hat_layer.visible)
			player.update_animation("walk")
			await _frames(12)
			_check("rig: the hat follows the body frame", hat_layer.frame == body.frame, "%d vs %d" % [hat_layer.frame, body.frame])
			_check("rig: the hat draws under the weapon", hat_layer.get_index() < player.weapon_rig.get_index())
	var body_layer := look.layer("body")
	var bottom_layer := look.layer("bottom")
	_check("rig: body and bottom layers exist", body_layer != null and bottom_layer != null)
	if body_layer and bottom_layer:
		_check("rig: the boy shows no body layer", not body_layer.visible)
		PlayerManager.set_look("body", "girl")
		PlayerManager.set_look("bottom", "skirt")
		await _frames()
		var st := LookCatalog.get_option("style", PlayerManager.appearance["style"])
		_check("rig: the girl draws her own body map", mat.get_shader_parameter("parts") == st.parts_girl)
		_check("rig: the skirt shows (girl version)", bottom_layer.visible
			and bottom_layer.texture == LookCatalog.get_option("bottom", "skirt").overlay_girl)
		var weapon: PlayerWeapon = player.weapon_rig
		body.frame = 23
		var girl_hand := weapon.hand_position()
		PlayerManager.set_look("body", "boy")
		await _frames()
		body.frame = 23
		var boy_hand := weapon.hand_position()
		_check("rig: the girl's fist sits closer in (weapon grip)", girl_hand.x > boy_hand.x, "%s vs %s" % [girl_hand, boy_hand])
		PlayerManager.set_look("body", "girl")
		await _frames()
		_check("rig: body and bottom draw under the hat", body_layer.get_index() < hat_layer.get_index()
			and bottom_layer.get_index() < hat_layer.get_index())
		_check("rig: the skirt follows the body frame", bottom_layer.frame == body.frame)
	var back_layer := look.layer("back")
	if back_layer and LookCatalog.ids("back").size() > 1:
		PlayerManager.set_look("back", LookCatalog.ids("back")[1])
		player.cardinal_direction = Vector2.UP
		player.update_animation("idle")
		await _frames(3)
		_check("rig: facing up the back item is in front", not back_layer.show_behind_parent)
		player.cardinal_direction = Vector2.DOWN
		player.update_animation("idle")
		await _frames(3)
		_check("rig: facing down the back item is behind", back_layer.show_behind_parent)
	_reset_look()
	await _frames()


func _test_screen() -> void:
	_reset_look()
	var screen := LookScreen.open(self, false)
	await _frames(3)
	_check("screen: opens", screen != null and screen.visible)
	_check("screen: pauses the game", get_tree().paused)
	var groups := screen.group_buttons()
	_check("screen: five groups", groups.size() == 5, str(groups.size()))
	screen.choose_category("hair")
	await _frames()
	var seen := {}
	for page in screen.page_count():
		screen.show_page(page)
		await _frames()
		for b in screen.option_buttons():
			seen[str(b.get_meta("look_id"))] = true
	_check("screen: paging reaches every hair colour", seen.size() == LookCatalog.ids("hair").size(), "%d / %d" % [seen.size(), LookCatalog.ids("hair").size()])
	screen.show_page(0)
	await _frames()
	var target: Button = null
	for b in screen.option_buttons():
		if b.get_meta("look_id") == "teal":
			target = b
	if target == null:
		screen.show_page(screen.page_count() - 1)
		await _frames()
		for b in screen.option_buttons():
			if b.get_meta("look_id") == "teal":
				target = b
	_check("screen: teal hair has a button", target != null)
	if target:
		target.pressed.emit()
		await _frames()
	_check("screen: tapping a swatch changes the hero", PlayerManager.appearance["hair"] == "teal")
	var preview_mat := screen.preview_material()
	_check("screen: the preview uses the shader too", preview_mat != null and preview_mat.get_shader_parameter("palette") != null)
	screen.press_random()
	await _frames()
	_check("screen: random gives a valid look", LookCatalog.sanitize(PlayerManager.appearance) == PlayerManager.appearance)
	screen.press_undo()
	await _frames()
	_check("screen: undo goes back to the look it opened with", PlayerManager.appearance == LookCatalog.defaults())
	screen.choose_category("outfits")
	await _frames()
	var outfits := screen.option_buttons()
	if outfits.size() > 0:
		outfits[0].pressed.emit()
		await _frames()
		_check("screen: an outfit dresses the hero", PlayerManager.appearance != LookCatalog.defaults())
	PlayerManager.set_look("hair", "snow")
	screen.save_to_slot(2)
	PlayerManager.set_look("hair", "red")
	screen.wear_slot(2)
	_check("screen: saved slots work", PlayerManager.appearance["hair"] == "snow")
	var closed := [false]
	screen.closed.connect(func() -> void: closed[0] = true)
	PlayerManager.look_chosen = false
	screen.press_done()
	await _frames(3)
	_check("screen: done closes and marks the look chosen", closed[0] and PlayerManager.look_chosen)
	_check("screen: closing unpauses", not get_tree().paused)
	_reset_look()


func _test_mirror() -> void:
	var mirror_scene := load("res://levels/endless_horde/camp/camp_mirror.tscn") as PackedScene
	_check("mirror: scene exists", mirror_scene != null)
	if mirror_scene == null:
		return
	var mirror := mirror_scene.instantiate()
	add_child(mirror)
	await _frames()
	mirror.player_interact()
	await _frames(3)
	var screen := get_tree().get_first_node_in_group("look_screen") as LookScreen
	_check("mirror: interacting opens the look screen", screen != null)
	if screen:
		screen.press_done()
		await _frames(3)
	mirror.queue_free()
	var camp := load("res://levels/endless_horde/camp/camp.tscn") as PackedScene
	var state := camp.get_state()
	var found := false
	for i in state.get_node_count():
		found = found or state.get_node_name(i) == "Mirror"
	_check("mirror: the camp has one", found)
	var training_src := FileAccess.get_file_as_string("res://levels/training/training.gd")
	_check("first play: Training opens the look screen when no look is chosen",
		training_src.contains("look_chosen") and training_src.contains("LookScreen.open"))


## First play opens on "Who is your hero?" (Girl / Boy); the mirror does not.
func _test_hero_type_page() -> void:
	_reset_look()
	var screen := LookScreen.open(self, true)
	await _frames(3)
	var pick: Dictionary = screen.hero_type_buttons()
	_check("hero type: first play shows Girl and Boy", pick.has("girl") and pick.has("boy") and screen.hero_type_open())
	if pick.has("girl"):
		pick["girl"].pressed.emit()
		await _frames()
		_check("hero type: Girl wears the girl starter look", PlayerManager.appearance["body"] == "girl"
			and PlayerManager.appearance["bottom"] == LookScreen.GIRL_STARTER["bottom"]
			and PlayerManager.appearance["style"] == LookScreen.GIRL_STARTER["style"])
		_check("hero type: then the editor shows", not screen.hero_type_open() and screen.group_buttons().size() == 5)
	screen.press_done()
	await _frames(3)
	_reset_look()
	screen = LookScreen.open(self, false)
	await _frames(3)
	_check("hero type: the mirror skips the page", not screen.hero_type_open())
	screen.choose_category("body")
	await _frames()
	var ids := []
	for b in screen.option_buttons():
		ids.append(str(b.get_meta("look_id")))
	_check("hero type: Body is a chip at the mirror", ids.has("girl") and ids.has("boy"), str(ids))
	# Girl / Boy can always be changed: a button under the preview opens the page.
	var switch: Button = screen.hero_switch_button()
	_check("hero type: the mirror has a Girl / Boy button", switch != null and switch.is_visible_in_tree())
	if switch:
		switch.pressed.emit()
		await _frames()
		_check("hero type: it opens the page", screen.hero_type_open())
		var back: Button = screen.hero_back_button()
		_check("hero type: the page has Back outside first play", back != null and back.is_visible_in_tree())
		if back:
			back.pressed.emit()
			await _frames()
			_check("hero type: Back closes it", not screen.hero_type_open() and screen.group_buttons().size() == 5)
		screen.open_hero_type()
		await _frames()
		screen.hero_type_buttons()["girl"].pressed.emit()
		await _frames()
		PlayerManager.set_look("hair", "teal")
		screen.open_hero_type()
		await _frames()
		screen.hero_type_buttons()["boy"].pressed.emit()
		await _frames()
		var a := PlayerManager.appearance
		_check("hero type: switching back to Boy keeps the colours", a["body"] == "boy" and a["bottom"] == "pants"
			and a["style"] == "mop" and a["hair"] == "teal", str(a))
		_check("hero type: the button names the body", "Boy" in switch.text, switch.text)
	screen.press_done()
	await _frames(3)
	_reset_look()
	# The preview walks like the real hero: frames go there and back, never jump.
	var smooth := true
	for k in LookScreen.WALK:
		var seq: Array = LookScreen.WALK[k]
		for i in seq.size():
			if absi(int(seq[i]) - int(seq[(i + 1) % seq.size()])) > 1:
				smooth = false
	_check("preview: the walk cycle never jumps (no limp)", smooth)
