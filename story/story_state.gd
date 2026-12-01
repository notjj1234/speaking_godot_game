## Story mode progress (docs/story_mode/PLAN.md §4). Static, like TrainingState:
## no autoload. Saved as the top-level `story` key of save.sav through
## SaveManager (StoryState.snapshot() / apply()). Unknown keys from a newer
## save are kept, so an older build never drops them.
class_name StoryState
extends RefCounted

const VERSION := 1
const START_SCENE := "res://story/levels/dunmire.tscn"
## The hero's HP at level 1 (StoryParty.MEMBERS.hero.hp).
const BASE_HP := 12

static var chapter: int = 0
## The story level to continue in ("" = not started yet).
static var scene_path: String = ""
static var pos: Vector2 = Vector2.ZERO
static var has_pos: bool = false
static var hp: int = BASE_HP
static var max_hp: int = BASE_HP
static var flags: Dictionary = {}
static var quests: Dictionary = {}
static var party: Array = []
static var active: Array = []
static var coins: int = 0
static var weapons: Array = [WeaponCatalog.STARTER]
static var weapon: String = WeaponCatalog.STARTER
## InventoryData.get_save_data() format; [] = empty bag.
static var bag: Array = []
static var words: Dictionary = {}
static var tier_pref: int = 0
static var bosses: Array = []
static var chests: Array = []
static var kingdom: Dictionary = {}
## StoryCurriculum's running counters (tier streaks, placement done...).
static var curriculum: Dictionary = {}
static var _extra: Dictionary = {}

const _KNOWN := ["version", "chapter", "scene_path", "pos_x", "pos_y", "has_pos", "hp", "max_hp",
		"flags", "quests", "party", "active", "coins", "weapons", "weapon", "bag", "words",
		"tier_pref", "bosses", "chests", "kingdom", "curriculum"]


## Back to a brand-new story (Settings -> Reset, or no story in the save).
static func reset() -> void:
	apply({})


## True when `d` (a saved story dict) holds a story that was started.
static func is_started(d) -> bool:
	return d is Dictionary and not str(d.get("scene_path", "")).is_empty()


static func snapshot() -> Dictionary:
	var d := _extra.duplicate(true)
	d.merge({
		"version": VERSION,
		"chapter": chapter,
		"scene_path": scene_path,
		"pos_x": pos.x,
		"pos_y": pos.y,
		"has_pos": has_pos,
		"hp": hp,
		"max_hp": max_hp,
		"flags": flags.duplicate(true),
		"quests": quests.duplicate(true),
		"party": party.duplicate(true),
		"active": active.duplicate(),
		"coins": coins,
		"weapons": weapons.duplicate(),
		"weapon": weapon,
		"bag": bag.duplicate(true),
		"words": words.duplicate(true),
		"tier_pref": tier_pref,
		"bosses": bosses.duplicate(),
		"chests": chests.duplicate(),
		"kingdom": kingdom.duplicate(true),
		"curriculum": curriculum.duplicate(true),
	}, true)
	return d


## Fills every field from a saved dict; anything missing or malformed gets its
## default, so old or partial saves load.
static func apply(d) -> void:
	if not (d is Dictionary):
		d = {}
	chapter = maxi(int(d.get("chapter", 0)), 0)
	scene_path = str(d.get("scene_path", ""))
	if not scene_path.is_empty() and not ResourceLoader.exists(scene_path):
		print("⚠️ StoryState: saved scene %s is missing, starting at the village" % scene_path)
		scene_path = ""
	has_pos = bool(d.get("has_pos", false)) and not scene_path.is_empty()
	pos = Vector2(float(d.get("pos_x", 0.0)), float(d.get("pos_y", 0.0)))
	max_hp = maxi(int(d.get("max_hp", BASE_HP)), 1)
	hp = clampi(int(d.get("hp", max_hp)), 1, max_hp)
	flags = _dict(d.get("flags"))
	quests = _dict(d.get("quests"))
	party = _array(d.get("party"))
	active = _array(d.get("active"))
	coins = maxi(int(d.get("coins", 0)), 0)
	weapons = []
	for id in _array(d.get("weapons")):
		if WeaponCatalog.has(str(id)) and not weapons.has(str(id)):
			weapons.append(str(id))
	if not weapons.has(WeaponCatalog.STARTER):
		weapons.push_front(WeaponCatalog.STARTER)
	weapon = str(d.get("weapon", WeaponCatalog.STARTER))
	if not weapons.has(weapon):
		weapon = WeaponCatalog.STARTER
	bag = []
	for slot in _array(d.get("bag")):
		if slot is Dictionary and slot.has("item") and slot.has("quantity"):
			var path := str(slot.item)
			bag.append(slot if path == "" or ResourceLoader.exists(path) else {"item": "", "quantity": 0})
	words = _dict(d.get("words"))
	tier_pref = clampi(int(d.get("tier_pref", 0)), 0, 3)
	bosses = _array(d.get("bosses"))
	chests = _array(d.get("chests"))
	kingdom = _dict(d.get("kingdom"))
	curriculum = _dict(d.get("curriculum"))
	_extra = {}
	for k in d:
		if not _KNOWN.has(str(k)):
			_extra[k] = d[k]
	_migrate_overhaul()


## Saves from before the story overhaul (2026-12-01): the Prologue's main
## quest has new steps, and party members now leave their old spots (flags).
## The save format is unchanged; this only maps old values, once.
static func _migrate_overhaul() -> void:
	if bool(flags.get("story_v2", false)):
		return
	flags["story_v2"] = true
	if quests.has("p_dream") and int(quests.p_dream) >= 0:
		var old := int(quests.p_dream)
		var slimes_done := quests.has("p_slimes") and int(quests.p_slimes) == -1
		var new_step: int = [0, 2, 2, 6 if slimes_done else 3, 7, 8][clampi(old, 0, 5)]
		quests["p_dream"] = new_step
		if old >= 2:
			flags["met_lyra"] = true
	# Tam now arrives with Sol's caravan (he used to follow Oda).
	if quests.has("c3_plot") and int(quests.c3_plot) >= 0:
		flags["builder_here"] = true
		if int(quests.c3_plot) == 3:
			flags["oda_here"] = true
	for m in party:
		if m is Dictionary:
			match str(m.get("id", "")):
				"lyra":
					flags["lyra_joined"] = true
					flags["met_lyra"] = true
				"wren":
					flags["wren_joined"] = true


static func _dict(v) -> Dictionary:
	return (v as Dictionary).duplicate(true) if v is Dictionary else {}


static func _array(v) -> Array:
	return (v as Array).duplicate(true) if v is Array else []
