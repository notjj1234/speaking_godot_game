extends Node
## Story mode M1: the story's save never touches the horde's. Run headless on a
## scratch copy only (it writes user://save.sav):
##   Godot --headless --path <copy> res://tools/tests/test_story_save.tscn
## - entering the story puts the horde's coins / weapons / bag aside
## - a story save writes only `story` (+ progress and the look)
## - leaving restores the horde state; the look carries over
## - a horde save keeps the story key; Continue restores position and bag
## - pause -> Load inside the story reloads the story save
## - Reset clears the story

const SAVE_FILE := "user://save.sav"
const HORDE_PATH := "res://levels/endless_horde/endless_horde.tscn"
const TITLE := "res://levels/title_screen/title_screen.tscn"
const APPLE := "res://items/apple.tres"
const POTION := "res://items/potion.tres"
const STORY_POS := Vector2(296, 300)

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _await_signal(sig: Signal, limit: float) -> bool:
	var state := {"fired": false}
	var mark := func(_a = null, _b = null) -> void: state["fired"] = true
	sig.connect(mark, CONNECT_ONE_SHOT)
	var timer := get_tree().create_timer(limit, true, false, true)
	while not state["fired"] and timer.time_left > 0.0:
		await get_tree().process_frame
	if sig.is_connected(mark):
		sig.disconnect(mark)
	return state["fired"]


## Waits until a load finished and `cond` holds (level_loaded can be a stale
## emit from an earlier load). Returns true if it did within `limit` seconds.
func _await_loaded(cond: Callable, limit: float = 15.0) -> bool:
	var timer := get_tree().create_timer(limit, true, false, true)
	await get_tree().process_frame
	while timer.time_left > 0.0:
		if not LevelManager.is_loading and cond.call():
			await _frames(5)
			return true
		await get_tree().process_frame
	return false


func _in_story() -> bool:
	var scene := get_tree().current_scene
	return StorySession.active and scene != null and scene.name == "Dunmire"


func _at_title() -> bool:
	var scene := get_tree().current_scene
	return not StorySession.active and scene != null and scene.scene_file_path == TITLE


