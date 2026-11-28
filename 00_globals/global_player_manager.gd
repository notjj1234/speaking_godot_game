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

signal interact_pressed
## The held weapon changed (bought, picked up or switched).
signal weapon_changed(id: String)


var player: Player
var player_spawned: bool = false
var dialog_open: bool = false
var voice_only: bool = false

var bonfire_points: int = 0
var vitality_rank: int = 0
var might_rank: int = 0
var haste_rank: int = 0
var crit_rank: int = 0
## Weapons the hero owns (WeaponCatalog ids) and the one in his hand.
var owned_weapons: PackedStringArray = PackedStringArray([WeaponCatalog.STARTER])
var equipped_weapon: String = WeaponCatalog.STARTER
var last_attack_was_crit: bool = false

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
		"weapons": Array(owned_weapons),
		"weapon": equipped_weapon,
	}


func apply_saved_bonfire(data: Dictionary) -> void:
	bonfire_points = int(data.get("points", 0))
	vitality_rank = maxi(int(data.get("vitality", 0)), 0)
	might_rank = maxi(int(data.get("might", 0)), 0)
	haste_rank = clampi(int(data.get("haste", 0)), 0, HASTE_MAX)
	crit_rank = clampi(int(data.get("crit", 0)), 0, CRIT_MAX)
	_apply_saved_weapons(data)
	apply_combat_modifiers()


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
		return "Not enough gems"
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
