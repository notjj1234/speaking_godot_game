extends Node2D
## Decorate the title screen: a sticker catalog (rare ones from chests and
## bosses), placed / moved / sized / flipped with taps and drags, saved in
## settings.cfg [decor] and cleared by Settings -> Reset.
##   Godot --headless --path <copy> res://tools/tests/test_title_decor.tscn

const TITLE := "res://levels/title_screen/title_screen.tscn"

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
	get_tree().current_scene = null
	_test_catalog()
	_test_storage()
	_test_hero_look_copy()
	await _test_decorate()
	await _test_title_shows_decor()
	await _test_title_hero()
	_test_reset()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _first_rare() -> String:
	for id in StickerCatalog.ids():
		if StickerCatalog.is_rare(id):
			return id
	return ""


func _first_free() -> String:
	for id in StickerCatalog.ids():
		if not StickerCatalog.is_rare(id):
			return id
	return ""


func _test_catalog() -> void:
	var ids := StickerCatalog.ids()
	var free := 0
	var rare := 0
	var unique := {}
	var ascii := true
	var loads := true
	for id in ids:
		unique[id] = true
		if StickerCatalog.is_rare(id):
			rare += 1
		else:
			free += 1
		for ch in StickerCatalog.display_name(id):
			ascii = ascii and ch.unicode_at(0) < 128
		loads = loads and StickerCatalog.texture(id) != null
	_check("catalog: 40+ free stickers", free >= 40, str(free))
	_check("catalog: 12+ rare stickers", rare >= 12, str(rare))
	_check("catalog: ids are unique", unique.size() == ids.size())
	_check("catalog: names are ASCII", ascii)
	_check("catalog: every texture loads", loads)
	SettingsManager.decor_unlocked = []
	var r := _first_rare()
	_check("catalog: rare starts locked", not StickerCatalog.is_unlocked(r))
	_check("catalog: free is always unlocked", StickerCatalog.is_unlocked(_first_free()))
	_check("catalog: unlocking names the sticker", StickerCatalog.unlock(r) == StickerCatalog.display_name(r))
	_check("catalog: unlocked now", StickerCatalog.is_unlocked(r))
	_check("catalog: unlocking twice is quiet", StickerCatalog.unlock(r) == "")
	_check("catalog: free stickers can't be 'unlocked'", StickerCatalog.unlock(_first_free()) == "")
	_check("catalog: unknown ids are refused", StickerCatalog.unlock("banana") == "")
	var pick := StickerCatalog.random_locked()
	_check("catalog: random_locked gives a locked rare", pick != "" and StickerCatalog.is_rare(pick) and not StickerCatalog.is_unlocked(pick))
	for id in ids:
		if StickerCatalog.is_rare(id):
			StickerCatalog.unlock(id)
	_check("catalog: nothing left to find", StickerCatalog.random_locked() == "")
	SettingsManager.decor_unlocked = []


func _test_storage() -> void:
	var free := _first_free()
	var r := _first_rare()
	var dirty := [
		{"id": free, "x": 0.25, "y": 0.5, "s": 2, "f": true},
		{"id": free, "x": 5.0, "y": -1.0, "s": 99, "f": false},
		{"id": "banana", "x": 0.5, "y": 0.5, "s": 1, "f": false},
		{"id": r, "x": 0.5, "y": 0.5, "s": 1, "f": false},
		"junk",
	]
	var clean := TitleDecor.sanitize_stickers(dirty)
	_check("storage: good stickers kept", clean.size() == 2, str(clean))
	if clean.size() == 2:
		_check("storage: positions clamped to the screen", clean[1]["x"] == 1.0 and clean[1]["y"] == 0.0)
		_check("storage: scale clamped 1-4", clean[1]["s"] == TitleDecor.MAX_SCALE)
		_check("storage: flip kept", clean[0]["f"] == true)
	var many := []
	for i in 100:
		many.append({"id": free, "x": 0.5, "y": 0.5, "s": 1, "f": false})
	_check("storage: capped", TitleDecor.sanitize_stickers(many).size() == TitleDecor.MAX_STICKERS)
	SettingsManager.decor_stickers = clean
	SettingsManager.decor_backdrop = 2
	SettingsManager.decor_tint = "rose"
	SettingsManager.decor_unlocked = [r]
	SettingsManager.save_settings()
	SettingsManager.decor_stickers = []
	SettingsManager.decor_backdrop = 0
	SettingsManager.decor_tint = "dark"
	SettingsManager.decor_unlocked = []
	SettingsManager.load_settings()
	_check("storage: stickers come back", SettingsManager.decor_stickers.size() == 2
		and is_equal_approx(float(SettingsManager.decor_stickers[0]["x"]), 0.25))
	_check("storage: backdrop and tint come back", SettingsManager.decor_backdrop == 2 and SettingsManager.decor_tint == "rose")
	_check("storage: unlocked stickers come back", Array(SettingsManager.decor_unlocked).has(r))
	SettingsManager.decor_stickers = []
	SettingsManager.decor_backdrop = 0
	SettingsManager.decor_tint = "dark"
	SettingsManager.decor_unlocked = []
	SettingsManager.save_settings()


