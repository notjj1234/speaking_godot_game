extends Node2D
## Treasure chests in live content: the boss chest at camp, bonus chests in the
## horde (transient) and the reusable chest's persistence.
##   Godot --headless --path <copy> res://tools/tests/test_chests.tscn

const CHEST := "res://interactables/treasure_chest/treasure_chest.tscn"
const CAMP := "res://levels/endless_horde/camp/camp.tscn"
const HORDE := "res://levels/endless_horde/endless_horde.tscn"
const GEM := "res://items/gem.tres"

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
	await _test_transient()
	await _test_persistent()
	_test_curve()
	await _test_boss_chest()
	await _test_horde_chest()
	get_tree().paused = false
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _chest() -> TreasureChest:
	return (load(CHEST) as PackedScene).instantiate() as TreasureChest


func _test_transient() -> void:
	var chest := _chest()
	chest.name = "TransientChest"
	chest.persistent = false
	chest.gems = 4
	add_child(chest)
	await _frames()
	var heard := [0]
	chest.opened.connect(func() -> void: heard[0] += 1)
	var before := PlayerManager.bonfire_points
	_check("transient: starts closed", not chest.is_open)
	chest.player_interact()
	await _frames()
	_check("transient: opens", chest.is_open)
	_check("transient: gems go to the purse", PlayerManager.bonfire_points == before + 4,
		"%d -> %d" % [before, PlayerManager.bonfire_points])
	_check("transient: opened fires once", heard[0] == 1)
	chest.player_interact()
	_check("transient: a second open gives nothing", PlayerManager.bonfire_points == before + 4 and heard[0] == 1)
	_check("transient: never written to the save", not SaveManager.check_persistent_value(chest.is_open_data._get_name()))
	chest.queue_free()
	await _frames()


func _test_persistent() -> void:
	var chest := _chest()
	chest.name = "SavedChest"
	chest.item_data = load(GEM)
	chest.quantity = 2
	add_child(chest)
	await _frames()
	var had := PlayerManager.item_count(GEM)
	chest.player_interact()
	await _frames()
	_check("persistent: the item goes in the bag", PlayerManager.item_count(GEM) == had + 2)
	_check("persistent: remembered in the save", SaveManager.check_persistent_value(chest.is_open_data._get_name()))
	remove_child(chest)
	chest.free()
	var again := _chest()
	again.name = "SavedChest"
	again.item_data = load(GEM)
	add_child(again)
	await _frames()
	_check("persistent: stays open when the level comes back", again.is_open)
	again.queue_free()
	await _frames()


func _test_curve() -> void:
	_check("curve: stage 5 has a bonus chest", HordeCurve.is_bonus_chest_stage(5))
	_check("curve: stage 4 has none", not HordeCurve.is_bonus_chest_stage(4))
	_check("curve: boss stage 20 has none (the boss chest waits at camp)", not HordeCurve.is_bonus_chest_stage(20))
	_check("curve: stage 25 has one", HordeCurve.is_bonus_chest_stage(25))
	_check("curve: bonus chests hold gems", HordeCurve.bonus_chest_gems(5) >= 3
		and HordeCurve.bonus_chest_gems(45) > HordeCurve.bonus_chest_gems(5))


func _test_boss_chest() -> void:
	var saved := ProgressTracker.snapshot()
	ProgressTracker.load_from_save({})
	var packed := load(CAMP) as PackedScene
	# No boss beaten: no chest.
	var camp := packed.instantiate()
	add_child(camp)
	await _frames(3)
	_check("camp: no boss chest without a boss", camp.get_node_or_null("BossChest") == null)
	camp._free_level()
	await _frames(3)
	ProgressTracker.record_boss_cleared(20)
	PlayerManager.bonfire_points = 0
	camp = packed.instantiate()
	add_child(camp)
	await _frames(3)
	var chest := camp.get_node_or_null("BossChest") as TreasureChest
	_check("camp: a boss chest waits", chest != null)
	_check("camp: it is a victory visit", camp.is_victory())
	_check("camp: the reward waits in the chest", PlayerManager.bonfire_points == 0 and ProgressTracker.boss_reward_pending() == 20,
		"points %d pending %d" % [PlayerManager.bonfire_points, ProgressTracker.boss_reward_pending()])
	if chest:
		_check("camp: the boss chest is big and transient", chest.big and not chest.persistent)
		_check("camp: the boss chest holds a rare sticker", StickerCatalog.is_rare(chest.sticker_id))
		var had := Array(SettingsManager.decor_unlocked).size()
		chest.player_interact()
		await _frames()
		_check("camp: opening it pays the boss reward", PlayerManager.bonfire_points == HordeCurve.boss_reward_gems(20),
			str(PlayerManager.bonfire_points))
		_check("camp: the reward is claimed once", ProgressTracker.boss_reward_pending() == 0)
		_check("camp: a rare sticker unlocked", Array(SettingsManager.decor_unlocked).size() == had + 1)
		_check("camp: victory gems recorded", int(camp.victory_gems) == HordeCurve.boss_reward_gems(20))
	camp._free_level()
	await _frames(3)
	camp = packed.instantiate()
	add_child(camp)
	await _frames(3)
	_check("camp: no chest after it was opened", camp.get_node_or_null("BossChest") == null)
	camp._free_level()
	await _frames(3)
	# Leaving without opening keeps it for the next visit.
	ProgressTracker.record_boss_cleared(40)
	camp = packed.instantiate()
	add_child(camp)
	await _frames(3)
	camp._free_level()
	await _frames(3)
	camp = packed.instantiate()
	add_child(camp)
	await _frames(3)
	_check("camp: an unopened boss chest is still there next visit", camp.get_node_or_null("BossChest") != null)
	camp._free_level()
	await _frames(3)
	ProgressTracker.load_from_save(saved)
	get_tree().paused = false


func _test_horde_chest() -> void:
	var horde := (load(HORDE) as PackedScene).instantiate()
	add_child(horde)
	await _frames(10)
	_check("horde: no chest on stage 4", horde.spawn_bonus_chest(4) == null)
	var chest: TreasureChest = horde.spawn_bonus_chest(5)
	_check("horde: a chest on stage 5", chest != null and chest.is_inside_tree())
	if chest:
		_check("horde: it is transient", not chest.persistent)
		_check("horde: it holds gems", chest.item_data != null and chest.item_data.resource_path == GEM
			and chest.quantity == HordeCurve.bonus_chest_gems(5))
		var again: TreasureChest = horde.spawn_bonus_chest(10)
		_check("horde: one bonus chest at a time", not is_instance_valid(chest) or chest.is_queued_for_deletion())
		_check("horde: the new one replaces it", again != null)
	horde._free_level()
	get_tree().paused = false
	await _frames(5)
