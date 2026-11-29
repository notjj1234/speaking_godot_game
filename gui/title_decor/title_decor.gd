class_name TitleDecor
## The player's title-screen decoration, as saved in settings.cfg [decor]:
## stickers [{id, x, y, s, f}] with x / y as fractions of the screen (so they
## survive rotation and any phone size), s a whole-number scale (crisp pixels)
## and f a left-right flip. "@hero" is the player's own hero in their look.

const MAX_STICKERS := 60
const MAX_SCALE := 4
const HERO := "@hero"
## Screen pixels per sticker pixel at s = 1 (new stickers start at s = 2).
const BASE_PX := 1
## The Dim colour over the backdrop.
const TINTS := {
	"dark": Color(0, 0, 0, 0.65),
	"dusk": Color(0.22, 0.08, 0.3, 0.55),
	"night": Color(0.02, 0.05, 0.22, 0.6),
	"rose": Color(0.42, 0.08, 0.24, 0.45),
	"mint": Color(0.04, 0.3, 0.24, 0.45),
	"clear": Color(0, 0, 0, 0.25),
}
const TINT_ORDER := ["dark", "dusk", "night", "rose", "mint", "clear"]
const BACKDROPS := [
	"res://levels/endless_horde/arenas/arena_01.tscn",
	"res://levels/endless_horde/arenas/arena_02.tscn",
	"res://levels/endless_horde/arenas/arena_03.tscn",
	"res://levels/endless_horde/arenas/arena_04.tscn",
]


static func sanitize_sticker(d) -> Dictionary:
	if not d is Dictionary:
		return {}
	var id := str(d.get("id", ""))
	if id != HERO and not StickerCatalog.is_unlocked(id):
		return {}
	return {
		"id": id,
		"x": clampf(float(d.get("x", 0.5)), 0.0, 1.0),
		"y": clampf(float(d.get("y", 0.5)), 0.0, 1.0),
		"s": clampi(int(d.get("s", 2)), 1, MAX_SCALE),
		"f": bool(d.get("f", false)),
	}


## Unknown or still-locked stickers are dropped; at most one hero; capped.
static func sanitize_stickers(list) -> Array:
	var out := []
	var hero := false
	if not list is Array:
		return out
	for d in list:
		var c := sanitize_sticker(d)
		if c.is_empty():
			continue
		if c["id"] == HERO:
			if hero:
				continue
			hero = true
		out.append(c)
		if out.size() >= MAX_STICKERS:
			break
	return out


static func tint_color(key: String) -> Color:
	return TINTS.get(key, TINTS["dark"])
