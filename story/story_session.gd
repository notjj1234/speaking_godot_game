## Story mode's runtime session (docs/story_mode/PLAN.md §4 "Session & save").
##
## The horde and the story share PlayerManager and its bag, so entering the
## story swaps the horde's runtime state (coins, ranks, weapons, bag, HP) out
## for the story's own, and leaving swaps it back. The look is shared and kept.
## While `active`, SaveManager.save_game() writes only the `story` key (plus
## progress and the look), never the horde's scene/player/items/bonfire, so a
## crash mid-story can't damage the horde save.
class_name StorySession
extends RefCounted

## True from the first story level's _ready until the player leaves the story.
static var active: bool = false
## Set by travel() for story -> story moves, so the old level's exit doesn't
## end the session.
static var travelling: bool = false
static var _level: WeakRef = null
static var _horde_bonfire: Dictionary = {}
static var _horde_bag: Array = []
static var _horde_hp: Vector2i = Vector2i(-1, -1)
## Where the next story level puts the hero (saved position), if anywhere.
static var _pending_pos = null
## Or the Marker2D (group "story_spawn") of that name in the next level.
static var _pending_marker := ""


## Title "Story": continue the saved story, or start a new one in Dunmire.
static func start_from_title() -> void:
	StoryState.apply(SaveManager.read_saved_story())
	_go_to_saved_place()


## Pause -> Load while in the story: back to the last story save.
static func continue_from_save() -> void:
	if not active:
		start_from_title()
		return
	StoryState.apply(SaveManager.read_saved_story())
	_apply_story_to_player()
	_go_to_saved_place()


## Story -> story move (region exits, talks). `marker` = a story_spawn
## Marker2D name in the destination ("" = its PlayerSpawn).
static func travel(level_path: String, marker: String = "") -> void:
	if LevelManager.is_loading:
		return
	sync_to_state()
	travelling = active
	_pending_marker = marker
	_pending_pos = null
	PlayerManager.player_spawned = marker != ""
	LevelManager.load_new_level(level_path, "", Vector2.ZERO)


## The rest spot the party wakes at after a defeat (the current spot).
static func set_rest_point() -> void:
	sync_to_state()
	StoryState.flags["rest_scene"] = StoryState.scene_path
	StoryState.flags["rest_x"] = StoryState.pos.x
	StoryState.flags["rest_y"] = StoryState.pos.y


## After a lost battle: full HP, back at the last rest spot (coins kept).
static func respawn_at_rest() -> void:
	StoryParty.heal_all()
	var scene := str(StoryState.flags.get("rest_scene", StoryState.START_SCENE))
	if scene == "" or not ResourceLoader.exists(scene):
		scene = StoryState.START_SCENE
	sync_to_state()
	travelling = active
	_pending_marker = ""
	if StoryState.flags.has("rest_x"):
		_pending_pos = Vector2(float(StoryState.flags.rest_x), float(StoryState.flags.rest_y))
		PlayerManager.player_spawned = true
	else:
		_pending_pos = null
		PlayerManager.player_spawned = false
	PlayerHud.show_notice("You wake up by the fire, ready to try again.")
	LevelManager.load_new_level(scene, "", Vector2.ZERO)


static func _go_to_saved_place() -> void:
	var path := StoryState.scene_path if not StoryState.scene_path.is_empty() else StoryState.START_SCENE
	_pending_pos = StoryState.pos if StoryState.has_pos else null
	# The loaded state wins: the level being left must not sync over it.
	_level = null
	# A saved spot wins over the level's PlayerSpawn; a new story uses the spawn.
	PlayerManager.player_spawned = _pending_pos != null
	travelling = active
	print("✅ Story: %s %s" % ["continuing in" if _pending_pos != null else "starting at", path])
	LevelManager.load_new_level(path, "", Vector2.ZERO)


## StoryLevel._ready (after Level._ready parented the hero).
static func on_level_ready(level: Node) -> void:
	travelling = false
	_level = weakref(level)
	if not active:
		_enter()
	if level.scene_file_path != "":
		StoryState.scene_path = level.scene_file_path
	if _pending_pos != null:
		PlayerManager.set_player_position(_pending_pos)
		_pending_pos = null
	elif _pending_marker != "":
		for m in level.get_tree().get_nodes_in_group("story_spawn"):
			if m.name == _pending_marker and level.is_ancestor_of(m):
				PlayerManager.set_player_position(m.global_position)
				break
		_pending_marker = ""
	StoryParty.ensure_hero()
	StoryParty.sync_hero_to_player()


## StoryLevel._exit_tree: leaving the story unless it's a story -> story move.
static func on_level_exit(level: Node) -> void:
	if _level != null and _level.get_ref() == level:
		sync_to_state()
	if travelling:
		return
	_exit()


static func _enter() -> void:
	_horde_bonfire = PlayerManager.bonfire_save_dict()
	_horde_bag = PlayerManager.INVENTORY_DATA.get_save_data()
	var p := PlayerManager.player
	_horde_hp = Vector2i(p.hp, p.max_hp) if p else Vector2i(-1, -1)
	active = true
	_apply_story_to_player()
	print("✅ Story: session started (horde state put aside)")


## The story's coins, weapons and bag into PlayerManager; the look stays.
static func _apply_story_to_player() -> void:
	var d := PlayerManager.bonfire_save_dict()
	d["points"] = StoryState.coins
	for rank in ["vitality", "might", "haste", "crit", "satchel"]:
		d[rank] = 0
	d["weapons"] = StoryState.weapons.duplicate()
	d["weapon"] = StoryState.weapon
	PlayerManager.apply_saved_bonfire(d)
	PlayerManager.INVENTORY_DATA.parse_save_data(StoryState.bag)


static func _exit() -> void:
	if not active:
		return
	active = false
	_level = null
	var d := _horde_bonfire.duplicate(true)
	d.merge(PlayerManager.bonfire_look_dict(), true)
	PlayerManager.apply_saved_bonfire(d)
	PlayerManager.INVENTORY_DATA.parse_save_data(_horde_bag)
	if _horde_hp.x >= 0 and PlayerManager.player:
		PlayerManager.set_health(_horde_hp.x, _horde_hp.y)
	print("✅ Story: session ended (horde state restored)")


## Live story state -> StoryState (before every story save and on exit).
static func sync_to_state() -> void:
	if not active:
		return
	StoryState.coins = PlayerManager.bonfire_points
	StoryState.weapons = Array(PlayerManager.owned_weapons)
	StoryState.weapon = PlayerManager.equipped_weapon
	StoryState.bag = PlayerManager.INVENTORY_DATA.get_save_data()
	var level: Node = _level.get_ref() if _level != null else null
	var p := PlayerManager.player
	if level != null and is_instance_valid(level) and level.is_inside_tree() and p:
		StoryState.scene_path = level.scene_file_path
		StoryState.pos = p.global_position
		StoryState.has_pos = true
		StoryState.hp = maxi(p.hp, 1)
		StoryState.max_hp = maxi(p.max_hp, 1)
		var hero := StoryParty.member("hero")
		if not hero.is_empty():
			hero["hp"] = StoryState.hp


## The horde's bonfire as it was before the story (for a first-ever save).
static func horde_bonfire() -> Dictionary:
	var d := _horde_bonfire.duplicate(true) if not _horde_bonfire.is_empty() else PlayerManager.bonfire_save_dict()
	d.merge(PlayerManager.bonfire_look_dict(), true)
	return d
