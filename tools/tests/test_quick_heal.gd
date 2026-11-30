extends Node
## Quick-use heal slots (apple, potion): PlayerManager.use_consumable, the two
## touch slots in TouchControls' RightCluster and PlayerHud's desktop bar.
## Run headless on a scratch copy:
##   Godot --headless --path <copy> res://tools/tests/test_quick_heal.tscn

const APPLE := QuickHealSlot.APPLE
const POTION := QuickHealSlot.POTION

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
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "EndlessHorde"  # the current scene: quick heals are horde-only
	await _frames(2)
	var saved_slots := PlayerManager.INVENTORY_DATA.slots.duplicate()
	_empty_bag()
	PlayerManager.INVENTORY_DATA.add_item(load(APPLE), 2)
	_test_use()
	_test_keys_bound()
	await _test_touch(Vector2i(844, 390), "landscape")
	await _test_touch(Vector2i(390, 844), "portrait")
	await _test_desktop(Vector2i(640, 480))
	await _test_desktop(Vector2i(1280, 720))
	await _test_key_press()
	var slots := PlayerManager.INVENTORY_DATA.slots
	for i in slots.size():
		slots[i] = saved_slots[i]
	PlayerManager.player.hp = PlayerManager.player.max_hp
	get_window().size = Vector2i(640, 480)
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _empty_bag() -> void:
	var slots := PlayerManager.INVENTORY_DATA.slots
	for i in slots.size():
		slots[i] = null


func _test_use() -> void:
	var player: Player = PlayerManager.player
	player.hp = player.max_hp
	var why := PlayerManager.use_consumable(APPLE)
	_check("use: full health keeps the apple", why == "Already at full health" and PlayerManager.item_count(APPLE) == 2, why)
	player.hp = player.max_hp - 6
	why = PlayerManager.use_consumable(APPLE)
	_check("use: an apple heals 4", why == "" and player.hp == player.max_hp - 2, "%s hp %d" % [why, player.hp])
	_check("use: and leaves the bag", PlayerManager.item_count(APPLE) == 1)
	why = PlayerManager.use_consumable(POTION)
	_check("use: none left says where to get one", why == "No potions - buy them at camp", why)
	WordTracker.speech_challenge_active = true
	why = PlayerManager.use_consumable(APPLE)
	WordTracker.speech_challenge_active = false
	_check("use: not during a speech challenge", why != "" and PlayerManager.item_count(APPLE) == 1, why)


func _test_keys_bound() -> void:
	_check("keys: apple is Q", QuickHealSlot.key_text(&"use_apple") == "Q", QuickHealSlot.key_text(&"use_apple"))
	_check("keys: potion is E", QuickHealSlot.key_text(&"use_potion") == "E", QuickHealSlot.key_text(&"use_potion"))


func _rect(item: CanvasItem) -> Rect2:
	return item.get_global_transform_with_canvas() * UiInputRouter.local_rect(item)