func _test_hero_look_copy() -> void:
	PlayerManager.appearance = LookCatalog.defaults()
	PlayerManager.appearance["hair"] = "blue"
	PlayerManager.commit_look(false)
	_check("hero: the title remembers your look", SettingsManager.decor_hero_look.get("hair", "") == "blue")
	PlayerManager.appearance = LookCatalog.defaults()
	PlayerManager.look_chosen = true


func _go_title() -> Node:
	LevelManager.load_new_level(TITLE, "", Vector2.ZERO)
	var timer := get_tree().create_timer(8.0, true, false, true)
	while timer.time_left > 0.0:
		var s := get_tree().current_scene
		if s and s.name == "TitleScreen" and not LevelManager.is_loading:
			break
		await get_tree().process_frame
	await _frames(5)
	return get_tree().current_scene


func _test_decorate() -> void:
	var title := await _go_title()
	_check("title: loaded", title != null and title.name == "TitleScreen")
	if title == null:
		return
	_check("title: has a Decorate button", title.decorate_button != null and title.decorate_button.visible)
	var layer: TitleDecorLayer = title.decor_layer
	_check("title: has a decor layer", layer != null)
	title._on_decorate_pressed()
	await _frames(3)
	var screen := get_tree().get_first_node_in_group("decorate_screen") as DecorateScreen
	_check("decorate: opens", screen != null)
	if screen == null:
		return
	_check("decorate: the menu steps aside", not title.menu_visible())
	_check("decorate: owns the input", UiInputRouter.active_layer_name() == &"decorate")
	_check("decorate: tray shows stickers", screen.tray_buttons().size() > 0)
	_check("decorate: tray pages reach every sticker", screen.tray_page_count() * DecorateScreen.TRAY_PAGE >= StickerCatalog.ids().size())
	_check("decorate: the editor fits on screen", screen.fits_view())
	var view := get_viewport().get_visible_rect().size
	var free := _first_free()
	_check("decorate: a locked rare can't be picked", not screen.arm(_first_rare()))
	_check("decorate: a free sticker can", screen.arm(free))
	var at := view * Vector2(0.3, 0.3)
	screen.stage_press(at)
	screen.stage_release(at)
	await _frames()
	var st := screen.stickers()
	_check("decorate: tap places it", st.size() == 1 and st[0]["id"] == free)
	if st.size() == 1:
		_check("decorate: at the tapped spot", absf(st[0]["x"] - 0.3) < 0.02 and absf(st[0]["y"] - 0.3) < 0.02, str(st[0]))
		_check("decorate: the new sticker is selected", screen.selected() == 0)
		_check("decorate: drawn on the title", layer.item_count() == 1)
	# Drag it.
	screen.stage_press(at)
	screen.stage_drag(view * Vector2(0.6, 0.5))
	screen.stage_release(view * Vector2(0.6, 0.5))
	await _frames()
	st = screen.stickers()
	_check("decorate: drag moves it", st.size() == 1 and absf(st[0]["x"] - 0.6) < 0.02 and absf(st[0]["y"] - 0.5) < 0.02,
		str(st))
	var s0: int = st[0]["s"]
	screen.press_tool("bigger")
	_check("decorate: bigger", screen.stickers()[0]["s"] == mini(s0 + 1, TitleDecor.MAX_SCALE))
	screen.press_tool("smaller")
	screen.press_tool("smaller")
	_check("decorate: smaller", screen.stickers()[0]["s"] == maxi(s0 - 1, 1))
	screen.press_tool("flip")
	_check("decorate: flip", screen.stickers()[0]["f"] == true)
	# A real touch through the input system.
	screen.arm(free)
	var ev := InputEventScreenTouch.new()
	ev.pressed = true
	ev.position = view * Vector2(0.8, 0.25)
	Input.parse_input_event(ev)
	var up := InputEventScreenTouch.new()
	up.pressed = false
	up.position = ev.position
	Input.parse_input_event(up)
	await _frames(3)
	_check("decorate: a real tap places a sticker", screen.stickers().size() == 2, str(screen.stickers().size()))
	screen.press_tool("front")
	screen.press_tool("delete")
	_check("decorate: delete", screen.stickers().size() == 1)
	screen.press_tool("hero")
	await _frames()
	_check("decorate: the hero can join", layer.has_hero())
	screen.press_tool("backdrop")
	_check("decorate: backdrop changes", screen.backdrop() == 1)
	screen.press_tool("tint")
	_check("decorate: tint changes", screen.tint() != "dark")
	var count := screen.stickers().size()
	screen.press_tool("clear")
	_check("decorate: clear asks first", screen.stickers().size() == count and count > 0)
	screen.press_tool("clear")
	_check("decorate: clear empties", screen.stickers().is_empty())
	screen.press_tool("hero")
	screen.arm(free)
	screen.stage_press(view * 0.5)
	screen.stage_release(view * 0.5)
	screen.press_done()
	await _frames(3)
	_check("decorate: done closes", get_tree().get_first_node_in_group("decorate_screen") == null)
	_check("decorate: the menu comes back", title.menu_visible())
	_check("decorate: saved", SettingsManager.decor_stickers.size() == 2 and SettingsManager.decor_show_hero
		and SettingsManager.decor_backdrop == 1)


