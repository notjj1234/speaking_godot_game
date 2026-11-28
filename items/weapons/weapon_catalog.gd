class_name WeaponCatalog
extends RefCounted
## Every weapon, in shop order. The stick is the free starter and the
## fallback for unknown ids (old or hand-edited saves).

const IDS := ["stick", "sword", "spear", "axe", "staff", "hammer"]
const DIR := "res://items/weapons/%s.tres"
const STARTER := "stick"

static var _cache := {}


static func ids() -> PackedStringArray:
	return PackedStringArray(IDS)


static func has(id: String) -> bool:
	return id in IDS


static func get_weapon(id: String) -> WeaponData:
	if not has(id):
		id = STARTER
	if not _cache.has(id):
		_cache[id] = load(DIR % id)
	return _cache[id]


## An ItemData for a dropped weapon (pickups and icons): picking it up
## unlocks the weapon instead of filling a bag slot.
static func item_for(id: String) -> ItemData:
	var w := get_weapon(id)
	var item := ItemData.new()
	item.name = w.display_name
	item.description = "A new weapon for your hero."
	item.texture = w.texture
	item.weapon_id = w.id
	return item
