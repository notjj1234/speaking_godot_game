# global_player_manager.gd

extends Node

# Preload the player
const PLAYER = preload("res://player/player.tscn")
const INVENTORY_DATA : InventoryData = preload("res://gui/pause_menu/inventory/player_inventory.tres")

const GEM_PATH := "res://items/gem.tres"
const SWORD_PATH := "res://items/sword.tres"
const HORDE_BASE_HP := 20
const NORMAL_HP := 6
const BASE_WALK_SPEED := 100.0
const BASE_ATTACK_DAMAGE := 1
const HASTE_MAX := 5
const CRIT_MAX := 5
## Pip's satchel: each rank carries one more apple and one more potion.
const SATCHEL_MAX := 5

signal interact_pressed
## The held weapon changed (bought, picked up or switched).
signal weapon_changed(id: String)
## The hero's look changed (mirror, outfit, load or reset).
signal appearance_changed


var player: Player
var player_spawned: bool = false
var dialog_open: bool = false
var voice_only: bool = false

var bonfire_points: int = 0
var vitality_rank: int = 0
var might_rank: int = 0
var haste_rank: int = 0
var crit_rank: int = 0
var satchel_rank: int = 0
## Weapons the hero owns (WeaponCatalog ids) and the one in his hand.
var owned_weapons: PackedStringArray = PackedStringArray([WeaponCatalog.STARTER])
var equipped_weapon: String = WeaponCatalog.STARTER
var last_attack_was_crit: bool = false
## The hero's look: {category: option id} (LookCatalog). Defaults = today's hero.
var appearance: Dictionary = LookCatalog.defaults()
## False until the player has been through the look screen once (a fresh save
## shows it before the first Training).
var look_chosen: bool = false
## Three looks saved at the mirror ({} = empty slot).
var saved_outfits: Array = [{}, {}, {}]
const OUTFIT_SLOTS := 3

func _ready() -> void:
	add_player_instance()
	await get_tree().create_timer(0.2).timeout
	player_spawned = true

func add_player_instance() -> void:
	player = PLAYER.instantiate()
	add_child(player)

func set_health(hp: int, max_hp: int) -> void:
	player.max_hp = max_hp
	player.hp = hp
	player.update_hp( 0 )
	

func set_player_position(_new_pos: Vector2) -> void:
	player.global_position = _new_pos
	# A teleport, not movement: draw it in place instead of interpolating a slide.
	player.reset_physics_interpolation()

func set_as_parent(_p: Node2D) -> void:
	if player.get_parent():
		player.get_parent().remove_child(player)
	_p.add_child(player)
	pass
	

func unparent_player(_p: Node2D) -> void:
	_p.remove_child(player)


func horde_max_hp() -> int:
	return HORDE_BASE_HP + 2 * vitality_rank


func bonfire_save_dict() -> Dictionary:
	return {
		"points": bonfire_points,
		"vitality": vitality_rank,
		"might": might_rank,
		"haste": haste_rank,
		"crit": crit_rank,
		"satchel": satchel_rank,
		"weapons": Array(owned_weapons),
		"weapon": equipped_weapon,
		"look": appearance.duplicate(),
		"look_chosen": look_chosen,
		"outfits": saved_outfits.duplicate(true),
	}


func apply_saved_bonfire(data: Dictionary) -> void:
	bonfire_points = int(data.get("points", 0))
	vitality_rank = maxi(int(data.get("vitality", 0)), 0)
	might_rank = maxi(int(data.get("might", 0)), 0)
	haste_rank = clampi(int(data.get("haste", 0)), 0, HASTE_MAX)
	crit_rank = clampi(int(data.get("crit", 0)), 0, CRIT_MAX)
	satchel_rank = clampi(int(data.get("satchel", 0)), 0, SATCHEL_MAX)
	_apply_saved_weapons(data)
	_apply_saved_look(data)
	apply_combat_modifiers()


## The look from a save. Saves from before looks existed keep today's hero and
## never force the picker.
func _apply_saved_look(data: Dictionary) -> void:
	appearance = LookCatalog.sanitize(data.get("look", {}))
	look_chosen = bool(data.get("look_chosen", not data.has("look")))
	saved_outfits = []
	var slots = data.get("outfits", [])
	for i in OUTFIT_SLOTS:
		var slot = slots[i] if slots is Array and i < slots.size() else {}
		saved_outfits.append(_clean_partial(slot))
	appearance_changed.emit()


