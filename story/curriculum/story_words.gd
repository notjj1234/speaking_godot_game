## Story mode's phrase table (sentence_data/story_words.json, hand-written).
## Each word: id, icon, chapter, topic, tiers[0..3] (T0 word .. T3 complex),
## each tier a list of accepted variants; the first is the one shown.
## "{foe}" in a phrase is replaced by the monster's name (fill()).
class_name StoryWords
extends RefCounted

const PATH := "res://sentence_data/story_words.json"
const ICON_DIR := "res://story/icons/words/"
const FALLBACK_ICON := "speech"
const MAX_TIER := 3

static var _words: Dictionary = {}
static var _order: Array = []
static var _icons: Dictionary = {}


static func _ensure() -> void:
	if not _words.is_empty():
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("❌ StoryWords: cannot open %s" % PATH)
		return
	var data = JSON.parse_string(f.get_as_text())
	if not (data is Dictionary) or not (data.get("words") is Array):
		push_error("❌ StoryWords: %s is not a word table" % PATH)
		return
	for w in data.words:
		if w is Dictionary and w.has("id") and w.get("tiers") is Array and not w.tiers.is_empty():
			_words[str(w.id)] = w
			_order.append(str(w.id))


static func has(id: String) -> bool:
	_ensure()
	return _words.has(id)


static func get_word(id: String) -> Dictionary:
	_ensure()
	return _words.get(id, {})


static func ids() -> Array:
	_ensure()
	return _order.duplicate()


## Highest tier this word has (0..3).
static func top_tier(id: String) -> int:
	var w := get_word(id)
	return clampi((w.get("tiers", []) as Array).size() - 1, 0, MAX_TIER)


## The accepted variants of one tier, with {foe} filled in.
static func variants(id: String, tier: int, vars: Dictionary = {}) -> Array:
	var tiers: Array = get_word(id).get("tiers", [])
	if tiers.is_empty():
		return []
	var t: Array = tiers[clampi(tier, 0, tiers.size() - 1)]
	var out: Array = []
	for v in t:
		var s := fill(str(v), vars)
		if not out.has(s):
			out.append(s)
	return out


## The phrase shown for a tier (its first variant).
static func display(id: String, tier: int, vars: Dictionary = {}) -> String:
	var v := variants(id, tier, vars)
	return str(v[0]) if not v.is_empty() else id


static func fill(text: String, vars: Dictionary) -> String:
	var s := text
	for k in vars:
		s = s.replace("{%s}" % k, str(vars[k]))
	return s.replace("{foe}", "monster")


static func icon_id(id: String) -> String:
	return str(get_word(id).get("icon", FALLBACK_ICON))


static func icon(id_or_icon: String) -> Texture2D:
	var key := id_or_icon
	if has(id_or_icon):
		key = icon_id(id_or_icon)
	if _icons.has(key):
		return _icons[key]
	var path := ICON_DIR + key + ".png"
	if not ResourceLoader.exists(path):
		path = ICON_DIR + FALLBACK_ICON + ".png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_icons[key] = tex
	return tex


static func chapter_of(id: String) -> int:
	return int(get_word(id).get("chapter", 0))


static func topic_of(id: String) -> String:
	return str(get_word(id).get("topic", ""))


## Words of a chapter (optionally one topic), in table order.
static func in_chapter(chapter: int, topic: String = "") -> Array:
	_ensure()
	var out: Array = []
	for id in _order:
		var w: Dictionary = _words[id]
		if int(w.get("chapter", 0)) == chapter and (topic == "" or str(w.get("topic", "")) == topic):
			out.append(id)
	return out


## Up to `n` other words to show as wrong picture tiles: same topic first,
## then same chapter, then earlier chapters. Battle commands never mix with
## nouns (their topic is "battle").
static func lookalikes(id: String, n: int) -> Array:
	_ensure()
	var w := get_word(id)
	var topic := str(w.get("topic", ""))
	var chapter := int(w.get("chapter", 0))
	var pools: Array = [[], [], []]
	for other in _order:
		if other == id:
			continue
		var o: Dictionary = _words[other]
		var ot := str(o.get("topic", ""))
		var oc := int(o.get("chapter", 0))
		if (topic == "battle") != (ot == "battle"):
			continue
		if ot == topic and oc <= chapter:
			pools[0].append(other)
		elif oc == chapter:
			pools[1].append(other)
		elif oc < chapter:
			pools[2].append(other)
	var out: Array = []
	for pool in pools:
		pool.shuffle()
		for other in pool:
			if out.size() >= n:
				return out
			out.append(other)
	return out
