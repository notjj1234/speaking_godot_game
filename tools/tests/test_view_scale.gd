extends Node
## Portrait phones draw at their own width (ViewScale), and the screens that
## assumed 640 wide fit a 360-430 wide view: the top HUD row, the battle card,
## the pause menu, settings, journal, the coach pill and the portrait camera.
## Run headless on a scratch copy:
##   Godot --headless --path <copy> res://tools/tests/test_view_scale.tscn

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


func _ready() -> void:
	_base_size_rule()
	await _applies_on_resize()
	await _hud_top_row(Vector2i(360, 640))
	await _hud_top_row(Vector2i(390, 844))
	await _battle_card(Vector2i(360, 640))
	await _pause_menu(Vector2i(360, 640))
	await _settings(Vector2i(360, 640))
	await _journal(Vector2i(360, 640))
	_pill_width()
	_portrait_camera()
	await _landscape_unchanged()
	MobileSafeLayout.set_force_touch_ui(false)
	get_window().size = Vector2i(640, 480)
	await _frames(3)
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _base_size_rule() -> void:
	var phone := ViewScale.base_size(Vector2(1170, 2532), Vector2(390, 844))
	_check("base: iPhone portrait draws 390 wide", phone == Vector2i(390, 390), str(phone))
	var small := ViewScale.base_size(Vector2(640, 1136), Vector2(320, 568))
	_check("base: 320-wide phone clamps to 360", small == Vector2i(360, 360), str(small))
	var tablet := ViewScale.base_size(Vector2(1536, 2048), Vector2(768, 1024))
	_check("base: tablet portrait capped at 640", tablet == Vector2i(640, 640), str(tablet))
	var land := ViewScale.base_size(Vector2(2532, 1170), Vector2(844, 390))
	_check("base: landscape stays 640x480", land == Vector2i(640, 480), str(land))
	var desk := ViewScale.base_size(Vector2(1280, 720), Vector2(1280, 720))
	_check("base: desktop stays 640x480", desk == Vector2i(640, 480), str(desk))


func _set_window(size: Vector2i) -> void:
	get_window().size = size
	await _frames(4)


func _view() -> Vector2:
	return get_viewport().get_visible_rect().size


func _applies_on_resize() -> void:
	await _set_window(Vector2i(390, 844))
	_check("resize: portrait window gets the phone width", get_window().content_scale_size == Vector2i(390, 390),
			str(get_window().content_scale_size))
	_check("resize: logical view is 390 x 844", _view().is_equal_approx(Vector2(390, 844)), str(_view()))
	await _set_window(Vector2i(844, 390))
	_check("resize: back to landscape restores 640x480", get_window().content_scale_size == Vector2i(640, 480),
			str(get_window().content_scale_size))


func _hud_top_row(size: Vector2i) -> void:
	MobileSafeLayout.set_force_touch_ui(true)
	await _set_window(size)
	var label := "%dx%d" % [size.x, size.y]
	var view := _view()
	var placed := MobileSafeLayout.layout_touch_controls(get_viewport())
	var pause: Rect2 = placed["pause"]
	var hud := MobileSafeLayout._hud_rects(Rect2(Vector2.ZERO, view))
	var hearts: Rect2 = hud[0]
	var plate: Rect2 = hud[2]
	_check(label + ": pause keeps a 44 px touch target", pause.size.y >= 43.9, str(pause))
	_check(label + ": pause clears the hearts", not pause.intersects(hearts), "%s vs %s" % [pause, hearts])
	_check(label + ": mic plate clears the hearts", not plate.intersects(hearts), "%s vs %s" % [plate, hearts])
	_check(label + ": mic plate on screen", plate.position.x >= 0.0 and plate.end.x <= view.x, str(plate))
	var row := PlayerHud.get_node("Control/HFlowContainer") as Control
	_check(label + ": hearts drawn at the narrow scale", is_equal_approx(row.scale.x, 1.0), str(row.scale))
	var stt_plate := PlayerHud.get_node_or_null("Control/SttIndicator") as Control
	if stt_plate:
		var r := stt_plate.get_global_rect()
		_check(label + ": HUD mic plate inside the view", r.position.x >= 0.0 and r.end.x <= view.x + 0.5, str(r))


func _battle_card(size: Vector2i) -> void:
	await _set_window(size)
	PlayerHud.show_speech_challenge("the quick brown fox jumps over the lazy dog", "Defeat the slime!")
	await _frames(4)
	var card := PlayerHud.challenge_panel.get_global_rect()
	_check("card: fits a 360-wide view", card.position.x >= 0.0 and card.end.x <= _view().x + 0.5, str(card))
	PlayerHud.hide_speech_challenge()
	await _frames(2)


