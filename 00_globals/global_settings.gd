# global_settings.gd
# Global settings singleton for game configuration

# NOTE: no class_name — the autoload is already named SettingsManager.
extends Node

enum SpeechDifficulty {
	DIFFICULTY_EASY = 0,
	DIFFICULTY_NORMAL = 1,
	DIFFICULTY_HARD = 2
}

signal settings_changed

var music_volume: float = 0.8
var music_muted: bool = false
var sfx_volume: float = 0.8
var sfx_muted: bool = false
var fullscreen: bool = true
var stt_language: String = "en"
var touch_controls_forced: bool = false
var speech_difficulty: SpeechDifficulty = SpeechDifficulty.DIFFICULTY_NORMAL
var ui_scale: float = 1.0
var reduce_motion: bool = false
var color_blind_mode: bool = false
## Guided Training: finished once, and which one-time coach tips were shown.
var tutorial_completed: bool = false
var tutorial_tips_seen: Dictionary = {}
## Developer mode: typing answers (players have no keyboard). On with ?dev=1 in
## the web URL or five taps on the version badge; remembered in settings.cfg.
var dev_mode: bool = false
signal dev_mode_changed(on: bool)
## Title-screen decoration (TitleDecor): stickers, rare stickers found, the
## backdrop arena, the dim tint, and the hero shown in the player's last look.
## Kept here, not in the save, because the title shows before any save loads.
var decor_stickers: Array = []
var decor_unlocked: Array = []
var decor_backdrop: int = 0
var decor_tint: String = "dark"
var decor_show_hero: bool = false
var decor_hero_look: Dictionary = {}

const SETTINGS_PATH = "user://settings.cfg"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_settings()
	MobileSafeLayout.set_force_touch_ui(touch_controls_forced)
	if OS.has_feature("web"):
		var query = JavaScriptBridge.eval("window.location.search", true)
		var flag := dev_flag_from_query(str(query) if query != null else "")
		if flag != -1:
			dev_mode = flag == 1
			save_settings()
	_push_dev_mode()


## ?dev=1 (or bare ?dev) -> 1, ?dev=0/false/off/no -> 0, no dev parameter -> -1.
## The flag is saved, so an "off" spelling must never switch it on.
static func dev_flag_from_query(query: String) -> int:
	for pair in query.trim_prefix("?").split("&", false):
		var kv := pair.split("=")
		if kv[0] == "dev":
			var value := kv[1].to_lower() if kv.size() > 1 else ""
			return 0 if value in ["0", "false", "off", "no"] else 1
	return -1


func set_dev_mode(on: bool) -> void:
	dev_mode = on
	save_settings()
	_push_dev_mode()
	dev_mode_changed.emit(on)


func _push_dev_mode() -> void:
	var hud := get_node_or_null("/root/PlayerHud")
	if hud:
		hud.typed_test_input = dev_mode


func load_settings() -> void:
	var config = ConfigFile.new()
	var err = config.load(SETTINGS_PATH)
	if err != OK:
		print("[SettingsManager] No settings file found, using defaults")
		return
	
	music_volume = config.get_value("audio", "music_volume", 0.8)
	music_muted = config.get_value("audio", "music_muted", false)
	sfx_volume = config.get_value("audio", "sfx_volume", 0.8)
	sfx_muted = config.get_value("audio", "sfx_muted", false)
	fullscreen = config.get_value("video", "fullscreen", true)
	stt_language = config.get_value("speech", "stt_language", "en")
	touch_controls_forced = config.get_value("input", "touch_controls_forced", false)
	var saved_difficulty := clampi(int(config.get_value("speech", "speech_difficulty", 1)), 0, SpeechDifficulty.size() - 1)
	speech_difficulty = SpeechDifficulty.values()[saved_difficulty]
	ui_scale = config.get_value("accessibility", "ui_scale", 1.0)
	reduce_motion = config.get_value("accessibility", "reduce_motion", false)
	color_blind_mode = config.get_value("accessibility", "color_blind_mode", false)
	tutorial_completed = bool(config.get_value("tutorial", "completed", false))
	dev_mode = bool(config.get_value("dev", "enabled", false))
	var tips = config.get_value("tutorial", "tips_seen", {})
	tutorial_tips_seen = tips if tips is Dictionary else {}
	var unlocked = config.get_value("decor", "unlocked", [])
	decor_unlocked = []
	if unlocked is Array:
		for id in unlocked:
			if StickerCatalog.is_rare(str(id)) and not decor_unlocked.has(str(id)):
				decor_unlocked.append(str(id))
	decor_stickers = TitleDecor.sanitize_stickers(config.get_value("decor", "stickers", []))
	decor_backdrop = clampi(int(config.get_value("decor", "backdrop", 0)), 0, TitleDecor.BACKDROPS.size() - 1)
	var tint := str(config.get_value("decor", "tint", "dark"))
	decor_tint = tint if TitleDecor.TINTS.has(tint) else "dark"
	decor_show_hero = bool(config.get_value("decor", "show_hero", false))
	var hero_look = config.get_value("decor", "hero_look", {})
	decor_hero_look = LookCatalog.sanitize(hero_look) if hero_look is Dictionary and not hero_look.is_empty() else {}