func _read_save() -> Dictionary:
	var f := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_line())
	return data if data is Dictionary else {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _run() -> void:
	get_tree().current_scene = null
	var horde_bonfire := {
		"points": 42, "vitality": 1, "might": 2, "haste": 0, "crit": 0, "satchel": 1,
		"weapons": ["stick", "axe"], "weapon": "axe",
		"look": LookCatalog.defaults(), "look_chosen": true, "outfits": [{}, {}, {}],
	}
	var horde_items := [{"item": APPLE, "quantity": 2}]
	var f := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	f.store_line(JSON.stringify({
		"scene_path": HORDE_PATH,
		"player": {"hp": 15, "max_hp": 22, "pos_x": 10, "pos_y": 20},
		"items": horde_items, "persistence": [], "quests": [], "bonfire": horde_bonfire,
	}))
	f.close()
	# As if the horde save had been loaded this session.
	SaveManager.current_save = _read_save()
	PlayerManager.apply_saved_bonfire(horde_bonfire)
	PlayerManager.INVENTORY_DATA.parse_save_data(horde_items)
	PlayerManager.set_health(15, 22)

	# --- enter a brand-new story
	StorySession.start_from_title()
	_check("story level loads", await _await_loaded(_in_story))
	var scene := get_tree().current_scene
	_check("story starts in Dunmire", scene != null and scene.name == "Dunmire", str(scene))
	_check("session active", StorySession.active)
	_check("story coins start at 0", PlayerManager.bonfire_points == 0, str(PlayerManager.bonfire_points))
	_check("story holds the stick", PlayerManager.equipped_weapon == "stick"
			and PlayerManager.owned_weapons == PackedStringArray(["stick"]))
	_check("story bag starts empty", PlayerManager.item_count(APPLE) == 0)
	_check("story HP is the story's", PlayerManager.player.max_hp == StoryState.BASE_HP,
			str(PlayerManager.player.max_hp))

	# --- play a little and save
	PlayerManager.bonfire_points = 5
	PlayerManager.INVENTORY_DATA.add_item(load(POTION))
	PlayerManager.set_player_position(STORY_POS)
	var cat: String = LookCatalog.categories()[0]
	var other_id: String = LookCatalog.ids(cat)[1]
	PlayerManager.set_look(cat, other_id)
	SaveManager.save_game()
	var data := _read_save()
	_check("horde scene_path untouched", data.get("scene_path") == HORDE_PATH, str(data.get("scene_path")))
	_check("horde player untouched", int(data.get("player", {}).get("max_hp", 0)) == 22)
	var items = data.get("items", [])
	_check("horde items untouched", items is Array and items.size() == 1
			and items[0].get("item") == APPLE and int(items[0].get("quantity", 0)) == 2, str(items))
	_check("horde coins untouched", int(data.get("bonfire", {}).get("points", -1)) == 42)
	_check("horde weapons untouched", data.get("bonfire", {}).get("weapon") == "axe")
	_check("look saved from the story", data.get("bonfire", {}).get("look", {}).get(cat) == other_id)
	var story: Dictionary = data.get("story", {})
	_check("story coins saved", int(story.get("coins", -1)) == 5, str(story.get("coins")))
	_check("story scene saved", story.get("scene_path") == StoryState.START_SCENE, str(story.get("scene_path")))
	_check("story position saved", Vector2(story.get("pos_x", 0), story.get("pos_y", 0)).distance_to(STORY_POS) < 1.0)

	# --- pause -> Load inside the story reloads the story save
	PlayerManager.bonfire_points = 9
	SaveManager.load_game()
	await _frames(2)
	_check("story reload loads", await _await_loaded(_in_story))
	_check("still in the story after Load", StorySession.active)
	_check("Load restores the saved story coins", PlayerManager.bonfire_points == 5, str(PlayerManager.bonfire_points))
	_check("Load restores the story position", PlayerManager.player.global_position.distance_to(STORY_POS) < 1.0,
			str(PlayerManager.player.global_position))

	# --- leave to the title
	LevelManager.load_new_level(TITLE, "", Vector2.ZERO)
	_check("title loads", await _await_loaded(_at_title))
	_check("session ends on leaving", not StorySession.active)
	_check("horde coins back", PlayerManager.bonfire_points == 42, str(PlayerManager.bonfire_points))
	_check("horde weapon back", PlayerManager.equipped_weapon == "axe")
	_check("horde bag back", PlayerManager.item_count(APPLE) == 2 and PlayerManager.item_count(POTION) == 0)
	_check("horde HP back", PlayerManager.player.max_hp == 22, str(PlayerManager.player.max_hp))
	_check("look kept after the story", PlayerManager.appearance.get(cat) == other_id)

	# --- a horde save keeps the story key
	SaveManager.current_save.erase("story")
	SaveManager.save_game()
	data = _read_save()
	_check("horde save keeps the story", int(data.get("story", {}).get("coins", -1)) == 5)
	_check("horde save keeps its own scene", data.get("scene_path") == HORDE_PATH, str(data.get("scene_path")))

	# --- continue the story
	StorySession.start_from_title()
	_check("continue loads", await _await_loaded(_in_story))
	_check("continue: coins", PlayerManager.bonfire_points == 5)
	_check("continue: bag", PlayerManager.item_count(POTION) == 1)
	_check("continue: position", PlayerManager.player.global_position.distance_to(STORY_POS) < 1.0,
			str(PlayerManager.player.global_position))

	LevelManager.load_new_level(TITLE, "", Vector2.ZERO)
	await _await_loaded(_at_title)

	# --- reset clears the story
	SettingsManager.reset_progress()
	_check("reset clears story state", StoryState.scene_path == "" and StoryState.coins == 0)
	_check("reset leaves no story in the save", not StoryState.is_started(SaveManager.read_saved_story()))

	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)
