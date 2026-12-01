extends Node

const SAVE_PATH = "user://"

signal game_loaded

var current_save: Dictionary = {
	scene_path = "",
	player = {
		hp = 1, 
		max_hp = 1, 
		pos_x = 0,
		pos_y = 0
	},
	items = [],
	persistence = [],
	quests = [],
	bonfire = {
		"points": 0,
		"vitality": 0,
		"might": 0,
		"haste": 0,
		"crit": 0,
		"weapons": ["stick"],
		"weapon": "stick",
		"look": LookCatalog.defaults(),
		"look_chosen": false,
		"outfits": [{}, {}, {}]
	}
}

var _boot_progress_loaded := false


func _ready() -> void:
	# ProgressTracker is registered after SaveManager; defer until it exists.
	call_deferred("_boot_load_progress_only")


func _boot_load_progress_only() -> void:
	if _boot_progress_loaded:
		return
	_boot_progress_loaded = true
	if not has_save():
		return
	var file := FileAccess.open(SAVE_PATH + "save.sav", FileAccess.READ)
	if file == null:
		return
	var json := JSON.new()
	var err := json.parse(file.get_line())
	if err != OK:
		return
	var save_dict = json.get_data()
	if not (save_dict is Dictionary):
		return
	# Do NOT replace current_save or warp the scene. Progress only.
	if save_dict.has("progress") and save_dict.progress is Dictionary:
		var tracker := get_node_or_null("/root/ProgressTracker")
		if tracker and tracker.has_method("load_from_save"):
			tracker.load_from_save(save_dict.progress)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH + "save.sav")


func save_game() -> void:
	# Story mode never writes the horde's scene/player/items/bonfire
	# (docs/story_mode/PLAN.md §4): only `story`, progress and the look.
	if StorySession.active:
		_save_story_only()
		return
	update_player_data()
	update_scene_path()
	update_item_data()
	update_bonfire_data()
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker and tracker.has_method("snapshot"):
		current_save["progress"] = tracker.snapshot()
	# The story key lives on disk (story saves write it there directly), so a
	# horde save carries the newest one instead of a stale or missing copy.
	var disk_story = _read_raw_save().get("story")
	if disk_story is Dictionary:
		current_save["story"] = disk_story
	var file := FileAccess.open(SAVE_PATH + "save.sav", FileAccess.WRITE)
	if file == null:
		print("❌ SaveManager: Failed to open save file for writing")
		return
	var save_json = JSON.stringify(current_save)
	file.store_line(save_json)


## The save's raw dict (any readable one, even without a scene), or {}.
func _read_raw_save() -> Dictionary:
	if not has_save():
		return {}
	var file := FileAccess.open(SAVE_PATH + "save.sav", FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_line()) != OK or not (json.get_data() is Dictionary):
		return {}
	return json.get_data()


## Story mode's save: the file as it is, with `story`, `progress` and the
## bonfire look keys replaced. With no save yet, the horde keys are the
## defaults (empty scene_path, so the title's Load stays hidden).
func _save_story_only() -> void:
	StorySession.sync_to_state()
	var data := _read_raw_save()
	if data.is_empty():
		data = current_save.duplicate(true)
		data["bonfire"] = StorySession.horde_bonfire()
	var bonfire = data.get("bonfire", {})
	if not (bonfire is Dictionary):
		bonfire = {}
	bonfire.merge(PlayerManager.bonfire_look_dict(), true)
	data["bonfire"] = bonfire
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker and tracker.has_method("snapshot"):
		data["progress"] = tracker.snapshot()
	data["story"] = StoryState.snapshot()
	current_save["story"] = data["story"]
	var file := FileAccess.open(SAVE_PATH + "save.sav", FileAccess.WRITE)
	if file == null:
		print("❌ SaveManager: Failed to open save file for the story")
		return
	file.store_line(JSON.stringify(data))
	print("✅ SaveManager: story saved")


## The save's story dict, or {} when there is no story yet.
func read_saved_story() -> Dictionary:
	var story = _read_raw_save().get("story", {})
	return story if story is Dictionary else {}


## The save's bonfire dict (look, weapons, points...), or {} with no save.
func read_saved_bonfire() -> Dictionary:
	var bonfire = _read_raw_save().get("bonfire", {})
	return bonfire if bonfire is Dictionary else {}


## The title's look editor: put `look_part` ({look, look_chosen, outfits})
## into the save's bonfire dict and write it back. Every other key stays as it
## was; with no (readable) save nothing is written.
func patch_saved_look(look_part: Dictionary) -> void:
	var data := _read_raw_save()
	if not (current_save.get("bonfire") is Dictionary):
		current_save["bonfire"] = {}
	for k in look_part:
		current_save["bonfire"][k] = look_part[k]
	if data.is_empty():
		return
	var bonfire = data.get("bonfire", {})
	if not (bonfire is Dictionary):
		bonfire = {}
	for k in look_part:
		bonfire[k] = look_part[k]
	data["bonfire"] = bonfire
	var file := FileAccess.open(SAVE_PATH + "save.sav", FileAccess.WRITE)
	if file == null:
		print("❌ SaveManager: Failed to open save file for the look")
		return
	file.store_line(JSON.stringify(data))
	print("✅ SaveManager: look saved from the title")