## Keeps only known {category: id} pairs.
func _clean_partial(look) -> Dictionary:
	var out := {}
	if look is Dictionary:
		for cat in look:
			if typeof(look[cat]) == TYPE_STRING and LookCatalog.has(str(cat), look[cat]):
				out[str(cat)] = look[cat]
	return out


## Changes one part of the look; false for an unknown category or id.
func set_look(cat: String, id: String) -> bool:
	if not LookCatalog.has(cat, id):
		return false
	if appearance.get(cat) != id:
		appearance[cat] = id
		appearance_changed.emit()
	return true


## Puts on a whole or partial look (an outfit, a saved slot, Random, Undo).
func wear(look: Dictionary) -> void:
	var next := appearance.duplicate()
	for cat in _clean_partial(look):
		next[cat] = look[cat]
	next = LookCatalog.sanitize(next)
	if next != appearance:
		appearance = next
		appearance_changed.emit()


func save_outfit(slot: int) -> void:
	if slot >= 0 and slot < OUTFIT_SLOTS:
		saved_outfits[slot] = appearance.duplicate()


## The mirror's Done: remember the look and save the game. Before the first
## Training (save_now false) nothing is written yet: a brand-new player
## shouldn't get a save file they never made; the next save carries the look.
func commit_look(save_now: bool = true) -> void:
	look_chosen = true
	# The title screen (no save loaded there yet) can show this hero.
	SettingsManager.decor_hero_look = appearance.duplicate()
	SettingsManager.save_settings()
	if save_now and get_node_or_null("/root/SaveManager"):
		SaveManager.save_game()


## The look part of the save's bonfire dict (patched in from the title).
func bonfire_look_dict() -> Dictionary:
	return {"look": appearance.duplicate(), "look_chosen": look_chosen, "outfits": saved_outfits.duplicate(true)}


## The title screen (no save loaded yet): wear the saved look, so the hero on
## the title, Main Game and the mirror all start from it. Without a save, the
## look last chosen on this device (settings) is used.
func restore_look_for_title() -> void:
	var bonfire = SaveManager.read_saved_bonfire()
	if bonfire is Dictionary and bonfire.has("look"):
		_apply_saved_look(bonfire)
		return
	var last: Dictionary = SettingsManager.decor_hero_look
	if not last.is_empty():
		appearance = LookCatalog.sanitize(last)
		look_chosen = true
		appearance_changed.emit()


## Weapons from a save. Old saves had the sword as a bag item plus a
## "sword_equipped" flag: that becomes the owned (and maybe held) sword.
func _apply_saved_weapons(data: Dictionary) -> void:
	owned_weapons = PackedStringArray([WeaponCatalog.STARTER])
	for id in data.get("weapons", []):
		if WeaponCatalog.has(str(id)) and not owned_weapons.has(str(id)):
			owned_weapons.append(str(id))
	var held := str(data.get("weapon", WeaponCatalog.STARTER))
	if _take_legacy_sword():
		if not owned_weapons.has("sword"):
			owned_weapons.append("sword")
		if bool(data.get("sword_equipped", false)):
			held = "sword"
	elif bool(data.get("sword_equipped", false)) and owned_weapons.has("sword"):
		held = "sword"
	equipped_weapon = held if owned_weapons.has(held) else WeaponCatalog.STARTER
	weapon_changed.emit(equipped_weapon)


## Removes the old sword item from the bag; true if there was one.
func _take_legacy_sword() -> bool:
	var found := false
	var inv: InventoryData = INVENTORY_DATA
	for i in inv.slots.size():
		var slot: SlotData = inv.slots[i]
		if slot == null or slot.item_data == null:
			continue
		if slot.item_data.resource_path == SWORD_PATH or slot.item_data.equip_id == "sword":
			inv.slots[i] = null
			found = true
	if found:
		inv.emit_changed()
	return found


func attack_damage() -> int:
	return BASE_ATTACK_DAMAGE + might_rank + current_weapon().damage_bonus


func current_weapon() -> WeaponData:
	return WeaponCatalog.get_weapon(equipped_weapon)


func owns_weapon(id: String) -> bool:
	return owned_weapons.has(id)


## Adds a weapon to the armory. False if it was already owned or unknown.
func unlock_weapon(id: String) -> bool:
	if not WeaponCatalog.has(id) or owned_weapons.has(id):
		return false
	owned_weapons.append(id)
	return true


## Puts an owned weapon in the hero's hand (and saves). False if not owned.
func equip_weapon(id: String) -> bool:
	if not owned_weapons.has(id):
		return false
	equipped_weapon = id
	apply_combat_modifiers()
	weapon_changed.emit(id)
	SaveManager.save_game()
	return true