func save_settings() -> void:
	var config = ConfigFile.new()
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "music_muted", music_muted)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("audio", "sfx_muted", sfx_muted)
	config.set_value("video", "fullscreen", fullscreen)
	config.set_value("speech", "stt_language", stt_language)
	config.set_value("input", "touch_controls_forced", touch_controls_forced)
	config.set_value("speech", "speech_difficulty", int(speech_difficulty))
	config.set_value("accessibility", "ui_scale", ui_scale)
	config.set_value("accessibility", "reduce_motion", reduce_motion)
	config.set_value("accessibility", "color_blind_mode", color_blind_mode)
	config.set_value("tutorial", "completed", tutorial_completed)
	config.set_value("tutorial", "tips_seen", tutorial_tips_seen)
	config.set_value("dev", "enabled", dev_mode)
	config.set_value("decor", "stickers", decor_stickers)
	config.set_value("decor", "unlocked", decor_unlocked)
	config.set_value("decor", "backdrop", decor_backdrop)
	config.set_value("decor", "tint", decor_tint)
	config.set_value("decor", "show_hero", decor_show_hero)
	config.set_value("decor", "hero_look", decor_hero_look)
	
	var err = config.save(SETTINGS_PATH)
	if err != OK:
		print("[SettingsManager] Failed to save settings: ", err)


func apply_settings() -> void:
	# Apply audio settings
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(music_volume))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), music_muted)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(sfx_volume))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), sfx_muted)
	
	# Apply video settings
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	
	# Apply STT language
	var stt = get_node_or_null("/root/STTManager")
	if stt and stt.has_method("set_language"):
		stt.set_language(stt_language)
	
	# Apply accessibility
	if has_node("/root/PlayerHud"):
		var hud = get_node("/root/PlayerHud")
		if hud.has_method("set_ui_scale"):
			hud.set_ui_scale(ui_scale)
		if hud.has_method("set_reduce_motion"):
			hud.set_reduce_motion(reduce_motion)


func set_music_volume(volume: float) -> void:
	music_volume = clampf(volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(music_volume))
	settings_changed.emit()


func set_music_muted(muted: bool) -> void:
	music_muted = muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), music_muted)
	settings_changed.emit()


func set_sfx_volume(volume: float) -> void:
	sfx_volume = clampf(volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(sfx_volume))
	settings_changed.emit()


func set_sfx_muted(muted: bool) -> void:
	sfx_muted = muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), sfx_muted)
	settings_changed.emit()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	settings_changed.emit()


func set_stt_language(lang: String) -> void:
	stt_language = lang
	var stt = get_node_or_null("/root/STTManager")
	if stt and stt.has_method("set_language"):
		stt.set_language(lang)
	settings_changed.emit()


## On = touch controls on any device; Auto = the device decides. Touch
## controls live in each level (group "touch_controls"), not at /root.
func set_touch_controls_forced(enabled: bool) -> void:
	touch_controls_forced = enabled
	MobileSafeLayout.set_force_touch_ui(enabled)
	for touch in get_tree().get_nodes_in_group("touch_controls"):
		if touch.has_method("apply_touch_ui_enabled"):
			touch.apply_touch_ui_enabled()
	save_settings()
	settings_changed.emit()


func set_speech_difficulty(diff: SpeechDifficulty) -> void:
	speech_difficulty = diff
	settings_changed.emit()


func get_speech_difficulty() -> SpeechDifficulty:
	return speech_difficulty


func set_ui_scale(scale: float) -> void:
	ui_scale = clampf(scale, 0.5, 2.0)
	if has_node("/root/PlayerHud"):
		var hud = get_node("/root/PlayerHud")
		if hud.has_method("set_ui_scale"):
			hud.set_ui_scale(ui_scale)
	settings_changed.emit()


func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled
	if has_node("/root/PlayerHud"):
		var hud = get_node("/root/PlayerHud")
		if hud.has_method("set_reduce_motion"):
			hud.set_reduce_motion(reduce_motion)
	settings_changed.emit()


func set_color_blind_mode(enabled: bool) -> void:
	color_blind_mode = enabled
	settings_changed.emit()


func reset_progress() -> void:
	# Reset all progression data
	var save = get_node_or_null("/root/SaveManager")
	if save and save.has_method("reset_save"):
		save.reset_save()
	
	var player_mgr = get_node_or_null("/root/PlayerManager")
	if player_mgr:
		player_mgr.bonfire_points = 0
		player_mgr.vitality_rank = 0
		player_mgr.might_rank = 0
		player_mgr.haste_rank = 0
		player_mgr.crit_rank = 0
		player_mgr.satchel_rank = 0
		player_mgr.owned_weapons = PackedStringArray([WeaponCatalog.STARTER])
		player_mgr.equipped_weapon = WeaponCatalog.STARTER
		player_mgr.weapon_changed.emit(WeaponCatalog.STARTER)
		player_mgr.appearance = LookCatalog.defaults()
		player_mgr.look_chosen = false
		player_mgr.saved_outfits = [{}, {}, {}]
		player_mgr.appearance_changed.emit()
		# Gems live in the inventory; left in place, the next
		# auto-save would write them straight back into the "reset" save.
		var inventory: InventoryData = player_mgr.INVENTORY_DATA
		for i in inventory.slots.size():
			inventory.slots[i] = null
		inventory.emit_changed()
		if player_mgr.has_method("apply_combat_modifiers"):
			player_mgr.apply_combat_modifiers()
	
	var word_tracker = get_node_or_null("/root/WordTracker")
	if word_tracker and word_tracker.has_method("clear_word_list"):
		word_tracker.clear_word_list()

	# ProgressTracker too — without this the journal/streak data survives a
	# "reset", which is exactly what the player asked to wipe.
	var tracker = get_node_or_null("/root/ProgressTracker")
	if tracker and tracker.has_method("load_from_save"):
		tracker.load_from_save({})
	
	# Training and its one-time tips count as progress too.
	tutorial_completed = false
	tutorial_tips_seen = {}
	# The title decoration and rare stickers found are progress too.
	decor_stickers = []
	decor_unlocked = []
	decor_backdrop = 0
	decor_tint = "dark"
	decor_show_hero = false
	decor_hero_look = {}
	save_settings()

	print("[SettingsManager] Progress reset")
	settings_changed.emit()