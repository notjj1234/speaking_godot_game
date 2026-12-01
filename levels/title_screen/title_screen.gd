# title_screen.gd

extends CanvasLayer

const ENDLESS_HORDE_PATH := "res://levels/endless_horde/endless_horde.tscn"
const SAVE_FILE_PATH := "user://save.sav"

@onready var tutorial_button: Button = $Control/CenterContainer/VBoxContainer/StartTutorial
@onready var game_button: Button = $Control/CenterContainer/VBoxContainer/StartGame
@onready var load_button: Button = $Control/CenterContainer/VBoxContainer/Load
@onready var journal_button: Button = $Control/CenterContainer/VBoxContainer/Journal
@onready var settings_button: Button = $Control/CenterContainer/VBoxContainer/Settings
@onready var exit_button: Button = $Control/CenterContainer/VBoxContainer/ExitGame
@onready var _settings_node: SettingsNode = null
@onready var load_confirm: Control = %LoadConfirm
@onready var exit_confirm: Control = %ExitConfirm
@onready var location_label: Label = %LocationLabel
@onready var hp_label: Label = %HpLabel
@onready var yes_button: Button = %YesButton
@onready var no_button: Button = %NoButton
@onready var exit_yes_button: Button = %ExitYesButton
@onready var exit_no_button: Button = %ExitNoButton

## Decorate (stickers on the title screen): built in code, between Journal
## and Settings. The decor layer draws the saved stickers under the menu.
var decorate_button: Button
## Story mode (docs/story_mode/PLAN.md): built in code, under Endless Horde.
var story_button: Button
var decor_layer: TitleDecorLayer
## The player's hero in the bottom-right corner; tap it to change the look.
var title_hero: TitleHero
var _backdrop_index := 0

var _navigating: bool = false
var _journal_was_open: bool = false
var _show_exit: bool = false
## UiInputRouter layer of whichever confirm card is open, else 0.
var _confirm_layer: int = 0


func _ready() -> void:
	var music = get_node_or_null("/root/MusicManager")
	if music:
		music.play_track(&"title")
	await SceneTransition.fade_in()

	# Web has no app process to quit; hide Exit on browser builds.
	_show_exit = not OS.has_feature("web")
	if exit_button:
		exit_button.visible = _show_exit
	if exit_confirm:
		exit_confirm.visible = false

	# Base-layer buttons. UiInputRouter dispatches the pointer; `pressed` is keyboard.
	UiInputRouter.bind_button(tutorial_button, _on_tutorial_pressed)
	UiInputRouter.bind_button(game_button, _on_game_pressed)
	_add_story_button()
	UiInputRouter.bind_button(load_button, _on_load_pressed)
	UiInputRouter.bind_button(journal_button, _on_journal_pressed)
	_add_decorate_button()
	_offer_home_screen()
	get_viewport().size_changed.connect(_offer_home_screen)
	if settings_button:
		UiInputRouter.bind_button(settings_button, _on_settings_pressed)
	if _show_exit and exit_button:
		UiInputRouter.bind_button(exit_button, _on_exit_pressed)

	if exit_yes_button and exit_no_button:
		exit_yes_button.focus_neighbor_right = exit_yes_button.get_path_to(exit_no_button)
		exit_yes_button.focus_next = exit_yes_button.get_path_to(exit_no_button)
		exit_yes_button.focus_neighbor_left = exit_yes_button.get_path_to(exit_no_button)
		exit_yes_button.focus_previous = exit_yes_button.get_path_to(exit_no_button)
		exit_no_button.focus_neighbor_left = exit_no_button.get_path_to(exit_yes_button)
		exit_no_button.focus_previous = exit_no_button.get_path_to(exit_yes_button)
		exit_no_button.focus_neighbor_right = exit_no_button.get_path_to(exit_yes_button)
		exit_no_button.focus_next = exit_no_button.get_path_to(exit_yes_button)

	yes_button.focus_neighbor_right = yes_button.get_path_to(no_button)
	yes_button.focus_next = yes_button.get_path_to(no_button)
	yes_button.focus_neighbor_left = yes_button.get_path_to(no_button)
	yes_button.focus_previous = yes_button.get_path_to(no_button)
	no_button.focus_neighbor_left = no_button.get_path_to(yes_button)
	no_button.focus_previous = no_button.get_path_to(yes_button)
	no_button.focus_neighbor_right = no_button.get_path_to(yes_button)
	no_button.focus_next = no_button.get_path_to(yes_button)

	_add_title_arena()
	_add_decor_layer()
	_add_title_hero()
	_refresh_load_button()
	tutorial_button.grab_focus()

	load_confirm.visible = false

	_hide_gameplay_ui()