func _pause_menu(size: Vector2i) -> void:
	await _set_window(size)
	PauseMenu.show_pause_menu()
	await _frames(4)
	var card := PauseMenu._menu_card.get_global_rect()
	_check("pause: card fits the width", card.position.x >= -0.5 and card.end.x <= _view().x + 0.5, str(card))
	var stack := PauseMenu.get_node_or_null("Control/MenuRoot/Scroll/Center/MenuCard/Card/StackedColumns")
	_check("pause: columns stack in portrait", stack != null and stack.visible and stack.get_child_count() == 2)
	_check("pause: three words a page", PauseMenu.words_per_page == 3)
	var save := PauseMenu.button_save.get_global_rect()
	_check("pause: Save on screen", save.end.x <= _view().x + 0.5, str(save))
	PauseMenu.hide_pause_menu()
	await _set_window(Vector2i(640, 480))
	PauseMenu.show_pause_menu()
	await _frames(4)
	var columns := PauseMenu.get_node_or_null("Control/MenuRoot/Center/MenuCard/Card/Columns")
	_check("pause: landscape puts the columns back side by side", columns != null and columns.visible
			and columns.get_child_count() == 2)
	_check("pause: five words a page again", PauseMenu.words_per_page == 5)
	PauseMenu.hide_pause_menu()
	await _frames(2)


func _settings(size: Vector2i) -> void:
	await _set_window(size)
	PauseMenu.show_pause_menu()
	PauseMenu._on_settings_pressed()
	await _frames(4)
	var panel := PauseMenu._settings_node.panel.get_global_rect()
	_check("settings: panel fits the width", panel.position.x >= -0.5 and panel.end.x <= _view().x + 0.5, str(panel))
	var close_rect := PauseMenu._settings_node.close_button.get_global_rect()
	_check("settings: Close button on screen", close_rect.end.x <= _view().x + 0.5, str(close_rect))
	PauseMenu._settings_node.hide_settings()
	PauseMenu.hide_pause_menu()
	await _frames(2)


func _journal(size: Vector2i) -> void:
	await _set_window(size)
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker == null or not tracker.has_method("show_journal"):
		_check("journal: tracker present", false)
		return
	tracker.show_journal()
	await _frames(4)
	var journal: Node = tracker.get("_journal")
	_check("journal: found", journal != null)
	if journal:
		var panel: Rect2 = journal._panel.get_global_rect()
		_check("journal: panel fits the width", panel.position.x >= -0.5 and panel.end.x <= _view().x + 0.5, str(panel))
		if journal.has_method("close"):
			journal.close()
		else:
			journal.visible = false
	await _frames(2)


func _pill_width() -> void:
	var banner := CoachBanner.new()
	add_child(banner)
	banner._pill_label.text = "Walk to the glowing START square"
	var w := banner._pill_width()
	_check("pill: portrait pill is not squeezed beside the hearts", w >= CoachBanner.PILL_MIN_WIDTH, str(w))
	_check("pill: fits the width", w <= _view().x - CoachBanner.PILL_MARGIN * 2.0 + 0.5, str(w))
	banner.free()


func _portrait_camera() -> void:
	var cam := PlayerCamera.new()
	add_child(cam)
	var bounds: Array[Vector2] = [Vector2.ZERO, Vector2(640, 480)]
	cam.update_limits(bounds)
	var view := _view()
	var arena: Rect2 = MobileSafeLayout.layout_touch_controls(get_viewport())["arena"]
	_check("camera: narrow portrait band is shorter than the map", arena.size.y < 480.0, str(arena))
	# The map's bottom edge must be able to reach the band's bottom edge.
	var lowest_map_bottom_on_screen := 480.0 - (cam.limit_bottom - view.y / cam.zoom.y)
	_check("camera: map bottom can scroll into the play band",
			lowest_map_bottom_on_screen * cam.zoom.y <= arena.end.y + 1.0,
			"limit_bottom=%d zoom=%s arena=%s" % [cam.limit_bottom, cam.zoom, arena])
	_check("camera: map top still sits under the HUD band",
			cam.limit_top <= int(-MobileSafeLayout.PORTRAIT_ARENA_TOP / cam.zoom.y), str(cam.limit_top))
	cam.free()


func _landscape_unchanged() -> void:
	await _set_window(Vector2i(640, 480))
	_check("landscape: view is 640x480", _view().is_equal_approx(Vector2(640, 480)), str(_view()))
	var row := PlayerHud.get_node("Control/HFlowContainer") as Control
	_check("landscape: hearts keep the 1.25 scale", is_equal_approx(row.scale.x, 1.25), str(row.scale))
	_check("landscape: card back to 480", is_equal_approx(PlayerHud.challenge_panel.custom_minimum_size.x, 480.0))