func crit_chance() -> float:
	# Rank 0 still crits, so practice swings can show one. Each rank adds 10%.
	return clampf(0.25 + 0.10 * float(crit_rank), 0.0, 0.75)


func roll_attack_damage() -> int:
	var damage := attack_damage()
	last_attack_was_crit = randf() < crit_chance()
	if last_attack_was_crit:
		return damage * 2
	return damage


func apply_combat_modifiers() -> void:
	if player == null:
		return
	var hurt: HurtBox = player.get_node_or_null("Sprite2D/AttackHurtBox")
	if hurt:
		hurt.damage = attack_damage()
	var walk := player.get_node_or_null("StateMachine/Walk")
	if walk:
		walk.set("move_speed", BASE_WALK_SPEED * (1.0 + 0.08 * float(haste_rank)))
	if player.has_method("refresh_weapon"):
		player.refresh_weapon()


func revive_for_horde() -> void:
	if player == null:
		return
	var word_tracker := get_node_or_null("/root/WordTracker")
	if word_tracker:
		word_tracker.speech_challenge_active = false
	if player.has_method("cancel_invulnerability"):
		player.cancel_invulnerability()
	else:
		player.invulnerable = false
		if player.hit_box:
			player.hit_box.monitoring = true
	# Drop any leftover stun/attack state from the death blow.
	if player.state_machine:
		var idle := player.state_machine.get_node_or_null("Idle")
		if idle:
			player.state_machine.change_state(idle)
	set_health(horde_max_hp(), horde_max_hp())
	apply_combat_modifiers()
	# Brief spawn grace so the killer's leftover overlap / first spawn cannot
	# apply delayed contact damage the moment the run resumes.
	if player.has_method("make_invulnerable"):
		player.make_invulnerable(1.25)


func convert_gems_to_points() -> void:
	var gem_slots: Array[SlotData] = []
	for slot in INVENTORY_DATA.slots:
		if slot == null or slot.item_data == null:
			continue
		if slot.item_data.resource_path != GEM_PATH:
			continue
		gem_slots.append(slot)
	var gained := 0
	for slot in gem_slots:
		gained += slot.quantity
		slot.quantity = 0
	bonfire_points += gained


func upgrade_cost(stat: String) -> int:
	return 2 + _rank_for(stat)


func try_upgrade(stat: String, discount: int = 0) -> String:
	var rank := _rank_for(stat)
	if stat == "haste" and rank >= HASTE_MAX:
		return "Speed is maxed"
	if stat == "crit" and rank >= CRIT_MAX:
		return "Crit is maxed"
	var cost := maxi(2 + rank - discount, 1)
	if bonfire_points < cost:
		return "Not enough coins"
	bonfire_points -= cost
	_set_rank(stat, rank + 1)
	if stat == "vitality":
		set_health(horde_max_hp(), horde_max_hp())
	apply_combat_modifiers()
	SaveManager.save_game()
	return ""


func item_count(item_path: String) -> int:
	var total := 0
	for slot in INVENTORY_DATA.slots:
		if slot == null or slot.item_data == null:
			continue
		if slot.item_data.resource_path == item_path:
			total += slot.quantity
	return total


## The quick-use heal slots: use one of the item at `item_path` (the same
## effects as the bag) and take it out of the bag. Returns "" when used,
## otherwise why not, worded for the player. Unlike the bag, it never spends a
## heal at full health.
func use_consumable(item_path: String) -> String:
	if WordTracker.speech_challenge_active or get_tree().paused:
		return "Not right now"
	var slot: SlotData = null
	for s in INVENTORY_DATA.slots:
		if s and s.item_data and s.item_data.resource_path == item_path and s.quantity > 0:
			slot = s
			break
	if slot == null:
		var item := load(item_path) as ItemData
		var noun := item.name.to_lower() if item else "item"
		return "No %ss - buy them at camp" % noun
	if player == null or player.hp >= player.max_hp:
		return "Already at full health"
	if not slot.item_data.use():
		return "Can't use that now"
	slot.quantity -= 1
	return ""


func _rank_for(stat: String) -> int:
	match stat:
		"vitality":
			return vitality_rank
		"might":
			return might_rank
		"haste":
			return haste_rank
		"crit":
			return crit_rank
	return 0


func _set_rank(stat: String, value: int) -> void:
	match stat:
		"vitality":
			vitality_rank = value
		"might":
			might_rank = value
		"haste":
			haste_rank = value
		"crit":
			crit_rank = value