## A save without a scene_path (what Reset progress writes) cannot be loaded,
## so it must not enable Load. Disabled state must be known before building
## the arrow-key focus ring.
func _refresh_load_button() -> void:
	var has_save := not _read_save_scene_path().is_empty()
	load_button.disabled = not has_save
	# Nothing to load: hide it instead of a greyed-out button with no reason.
	load_button.visible = has_save
	_setup_menu_focus_neighbors()


## The real first arena behind the menu (dimmed), scaled to cover the view,
## instead of a stretched tile sheet.
const TITLE_ARENA := preload("res://levels/endless_horde/arenas/arena_01.tscn")
const ARENA_SIZE := Vector2(640, 480)
var _title_arena: Node2D


func _add_title_arena() -> void:
	_backdrop_index = clampi(SettingsManager.decor_backdrop, 0, TitleDecor.BACKDROPS.size() - 1)
	_title_arena = (load(TitleDecor.BACKDROPS[_backdrop_index]) as PackedScene).instantiate() as Node2D
	_title_arena.name = "TitleArena"
	_title_arena.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_title_arena)
	move_child(_title_arena, 0)
	for hide_name in ["Control/Background", "Control/Backdrop"]:
		var n := get_node_or_null(hide_name) as CanvasItem
		if n:
			n.visible = false
	_fit_title_arena()
	get_viewport().size_changed.connect(_fit_title_arena)


## Once ever, in a Safari tab on an iPhone/iPad held sideways: how to get the
## game full screen (CoachTips.HOME_SCREEN). Settings -> Reset shows it again.
func _offer_home_screen() -> void:
	if not OS.has_feature("web") or not MobileSafeLayout.wants_touch_ui():
		return
	if MobileSafeLayout.is_portrait(get_viewport()) or not in_ios_browser_tab():
		return
	CoachTips.show_once(self, "home_screen", CoachTips.HOME_SCREEN)


## iOS/iPadOS, in Safari rather than opened from a Home Screen icon.
static func in_ios_browser_tab() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval(
		"""
		(function(){
			var ua = navigator.userAgent || '';
			var ios = /iPhone|iPad|iPod/.test(ua) || (/Macintosh/.test(ua) && (navigator.maxTouchPoints || 0) > 1);
			var app = navigator.standalone === true;
			try {
				app = app || window.matchMedia('(display-mode: fullscreen), (display-mode: standalone)').matches;
			} catch (e) {}
			return ios && !app;
		})()
		""",
		true
	))


## Portrait phones: bigger buttons and text (a small menu floated in the
## middle of a tall screen).
func apply_menu_size(portrait: bool) -> void:
	# With the Story button the menu has 8 rows: 6 px portrait gaps (10 px
	# landscape; was 16) keep it no taller than before, clear of the title hero.
	var size := Vector2(280, 56) if portrait else Vector2(240, 48)
	var font := 20 if portrait else 16
	if tutorial_button and tutorial_button.get_parent() is BoxContainer:
		tutorial_button.get_parent().add_theme_constant_override("separation", 6 if portrait else 10)
	for btn in [tutorial_button, game_button, story_button, load_button, journal_button, decorate_button, settings_button, exit_button]:
		if btn:
			btn.custom_minimum_size = size
			btn.add_theme_font_size_override("font_size", font)