func _test_title_shows_decor() -> void:
	var title := await _go_title()
	var layer: TitleDecorLayer = title.decor_layer
	_check("title: saved stickers show", layer.item_count() == 2)
	_check("title: the hero shows", layer.has_hero())
	_check("title: the saved backdrop shows", title.backdrop_index() == 1)


func _tap(pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.pressed = true
	ev.position = pos
	Input.parse_input_event(ev)
	var up := InputEventScreenTouch.new()
	up.pressed = false
	up.position = pos
	Input.parse_input_event(up)
	await _frames(3)


func _hero_layout_ok(title: Node, label: String) -> void:
	var hero: TitleHero = title.title_hero
	var view := get_viewport().get_visible_rect()
	var r := hero.get_global_rect()
	_check("title hero (%s): on screen" % label, view.encloses(r), "%s in %s" % [r, view])
	_check("title hero (%s): in the bottom-right" % label, r.get_center().x > view.size.x * 0.6
		and r.get_center().y > view.size.y * 0.6, str(r))
	var clear := true
	for b in [title.tutorial_button, title.game_button, title.load_button, title.journal_button,
			title.decorate_button, title.settings_button, title.exit_button]:
		if b and b.is_visible_in_tree() and b.get_global_rect().intersects(r):
			clear = false
	_check("title hero (%s): clear of the menu" % label, clear)


## The player's hero stands in the bottom-right of the title, doing little
## things; tapping it opens the look editor (Girl / Boy too) and saves the
## look into settings and, when there is one, the save (nothing else changes).
func _test_title_hero() -> void:
	var save_path := "user://save.sav"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	PlayerManager.appearance = LookCatalog.defaults()
	var title := await _go_title()
	var hero: TitleHero = title.get("title_hero")
	_check("title hero: there is one", hero != null and hero.is_visible_in_tree())
	if hero == null:
		return
	_hero_layout_ok(title, "landscape")
	get_window().size = Vector2i(480, 900)
	await _frames(6)
	_hero_layout_ok(title, "portrait")
	get_window().size = Vector2i(640, 480)
	await _frames(6)
	# The routine: valid frames, and walks never jump.
	var ok := true
	var prev := -1
	for i in TitleHero.routine_length():
		var beat: Dictionary = TitleHero.beat(i)
		var f: int = beat["frame"]
		if f < 0 or f > 32:
			ok = false
		if beat.get("walk", false) and prev >= 0 and absi(f - prev) > 1 and absi(f - prev) != 0:
			ok = false
		prev = f if beat.get("walk", false) else -1
	_check("title hero: the routine is valid and smooth", ok)
	_check("title hero: it does more than stand", TitleHero.routine_length() >= 12)
	# Tap it: the look editor opens, on the title.
	await _tap(hero.get_global_rect().get_center())
	var screen := get_tree().get_first_node_in_group("look_screen") as LookScreen
	_check("title hero: a tap opens the look editor", screen != null)
	if screen == null:
		return
	_check("title hero: the editor knows it is on the title", screen.on_title)
	_check("title hero: Girl / Boy is there", screen.hero_switch_button() != null)
	screen.open_hero_type()
	await _frames()
	screen.hero_type_buttons()["girl"].pressed.emit()
	await _frames()
	screen.press_done()
	await _frames(3)
	_check("title hero: done with no save writes no save", not FileAccess.file_exists(save_path))
	_check("title hero: the title remembers her", SettingsManager.decor_hero_look.get("body", "") == "girl")
	_check("title hero: Training won't ask again", PlayerManager.look_chosen)
	var mat := hero.body_material()
	_check("title hero: shows the girl", mat != null
		and mat.get_shader_parameter("parts") == LookCatalog.get_option("style", "long").parts_girl)
	# With a save: only the look changes in it.
	var seeded := {"scene_path": "res://levels/endless_horde/endless_horde.tscn",
		"player": {"hp": 3, "max_hp": 7, "pos_x": 12, "pos_y": 34}, "items": [{"item": "x", "quantity": 2}],
		"persistence": ["a"], "quests": [], "progress": {"best_stage": 9},
		"bonfire": {"points": 42, "might": 2, "look": LookCatalog.defaults(), "look_chosen": true, "outfits": [{}, {}, {}]}}
	var fw := FileAccess.open(save_path, FileAccess.WRITE)
	fw.store_line(JSON.stringify(seeded))
	fw.close()
	title = await _go_title()
	_check("title hero: the title restores the saved look", PlayerManager.appearance.get("body", "") == "boy")
	hero = title.title_hero
	await _tap(hero.get_global_rect().get_center())
	screen = get_tree().get_first_node_in_group("look_screen") as LookScreen
	if screen == null:
		_check("title hero: opens again", false)
		return
	PlayerManager.set_look("hair", "blue")
	screen.press_done()
	await _frames(3)
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	_check("title hero: the save gets the new look", data is Dictionary and data["bonfire"]["look"]["hair"] == "blue")
	if data is Dictionary:
		var same := true
		for k in ["scene_path", "player", "items", "persistence", "progress"]:
			if JSON.stringify(data[k]) != JSON.stringify(JSON.parse_string(JSON.stringify(seeded[k]))):
				same = false
		_check("title hero: nothing else in the save changes", same and data["bonfire"]["points"] == 42
			and data["bonfire"]["might"] == 2)
	DirAccess.remove_absolute(save_path)
	PlayerManager.appearance = LookCatalog.defaults()


func _test_reset() -> void:
	SettingsManager.decor_unlocked = [_first_rare()]
	SettingsManager.reset_progress()
	_check("reset: stickers cleared", SettingsManager.decor_stickers.is_empty())
	_check("reset: rare stickers locked again", SettingsManager.decor_unlocked.is_empty())
	_check("reset: backdrop and tint back to normal", SettingsManager.decor_backdrop == 0 and SettingsManager.decor_tint == "dark")
	_check("reset: hero off", not SettingsManager.decor_show_hero)