func _test_touch(window: Vector2i, label: String) -> void:
	MobileSafeLayout.set_force_touch_ui(true)
	get_window().size = window
	var controls: Node = load("res://touch_controls/Scene/touch_controls.tscn").instantiate()
	add_child(controls)
	await _frames(8)
	controls._apply_safe_layout()
	await _frames(4)
	var slots: Array = controls.quick_heal_slots
	_check("touch %s: two heal slots" % label, slots.size() == 2)
	if slots.size() != 2:
		controls.queue_free()
		return
	_check("touch %s: shown in the horde" % label, slots[0].is_visible_in_tree() and slots[1].is_visible_in_tree())
	var others := {}
	for n in ["Joystick", "Mic", "Interact", "Attack"]:
		others[n] = controls.find_child(n, true, false) as CanvasItem
	var clear := true
	var detail := ""
	for s in slots:
		var r := _rect(s)
		# 44 px before the cluster scale, like Mic and Interact.
		_check("touch %s: %s is at least 44 px" % [label, s.name], s.size.x >= 44.0 and s.size.y >= 44.0, str(s.size))
		for n in others:
			if others[n] and r.intersects(_rect(others[n])):
				clear = false
				detail += "%s hits %s; " % [s.name, n]
	_check("touch %s: heal slots clear the stick, Mic, Interact and Attack" % label, clear, detail)
	_check("touch %s: slots apart" % label, not _rect(slots[0]).intersects(_rect(slots[1])))
	_check("touch %s: apple count shown" % label, slots[0].shown_count() == PlayerManager.item_count(APPLE), str(slots[0].shown_count()))
	PlayerManager.INVENTORY_DATA.add_item(load(APPLE), 1)
	await _frames(2)
	_check("touch %s: a pickup updates the count" % label, slots[0].shown_count() == PlayerManager.item_count(APPLE), str(slots[0].shown_count()))
	_check("touch %s: an empty potion slot is dimmed" % label, slots[1].modulate.a < 1.0 and slots[1].visible)
	controls.begin_challenge_mic()
	_check("touch %s: hidden during a speech challenge" % label, not slots[0].visible)
	controls.end_challenge_mic()
	_check("touch %s: back after it" % label, slots[0].visible)
	name = "Camp"
	controls._apply_quick_heal_visibility()
	_check("touch %s: not outside the horde" % label, not slots[0].visible)
	name = "EndlessHorde"
	controls.queue_free()
	MobileSafeLayout.set_force_touch_ui(false)
	await _frames(2)


func _test_desktop(window: Vector2i) -> void:
	get_window().size = window
	await _frames(4)
	PlayerHud.refresh_quick_heal()
	var bar: Control = PlayerHud.quick_heal_bar
	var label := "%dx%d" % [window.x, window.y]
	_check("desktop %s: heal bar shown in the horde" % label, bar != null and bar.is_visible_in_tree())
	if bar == null:
		return
	var r := bar.get_global_rect()
	var hearts := PlayerHud.get_node("Control/HFlowContainer") as Control
	_check("desktop %s: bar inside the screen" % label, Rect2(Vector2.ZERO, Vector2(window)).encloses(r), str(r))
	_check("desktop %s: bar clears the hearts" % label, not r.intersects(hearts.get_global_rect()), str(r))
	var plate: Control = PlayerHud.get("_stt_plate")
	_check("desktop %s: bar clears the mic plate" % label, plate == null or not r.intersects(plate.get_global_rect()))
	PlayerHud.show_voice_commands_list()
	await _frames(4)
	var panel: Control = PlayerHud.get("_voice_commands_panel")
	_check("desktop %s: bar clears the commands panel" % label, panel == null or not r.intersects(panel.get_global_rect()),
		"%s vs %s" % [r, panel.get_global_rect() if panel else Rect2()])
	PlayerHud.hide_voice_commands_list()
	var key := bar.get_child(0).find_child("Key", true, false) as Label
	_check("desktop %s: the apple slot shows its key" % label, key != null and key.text == "Q")
	PlayerHud._on_dialog_opened()
	_check("desktop %s: hidden under a dialog" % label, not bar.visible)
	PlayerHud._on_dialog_closed()
	_check("desktop %s: back after it" % label, bar.visible)
	PlayerHud.show_speech_challenge("hello")
	_check("desktop %s: hidden under the speech card" % label, not bar.visible)
	PlayerHud.hide_speech_challenge()
	_check("desktop %s: back after the card" % label, bar.visible)
	name = "Camp"
	PlayerHud.refresh_quick_heal()
	_check("desktop %s: not outside the horde" % label, not bar.visible)
	name = "EndlessHorde"
	PlayerHud.refresh_quick_heal()


func _test_key_press() -> void:
	var player: Player = PlayerManager.player
	player.hp = player.max_hp - 6
	var before := PlayerManager.item_count(APPLE)
	var press := InputEventAction.new()
	press.action = &"use_apple"
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	var release := InputEventAction.new()
	release.action = &"use_apple"
	Input.parse_input_event(release)
	await _frames(1)
	_check("key: Q eats an apple", PlayerManager.item_count(APPLE) == before - 1 and player.hp == player.max_hp - 2,
		"apples %d -> %d, hp %d" % [before, PlayerManager.item_count(APPLE), player.hp])