func _fit_title_arena() -> void:
	var view_now := get_viewport().get_visible_rect().size
	apply_menu_size(view_now.y > view_now.x)
	if _title_arena == null:
		return
	var view := get_viewport().get_visible_rect().size
	var k := maxf(view.x / ARENA_SIZE.x, view.y / ARENA_SIZE.y)
	_title_arena.scale = Vector2(k, k)
	_title_arena.position = view * 0.5 - ARENA_SIZE * 0.5 * k


func _setup_menu_focus_neighbors() -> void:
	# Explicit vertical ring so Settings (and Exit when native) are never skipped.
	# Older code wired Journal → Tutorial and left Settings unreachable by arrows.
	var chain: Array[Control] = []
	for btn in [tutorial_button, game_button, story_button, load_button, journal_button, decorate_button, settings_button]:
		if btn == null:
			continue
		# Disabled buttons cannot take focus — link around them.
		if btn is BaseButton and (btn as BaseButton).disabled:
			btn.focus_mode = Control.FOCUS_NONE
			continue
		chain.append(btn)
	if _show_exit and exit_button != null and exit_button.visible:
		chain.append(exit_button)
	elif exit_button != null:
		exit_button.focus_mode = Control.FOCUS_NONE
		exit_button.focus_neighbor_top = NodePath()
		exit_button.focus_neighbor_bottom = NodePath()
		exit_button.focus_next = NodePath()
		exit_button.focus_previous = NodePath()

	var n := chain.size()
	if n == 0:
		return
	var names: PackedStringArray = []
	for i in n:
		var cur := chain[i]
		var prev := chain[(i - 1 + n) % n]
		var next := chain[(i + 1) % n]
		cur.focus_mode = Control.FOCUS_ALL
		cur.focus_neighbor_top = cur.get_path_to(prev)
		cur.focus_previous = cur.get_path_to(prev)
		cur.focus_neighbor_bottom = cur.get_path_to(next)
		cur.focus_next = cur.get_path_to(next)
		# Pin left/right to self so spatial search does not jump off the column.
		cur.focus_neighbor_left = cur.get_path_to(cur)
		cur.focus_neighbor_right = cur.get_path_to(cur)
		names.append(String(cur.name))
	print("✅ TitleScreen focus chain: ", ", ".join(names))


func _process(_delta: float) -> void:
	_sync_journal_overlay()


## Escape closes the open confirm card. The journal handles its own Escape.
func _unhandled_input(event: InputEvent) -> void:
	if _is_journal_open():
		return
	if not event.is_action_pressed("ui_cancel") and not event.is_action_pressed("pause"):
		return
	if exit_confirm != null and exit_confirm.visible:
		_on_exit_no_pressed()
		get_viewport().set_input_as_handled()
		return
	if load_confirm.visible:
		_on_load_no_pressed()
		get_viewport().set_input_as_handled()


func _any_confirm_open() -> bool:
	return (load_confirm != null and load_confirm.visible) \
			or (exit_confirm != null and exit_confirm.visible)


func _is_journal_open() -> bool:
	var tracker := get_node_or_null("/root/ProgressTracker")
	return tracker != null and tracker.has_method("is_journal_open") and bool(tracker.is_journal_open())


func _sync_journal_overlay() -> void:
	var journal_open := _is_journal_open()
	if _journal_was_open and not journal_open:
		if not _navigating and not _any_confirm_open() and tutorial_button:
			tutorial_button.grab_focus()
	_journal_was_open = journal_open


func _on_tutorial_pressed() -> void:
	if _navigating or _any_confirm_open() or _is_journal_open():
		return
	_navigating = true
	print("✅ Starting Guided Training...")
	_prime_web_mic()
	_restore_game_ui()
	PlayerManager.player_spawned = false
	LevelManager.load_new_level(TrainingState.TRAINING_PATH, "", Vector2.ZERO)