## True when load_game() would actually start loading. Callers that wait for
## the level load must check this first, or they wait forever on a bad save.
func can_load() -> bool:
	return not _read_loadable_save().is_empty()


## The save as a Dictionary, or {} when it is missing, unreadable, corrupt or
## has no scene/player data.
func _read_loadable_save() -> Dictionary:
	if not has_save():
		print("❌ SaveManager: No save file found")
		return {}
	var file := FileAccess.open(SAVE_PATH + "save.sav", FileAccess.READ)
	if file == null:
		print("❌ SaveManager: Failed to open save file for reading")
		return {}
	var json := JSON.new()
	if json.parse(file.get_line()) != OK or not (json.get_data() is Dictionary):
		print("❌ SaveManager: save file is corrupt — not loading")
		return {}
	var save_dict: Dictionary = json.get_data()
	if str(save_dict.get("scene_path", "")).is_empty() or not (save_dict.get("player") is Dictionary):
		print("❌ SaveManager: save has no scene or player data (reset save?) — not loading")
		return {}
	return save_dict


func load_game() -> void:
	# Pause -> Load inside the story goes back to the last story save.
	if StorySession.active:
		StorySession.continue_from_save()
		return
	var save_dict := _read_loadable_save()
	if save_dict.is_empty():
		return
	current_save = save_dict

	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker and tracker.has_method("load_from_save"):
		var progress: Dictionary = {}
		if current_save.has("progress") and current_save.progress is Dictionary:
			progress = current_save.progress
		tracker.load_from_save(progress)

	# The saved position is applied below; PlayerSpawn must not move the player
	# back to the level's spawn point (player_spawned is false after Main Menu).
	PlayerManager.player_spawned = true
	LevelManager.load_new_level(current_save.scene_path, "", Vector2.ZERO)
	
	await LevelManager.level_load_started
	
	PlayerManager.set_player_position(Vector2(current_save.player.pos_x, current_save.player.pos_y))
	PlayerManager.set_health(current_save.player.hp, current_save.player.max_hp)
	PlayerManager.INVENTORY_DATA.parse_save_data(current_save.items)
	var bonfire_data: Dictionary = {}
	if current_save.has("bonfire") and current_save.bonfire is Dictionary:
		bonfire_data = current_save.bonfire
	PlayerManager.apply_saved_bonfire(bonfire_data)
	
	await LevelManager.level_loaded
	
	game_loaded.emit()

func update_player_data() -> void:
	var p : Player = PlayerManager.player
	current_save.player.hp = p.hp
	current_save.player.max_hp = p.max_hp
	current_save.player.pos_x = p.global_position.x
	current_save.player.pos_y = p.global_position.y

func update_scene_path() -> void:
	var p : String = ""
	for c in get_tree().root.get_children():
		# A story level (even one being freed) is never the horde's place.
		if c is Level and not c is StoryLevel:
			p = c.scene_file_path
			break
	# Never resume mid-Training (autosaves fire there too): it saves as "go to
	# the horde"; the title still routes unfinished players back to Training.
	if p == TrainingState.TRAINING_PATH:
		p = TrainingState.HORDE_PATH
	# Keep previous scene_path when no Level is current (e.g. title screen).
	if p != "":
		current_save.scene_path = p
	
func update_item_data() -> void:
	current_save.items = PlayerManager.INVENTORY_DATA.get_save_data()


func update_bonfire_data() -> void:
	current_save.bonfire = PlayerManager.bonfire_save_dict()
	
	
func add_persistent_value(value: String) -> void:
	if check_persistent_value(value) == false:
		current_save.persistence.append(value)
	pass

func check_persistent_value(value: String) -> bool:
	var p = current_save.persistence as Array
	return p.has(value)


func reset_save() -> void:
	# Wipe the save file and every piece of runtime progress it feeds.
	if FileAccess.file_exists(SAVE_PATH + "save.sav"):
		DirAccess.remove_absolute(SAVE_PATH + "save.sav")
	current_save = {
		scene_path = "",
		player = {
			hp = 1,
			max_hp = 1,
			pos_x = 0,
			pos_y = 0
		},
		items = [],
		persistence = [],
		quests = [],
		bonfire = {
			"points": 0,
			"vitality": 0,
			"might": 0,
			"haste": 0,
			"crit": 0,
			"weapons": ["stick"],
			"weapon": "stick",
			"look": LookCatalog.defaults(),
			"look_chosen": false,
			"outfits": [{}, {}, {}]
		}
	}
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker and tracker.has_method("load_from_save"):
		tracker.load_from_save({})
	StoryState.reset()
	# Belt and braces: on some platforms (web/IndexedDB) remove reports OK but
	# the file persists — write the fresh empty save so a reset survives reboot.
	var wipe := FileAccess.open(SAVE_PATH + "save.sav", FileAccess.WRITE)
	if wipe:
		wipe.store_line(JSON.stringify(current_save))
		wipe.close()
	print("✅ SaveManager: save reset.")
