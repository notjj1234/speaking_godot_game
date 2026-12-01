## Story mode party: who can join, their battle stats and commands, and the
## live party in StoryState.party ([{id, level, xp, hp, max_hp}]).
## The hero is always first; their HP is mirrored to StoryState.hp / the
## HUD hearts (PlayerManager) after every battle.
class_name StoryParty
extends RefCounted

const HERO_SHEET := "res://player/Sprites/PlayerSprite03.png"
const MAX_LEVEL := 30
const MAX_ACTIVE := 4

## base stats at level 1 and growth per level. commands = word ids
## (sentence_data/story_words.json, topic "battle").
const MEMBERS := {
	"hero": {"name": "You", "sheet": HERO_SHEET, "portrait": "",
		"hp": 12, "atk": 4, "def": 1, "spd": 5, "g_hp": 3, "g_atk": 1.0, "g_def": 0.5,
		"commands": ["cmd_attack", "cmd_defend", "cmd_item", "cmd_talk", "cmd_run"]},
	"lyra": {"name": "Lyra", "sheet": "res://npc/sprites/hero_style/bard.png",
		"portrait": "res://npc/sprites/portraits/bard_portrait.png",
		"hp": 9, "atk": 2, "def": 1, "spd": 6, "g_hp": 2, "g_atk": 0.6, "g_def": 0.4,
		"commands": ["cmd_sing", "cmd_attack", "cmd_defend"]},
	"wren": {"name": "Wren", "sheet": "res://npc/sprites/hero_style/scout.png",
		"portrait": "res://npc/sprites/portraits/scout_portrait.png",
		"hp": 10, "atk": 5, "def": 1, "spd": 8, "g_hp": 2, "g_atk": 1.2, "g_def": 0.4,
		"commands": ["cmd_shoot", "cmd_defend"]},
	"oda": {"name": "Oda", "sheet": "res://npc/sprites/hero_style/oda.png",
		"portrait": "res://npc/sprites/portraits/oda_portrait.png",
		"hp": 16, "atk": 4, "def": 3, "spd": 3, "g_hp": 4, "g_atk": 0.8, "g_def": 1.0,
		"commands": ["cmd_guard_all", "cmd_attack", "cmd_defend"]},
	"corrin": {"name": "Corrin", "sheet": "res://npc/sprites/hero_style/corrin.png",
		"portrait": "res://npc/sprites/portraits/corrin_portrait.png",
		"hp": 9, "atk": 6, "def": 1, "spd": 6, "g_hp": 2, "g_atk": 1.4, "g_def": 0.3,
		"commands": ["cmd_magic", "cmd_wisdom", "cmd_defend"]},
}


static func ensure_hero() -> void:
	if StoryState.party.is_empty() or str(StoryState.party[0].get("id", "")) != "hero":
		var hero := _fresh("hero", 1)
		hero["hp"] = StoryState.hp
		StoryState.party.push_front(hero)
	if StoryState.active.is_empty():
		StoryState.active = ["hero"]


static func _fresh(id: String, level: int) -> Dictionary:
	var m := {"id": id, "level": level, "xp": 0}
	m["max_hp"] = stat(id, "hp", level)
	m["hp"] = m["max_hp"]
	return m


static func has_member(id: String) -> bool:
	return StoryState.party.any(func(m): return str(m.get("id", "")) == id)


## Adds a companion (once) at about the hero's level; returns false if known.
static func join(id: String) -> bool:
	ensure_hero()
	if not MEMBERS.has(id) or has_member(id):
		return false
	var lvl := maxi(1, int(member("hero").get("level", 1)) - 1)
	StoryState.party.append(_fresh(id, lvl))
	if StoryState.active.size() < MAX_ACTIVE:
		StoryState.active.append(id)
	print("✅ Story: %s joined the party" % MEMBERS[id].name)
	return true


static func member(id: String) -> Dictionary:
	for m in StoryState.party:
		if str(m.get("id", "")) == id:
			return m
	return {}


## The members who fight (party order, up to MAX_ACTIVE), as live dicts.
static func fighters() -> Array:
	ensure_hero()
	var out: Array = []
	for m in StoryState.party:
		if StoryState.active.has(str(m.id)) and out.size() < MAX_ACTIVE:
			out.append(m)
	return out


static func stat(id: String, key: String, level: int) -> int:
	var d: Dictionary = MEMBERS.get(id, MEMBERS.hero)
	var base := float(d.get(key, 1))
	var growth := float(d.get("g_" + key, 0.0))
	if key == "spd":
		return int(base)
	return int(round(base + growth * float(level - 1)))


## Attack including the hero's weapon (WeaponData.damage_bonus).
static func attack_of(m: Dictionary) -> int:
	var a := stat(str(m.id), "atk", int(m.level))
	if str(m.id) == "hero":
		var w := WeaponCatalog.get_weapon(PlayerManager.equipped_weapon)
		if w:
			a += int(w.damage_bonus) * 2
	return a


static func defense_of(m: Dictionary) -> int:
	return stat(str(m.id), "def", int(m.level))


static func xp_for_next(level: int) -> int:
	return 10 + level * level * 6


## Adds XP to every fighter; returns the names that levelled up.
static func give_xp(amount: int) -> Array:
	var ups: Array = []
	for m in fighters():
		m["xp"] = int(m.get("xp", 0)) + amount
		while int(m.level) < MAX_LEVEL and int(m.xp) >= xp_for_next(int(m.level)):
			m["xp"] = int(m.xp) - xp_for_next(int(m.level))
			m["level"] = int(m.level) + 1
			var new_max := stat(str(m.id), "hp", int(m.level))
			m["hp"] = int(m.hp) + (new_max - int(m.max_hp))
			m["max_hp"] = new_max
			ups.append(display_name(str(m.id)))
	return ups


static func heal_all() -> void:
	for m in StoryState.party:
		m["hp"] = int(m.get("max_hp", 1))
	sync_hero_to_player()


static func display_name(id: String) -> String:
	return str(MEMBERS.get(id, {}).get("name", id))


static func commands(id: String) -> Array:
	var cmds: Array = (MEMBERS.get(id, MEMBERS.hero).commands as Array).duplicate()
	# The Magic staff gives the hero a spell (CAST weapons).
	if id == "hero":
		var w := WeaponCatalog.get_weapon(PlayerManager.equipped_weapon)
		if w and int(w.style) == WeaponData.Style.CAST and not cmds.has("cmd_magic"):
			cmds.insert(1, "cmd_magic")
	return cmds


## Hero HP -> StoryState + the HUD hearts.
static func sync_hero_to_player() -> void:
	var hero := member("hero")
	if hero.is_empty():
		return
	StoryState.max_hp = int(hero.max_hp)
	StoryState.hp = maxi(int(hero.hp), 1)
	if PlayerManager.player:
		PlayerManager.set_health(StoryState.hp, StoryState.max_hp)


## One item out of the (story) bag; false when there is none.
static func consume_item(path: String) -> bool:
	var inv := PlayerManager.INVENTORY_DATA
	for i in inv.slots.size():
		var s: SlotData = inv.slots[i]
		if s and s.item_data and s.item_data.resource_path == path and s.quantity > 0:
			s.quantity -= 1
			if s.quantity <= 0:
				inv.slots[i] = null
			return true
	return false