func _on_game_pressed() -> void:
	if _navigating or _any_confirm_open() or _is_journal_open():
		return
	_navigating = true
	_prime_web_mic()
	_restore_game_ui()
	PlayerManager.player_spawned = false
	# A brand-new player starts with Guided Training (skippable from pause).
	if not TrainingState.is_completed():
		print("✅ First Main Game: starting Guided Training")
		LevelManager.load_new_level(TrainingState.TRAINING_PATH, "", Vector2.ZERO)
		return
	print("✅ Starting Endless Horde...")
	LevelManager.load_new_level(ENDLESS_HORDE_PATH, "", Vector2.ZERO)


## Story mode: continues the saved story, or starts a new one in Dunmire.
## Its progress is separate from the horde's (StorySession).
func _on_story_pressed() -> void:
	if _navigating or _any_confirm_open() or _is_journal_open():
		return
	_navigating = true
	_prime_web_mic()
	_restore_game_ui()
	StorySession.start_from_title()


func _add_story_button() -> void:
	story_button = game_button.duplicate(0) as Button
	story_button.name = "StartStory"
	story_button.text = "Continue Story" if StoryState.is_started(SaveManager.read_saved_story()) else "Story"
	var box := game_button.get_parent()
	box.add_child(story_button)
	box.move_child(story_button, game_button.get_index() + 1)
	UiInputRouter.bind_button(story_button, _on_story_pressed)


func _on_load_pressed() -> void:
	if load_button.disabled or _navigating or _any_confirm_open() or _is_journal_open():
		return
	if not SaveManager.has_save():
		return
	var data := _read_save_dict()
	var scene_path := str(data.get("scene_path", "")).strip_edges()
	if scene_path.is_empty():
		print("❌ Load: save has empty scene_path")
		return
	_show_load_confirm(data)


func _on_load_yes_pressed() -> void:
	if _navigating or not load_confirm.visible:
		return
	if not SaveManager.has_save():
		_close_load_confirm()
		return
	var scene_path := _read_save_scene_path()
	if scene_path.is_empty() or not SaveManager.can_load():
		# Unusable save: load_game() would never start, and the menu would stay
		# locked waiting for the level load.
		print("❌ Load: save cannot be loaded")
		_close_load_confirm()
		return
	_navigating = true
	_hide_confirm(load_confirm)
	print("✅ Loading saved game...")
	_prime_web_mic()
	_restore_game_ui()
	# Do not touch player_spawned — mirrors pause-menu Load so PlayerSpawn
	# does not overwrite the restored save position.
	SaveManager.load_game()
	await LevelManager.level_load_started


func _on_load_no_pressed() -> void:
	if _navigating or not load_confirm.visible:
		return
	_close_load_confirm()


func _show_load_confirm(data: Dictionary) -> void:
	location_label.text = _format_location_line(data)
	hp_label.text = _format_hp_line(data)
	_show_confirm(load_confirm, &"title_load_confirm", yes_button, _on_load_yes_pressed,
			no_button, _on_load_no_pressed)
	yes_button.grab_focus()


func _close_load_confirm() -> void:
	_hide_confirm(load_confirm)
	load_button.grab_focus()
	print("✅ Load confirm closed")


## A confirm card is a modal layer: the menu under it stops receiving presses.
func _show_confirm(card: Control, layer_name: StringName, yes: Button, on_yes: Callable,
		no: Button, on_no: Callable) -> void:
	card.visible = true
	_confirm_layer = UiInputRouter.push_layer(layer_name, self)
	UiInputRouter.bind_button(yes, on_yes, _confirm_layer)
	UiInputRouter.bind_button(no, on_no, _confirm_layer)


func _hide_confirm(card: Control) -> void:
	card.visible = false
	UiInputRouter.pop_layer(_confirm_layer)
	_confirm_layer = 0


func _format_location_line(data: Dictionary) -> String:
	var scene_path := str(data.get("scene_path", "")).strip_edges()
	var place := _friendly_place_name(scene_path)
	var stage := _stage_from_save(data)
	if stage > 0:
		return "%s  —  Stage %d" % [place, stage]
	return place


func _format_hp_line(data: Dictionary) -> String:
	var player = data.get("player", {})
	if not (player is Dictionary):
		return "HP  ?  /  ?"
	var hp := int(player.get("hp", 0))
	var max_hp := int(player.get("max_hp", 0))
	return "HP  %d  /  %d" % [hp, max_hp]


func _friendly_place_name(scene_path: String) -> String:
	var path := scene_path.to_lower()
	if "endless_horde" in path:
		return "Endless Horde"
	if "training" in path:
		return "Training"
	if "playground" in path:
		return "Tutorial"
	if scene_path.is_empty():
		return "Unknown lands"
	var file := scene_path.get_file().get_basename().replace("_", " ")
	if file.is_empty():
		return "Unknown lands"
	return file.capitalize()


func _stage_from_save(data: Dictionary) -> int:
	var progress = data.get("progress", {})
	if not (progress is Dictionary):
		return 0
	var horde_run = progress.get("horde_run", {})
	if horde_run is Dictionary:
		var resume := int(horde_run.get("resume_stage", 0))
		if resume > 0:
			return resume
	var lifetime = progress.get("lifetime", {})
	if lifetime is Dictionary:
		return int(lifetime.get("best_stage", 0))
	return 0


func _read_save_scene_path() -> String:
	return str(_read_save_dict().get("scene_path", "")).strip_edges()


func _read_save_dict() -> Dictionary:
	# Peek only — does not restore HP/inventory. SaveManager.load_game() loads.
	var file := FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	var err := json.parse(file.get_line())
	if err != OK:
		return {}
	var data = json.get_data()
	if not (data is Dictionary):
		return {}
	return data


func _on_journal_pressed() -> void:
	if _navigating or _any_confirm_open() or _is_journal_open():
		return
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker == null or not tracker.has_method("show_journal"):
		return
	tracker.show_journal()
	_journal_was_open = _is_journal_open()


func _on_decorate_pressed() -> void:
	if _navigating or _any_confirm_open() or _is_journal_open():
		return
	if get_tree().get_first_node_in_group("decorate_screen"):
		return
	DecorateScreen.open(self)


# --- title decoration -------------------------------------------------------

func _add_decorate_button() -> void:
	decorate_button = journal_button.duplicate() as Button
	decorate_button.name = "Decorate"
	decorate_button.text = "Decorate"
	var box := journal_button.get_parent()
	box.add_child(decorate_button)
	box.move_child(decorate_button, journal_button.get_index() + 1)
	UiInputRouter.bind_button(decorate_button, _on_decorate_pressed)


func _add_decor_layer() -> void:
	var dim := get_node_or_null("Control/Dim") as ColorRect
	decor_layer = TitleDecorLayer.new()
	$Control.add_child(decor_layer)
	if dim:
		$Control.move_child(decor_layer, dim.get_index() + 1)
	set_tint(SettingsManager.decor_tint)
	decor_layer.show_stickers(TitleDecor.sanitize_stickers(SettingsManager.decor_stickers))


## The hero (in the saved look) in the bottom-right corner, above the
## stickers; a tap opens the look editor.
func _add_title_hero() -> void:
	PlayerManager.restore_look_for_title()
	title_hero = TitleHero.new()
	$Control.add_child(title_hero)
	$Control.move_child(title_hero, decor_layer.get_index() + 1)
	UiInputRouter.bind_button(title_hero, _on_hero_pressed)


func _on_hero_pressed() -> void:
	if _navigating or _any_confirm_open() or _is_journal_open() or not menu_visible():
		return
	if get_tree().get_first_node_in_group("look_screen"):
		return
	print("✅ Title: editing the hero")
	title_hero.visible = false
	var screen := LookScreen.open(self, false)
	screen.on_title = true
	screen.closed.connect(func() -> void:
		if is_instance_valid(title_hero):
			title_hero.visible = menu_visible()
			title_hero.refresh())


func show_menu(on: bool) -> void:
	var menu := get_node_or_null("Control/CenterContainer") as CanvasItem
	if menu:
		menu.visible = on
	if title_hero:
		title_hero.visible = on
	if on and tutorial_button:
		tutorial_button.grab_focus()


func menu_visible() -> bool:
	var menu := get_node_or_null("Control/CenterContainer") as CanvasItem
	return menu != null and menu.visible


func backdrop_index() -> int:
	return _backdrop_index


func set_backdrop(i: int) -> void:
	i = clampi(i, 0, TitleDecor.BACKDROPS.size() - 1)
	if _title_arena and is_instance_valid(_title_arena):
		_title_arena.queue_free()
	_backdrop_index = i
	_title_arena = (load(TitleDecor.BACKDROPS[i]) as PackedScene).instantiate() as Node2D
	_title_arena.name = "TitleArena"
	_title_arena.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_title_arena)
	move_child(_title_arena, 0)
	_fit_title_arena()


func set_tint(key: String) -> void:
	var dim := get_node_or_null("Control/Dim") as ColorRect
	if dim:
		dim.color = TitleDecor.tint_color(key)


func _on_settings_pressed() -> void:
	if _navigating or _any_confirm_open() or _is_journal_open():
		return
	if _settings_node == null:
		var packed := load("res://gui/settings/settings.tscn") as PackedScene
		if packed == null:
			print("❌ TitleScreen: settings scene missing")
			return
		_settings_node = packed.instantiate() as SettingsNode
		if _settings_node == null:
			print("❌ TitleScreen: settings scene root is not a SettingsNode")
			return
		add_child(_settings_node)
		# Settings can reset progress, which changes whether Load is possible.
		_settings_node.closed.connect(_refresh_load_button)
	_settings_node.show_settings()


func _on_exit_pressed() -> void:
	if not _show_exit or _navigating or _any_confirm_open() or _is_journal_open():
		return
	_show_exit_confirm()


func _show_exit_confirm() -> void:
	if exit_confirm == null:
		return
	_show_confirm(exit_confirm, &"title_exit_confirm", exit_yes_button, _on_exit_yes_pressed,
			exit_no_button, _on_exit_no_pressed)
	exit_yes_button.grab_focus()
	print("✅ Exit confirm opened")


func _on_exit_yes_pressed() -> void:
	if not _show_exit or _navigating:
		return
	if exit_confirm == null or not exit_confirm.visible:
		return
	print("✅ Exiting game...")
	get_tree().quit()


func _on_exit_no_pressed() -> void:
	if _navigating or exit_confirm == null or not exit_confirm.visible:
		return
	_close_exit_confirm()


func _close_exit_confirm() -> void:
	_hide_confirm(exit_confirm)
	if exit_button and _show_exit:
		exit_button.grab_focus()
	elif tutorial_button:
		tutorial_button.grab_focus()
	print("✅ Exit confirm closed")


func _prime_web_mic() -> void:
	if not OS.has_feature("web"):
		return
	var stt = get_node_or_null("/root/STTManager")
	if stt and stt.has_method("prime_web_permission"):
		stt.prime_web_permission()


func _set_player_camera_enabled(enabled: bool) -> void:
	var player = PlayerManager.player
	if player == null:
		return
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera:
		camera.enabled = enabled


func _hide_gameplay_ui() -> void:
	if has_node("/root/PlayerHud"):
		var hud = get_node("/root/PlayerHud")
		hud.visible = false
		hud.set_process(false)
		hud.set_physics_process(false)

	PlayerManager.set_process(false)
	PlayerManager.set_physics_process(false)
	if PlayerManager.player:
		PlayerManager.player.visible = false
		PlayerManager.player.set_process(false)
		PlayerManager.player.set_physics_process(false)

	_set_player_camera_enabled(false)


func _restore_game_ui() -> void:
	if has_node("/root/PlayerHud"):
		var hud = get_node("/root/PlayerHud")
		hud.visible = true
		hud.set_process(true)
		hud.set_physics_process(true)

	PlayerManager.set_process(true)
	PlayerManager.set_physics_process(true)
	if PlayerManager.player:
		PlayerManager.player.visible = true
		PlayerManager.player.set_process(true)
		PlayerManager.player.set_physics_process(true)

	_set_player_camera_enabled(true)
