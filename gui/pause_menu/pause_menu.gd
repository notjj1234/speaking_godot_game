extends CanvasLayer

signal shown
signal hidden

@onready var audio_stream_player: AudioStreamPlayer = %AudioStreamPlayer

# The pause menu is built from containers so it stays centered and scales with
# the viewport at any browser aspect ratio. Nodes are addressed by unique name
# so the layout can change without touching this script.
@onready var button_save: Button = %Button_Save
@onready var button_load: Button = %Button_Load
@onready var button_main_menu: Button = %Button_MainMenu
@onready var journal_button: Button = %JournalButton
@onready var close_icon: TouchScreenButton = $Control/CloseIcon
@onready var item_grid: GridContainer = $Control/MenuRoot/Center/MenuCard/Card/Columns/LeftColumn/PanelContainer/GridContainer
@onready var button_settings: Button = %Button_Settings

const INK := Color(0.12, 0.08, 0.04, 1)
const BODY_FONT := preload("res://gui/fonts/Abaddon Light.ttf")
const TITLE_SCENE := "res://levels/title_screen/title_screen.tscn"
const SETTINGS_SCENE := "res://gui/settings/settings.tscn"

var _leaving_to_title: bool = false
var _skipping_tutorial: bool = false
## "Skip tutorial", built from the Load button's look; shown only in Training
## and the camp tour.
var button_skip_tutorial: Button
var _settings_node: SettingsNode = null
## UiInputRouter layer while the menu is open, 0 while closed.
var input_layer: int = 0
var load_confirm: Control = null
var load_confirm_button: Button = null
var load_cancel_button: Button = null
var _load_confirm_layer: int = 0

@onready var item_description: Label = %ItemDescription
@onready var saved_note: Label = %SavedNote
@onready var word_rows: VBoxContainer = %WordRows
@onready var page_label: Label = %PageLabel
@onready var prev_page_button: Button = %PrevPageButton
@onready var next_page_button: Button = %NextPageButton
@onready var music_slider: HSlider = %MusicSlider
@onready var music_mute_button: Button = %MusicMute
@onready var _menu_card: Control = $Control/MenuRoot/Center/MenuCard
@onready var _inventory_panel: Control = $Control/MenuRoot/Center/MenuCard/Card/Columns/LeftColumn/PanelContainer
@onready var _inventory_grid: Node = $Control/MenuRoot/Center/MenuCard/Card/Columns/LeftColumn/PanelContainer/GridContainer
@onready var _word_title: Label = $Control/MenuRoot/Center/MenuCard/Card/Columns/RightColumn/WordPanel/WordColumn/Title
## Shown instead of an all-empty inventory grid.
var inventory_empty_label: Label
## "Weapon" row: one picture button per owned weapon; tap to hold it. Hidden
## while the hero only has the starter stick.
var weapon_row: HBoxContainer
var _weapon_box: HBoxContainer
const WEAPON_GOLD := Color(0.93, 0.71, 0.18, 1)
@onready var music_quieter_button: Button = %MusicQuieter
@onready var music_louder_button: Button = %MusicLouder

var is_paused: bool = false
## Bumped by anything that should cancel the delayed close after Save
## (opening Journal/Settings/Load, or closing/reopening the menu).
var _save_close_token: int = 0
var current_page: int = 0
var words_per_page: int = 5
## Portrait phones (ViewScale, under NARROW_WIDTH wide): the two columns stack,
## the button row wraps and the card scrolls if it is still too tall.
const NARROW_WIDTH := 560.0
var _narrow := false
var _stack: VBoxContainer
var _button_flow: HFlowContainer
var _scroll: ScrollContainer

func _ready() -> void:
	hide_pause_menu()

	# Restore Save & Load functionality
	button_save.pressed.connect(_on_save_pressed)
	button_load.pressed.connect(_on_load_pressed)
	button_main_menu.pressed.connect(_on_main_menu_pressed)
	if button_settings:
		button_settings.pressed.connect(_on_settings_pressed)

	# Debugging: Log when save/load buttons are pressed
	button_save.pressed.connect(func(): print("[DEBUG] Save button pressed."))
	button_load.pressed.connect(func(): print("[DEBUG] Load button pressed."))

	_build_skip_button()
	music_slider.value_changed.connect(_on_music_slider_changed)
	music_mute_button.custom_minimum_size = Vector2(120, 44)
	music_mute_button.clip_text = true
	_sync_music_controls()
	_tidy_layout()
	get_viewport().size_changed.connect(_fit_to_view)
	_fit_to_view()


## Less clutter: one music control (slider + Mute; the rest is in Settings),
## plain titles, Journal at the bottom of the word list, and a friendly line
## instead of a grid of empty black squares.
func _tidy_layout() -> void:
	music_quieter_button.visible = false
	music_louder_button.visible = false
	if _word_title:
		_word_title.text = "Words you said"
	if journal_button:
		journal_button.text = "Open journal"
		var column := journal_button.get_parent()
		column.move_child(journal_button, column.get_child_count() - 1)
	inventory_empty_label = Label.new()
	inventory_empty_label.name = "InventoryEmpty"
	inventory_empty_label.text = "No items yet - buy some at camp."
	inventory_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inventory_empty_label.custom_minimum_size = Vector2(0, 44)
	inventory_empty_label.add_theme_font_size_override("font_size", 14)
	inventory_empty_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	inventory_empty_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	inventory_empty_label.add_theme_constant_override("outline_size", 4)
	inventory_empty_label.visible = false
	_inventory_panel.get_parent().add_child(inventory_empty_label)
	_inventory_panel.get_parent().move_child(inventory_empty_label, _inventory_panel.get_index() + 1)
	var data = _inventory_grid.get("data")
	if data and not data.changed.is_connected(_refresh_inventory_empty):
		data.changed.connect(_refresh_inventory_empty)
	_build_weapon_row()
	_menu_card.resized.connect(_place_close_icon)
	_menu_card.item_rect_changed.connect(_place_close_icon)


func _fit_to_view() -> void:
	var narrow := get_viewport().get_visible_rect().size.x < NARROW_WIDTH
	if narrow == _narrow:
		return
	_narrow = narrow
	var card := _menu_card.get_node("Card")
	var columns := card.get_node("Columns")
	var save_row := card.get_node("SaveRow")
	var center := _menu_card.get_parent()
	var menu_root := get_node("Control/MenuRoot")
	if _stack == null:
		_stack = VBoxContainer.new()
		_stack.name = "StackedColumns"
		_stack.add_theme_constant_override("separation", 10)
		card.add_child(_stack)
		card.move_child(_stack, columns.get_index() + 1)
		_button_flow = HFlowContainer.new()
		_button_flow.name = "ButtonFlow"
		_button_flow.alignment = FlowContainer.ALIGNMENT_CENTER
		_button_flow.add_theme_constant_override("h_separation", 8)
		_button_flow.add_theme_constant_override("v_separation", 8)
		card.add_child(_button_flow)
		card.move_child(_button_flow, save_row.get_index() + 1)
		_scroll = ScrollContainer.new()
		_scroll.name = "Scroll"
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		menu_root.add_child(_scroll)
	var from_columns: Node = columns if narrow else _stack
	var to_columns: Node = _stack if narrow else columns
	for column in from_columns.get_children():
		column.reparent(to_columns)
	var from_buttons: Node = save_row if narrow else _button_flow
	var to_buttons: Node = _button_flow if narrow else save_row
	for button in from_buttons.get_children():
		button.reparent(to_buttons)
	center.reparent(_scroll if narrow else menu_root)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.visible = not narrow
	save_row.visible = not narrow
	_stack.visible = narrow
	_button_flow.visible = narrow
	_scroll.visible = narrow
	words_per_page = 3 if narrow else 5
	if is_paused:
		update_word_list_display()


func _refresh_inventory_empty() -> void:
	if inventory_empty_label == null:
		return
	var empty := true
	var data = _inventory_grid.get("data")
	if data:
		for slot in data.slots:
			if slot != null and slot.item_data != null:
				empty = false
				break
	_inventory_panel.visible = not empty
	inventory_empty_label.visible = empty


func _build_weapon_row() -> void:
	weapon_row = HBoxContainer.new()
	weapon_row.name = "WeaponRow"
	weapon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	weapon_row.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = "Weapon"
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 4)
	weapon_row.add_child(label)
	_weapon_box = HBoxContainer.new()
	_weapon_box.add_theme_constant_override("separation", 4)
	weapon_row.add_child(_weapon_box)
	weapon_row.visible = false
	var column := _inventory_panel.get_parent()
	column.add_child(weapon_row)
	column.move_child(weapon_row, inventory_empty_label.get_index() + 1)
	PlayerManager.weapon_changed.connect(func(_id: String) -> void:
		if visible:
			_refresh_weapon_row()
			_route_pointer())


func weapon_buttons() -> Array:
	if _weapon_box == null:
		return []
	return _weapon_box.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())


func _refresh_weapon_row() -> void:
	if _weapon_box == null:
		return
	for child in _weapon_box.get_children():
		UiInputRouter.unbind(child)
		_weapon_box.remove_child(child)
		child.queue_free()
	var owned := PlayerManager.owned_weapons
	weapon_row.visible = owned.size() > 1
	if not weapon_row.visible:
		return
	for id in WeaponCatalog.ids():
		if not owned.has(id):
			continue
		var w := WeaponCatalog.get_weapon(id)
		var btn := Button.new()
		btn.set_meta("weapon_id", id)
		btn.icon = w.texture
		btn.tooltip_text = w.display_name
		btn.focus_mode = Control.FOCUS_NONE
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.expand_icon = true
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.1, 0.07, 0.05, 0.85)
		box.set_corner_radius_all(6)
		box.set_content_margin_all(6)
		var held := id == PlayerManager.equipped_weapon
		box.set_border_width_all(3 if held else 1)
		box.border_color = WEAPON_GOLD if held else Color(1, 1, 1, 0.35)
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			btn.add_theme_stylebox_override(state, box)
		for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
			btn.add_theme_color_override(key, Color.WHITE)
		btn.custom_minimum_size = Vector2(48, 56)
		btn.pressed.connect(_on_weapon_pressed.bind(id))
		_weapon_box.add_child(btn)


func _on_weapon_pressed(id: String) -> void:
	if PlayerManager.equipped_weapon != id and PlayerManager.equip_weapon(id):
		Sfx.play(&"accept")


## The close X lives inside the card's top-right corner.
func _place_close_icon() -> void:
	if close_icon == null or _menu_card == null:
		return
	var card := _menu_card.get_global_rect()
	var size := Vector2(44, 44)
	if close_icon.texture_normal:
		# A 44 px touch target in the title row, clear of the word panel.
		var tex := close_icon.texture_normal.get_size()
		var k := 44.0 / maxf(tex.x, tex.y)
		close_icon.scale = Vector2(k, k)
		size = tex * k
	close_icon.global_position = Vector2(card.end.x - size.x - 6.0, card.position.y + 4.0)


## Pointer presses (and keyboard `pressed`) for everything on this layer.
func _route_pointer() -> void:
	UiInputRouter.bind_button(journal_button, _on_journal_pressed, input_layer)
	UiInputRouter.bind_button(prev_page_button, _prev_page, input_layer)
	UiInputRouter.bind_button(next_page_button, _next_page, input_layer)
	UiInputRouter.bind_button(music_quieter_button, _on_music_quieter_pressed, input_layer)
	UiInputRouter.bind_button(music_mute_button, _on_music_mute_pressed, input_layer)
	UiInputRouter.bind_button(music_louder_button, _on_music_louder_pressed, input_layer)
	UiInputRouter.bind(close_icon, hide_pause_menu, input_layer)
	# Save, Load, Main Menu and Settings are already connected to `pressed`.
	UiInputRouter.bind(button_save, _on_save_pressed, input_layer)
	UiInputRouter.bind(button_load, _on_load_pressed, input_layer)
	UiInputRouter.bind(button_main_menu, _on_main_menu_pressed, input_layer)
	UiInputRouter.bind(button_settings, _on_settings_pressed, input_layer)
	if button_skip_tutorial and button_skip_tutorial.visible:
		UiInputRouter.bind_button(button_skip_tutorial, _on_skip_tutorial_pressed, input_layer)
	for slot in item_grid.get_children():
		if slot is InventorySlotUI and not slot.is_queued_for_deletion():
			slot.route(input_layer)
	for btn in weapon_buttons():
		UiInputRouter.bind(btn, _on_weapon_pressed.bind(str(btn.get_meta("weapon_id"))), input_layer)


func _unhandled_input(event: InputEvent) -> void:
	if load_confirm != null and load_confirm.visible \
			and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		_on_load_cancelled()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if _is_menu_scene() or _game_over_open():
			return
		# Mid-load the level manager unpauses when the fade ends, which would
		# leave this menu up over a running game; a dialog bar would cover it.
		if LevelManager.is_loading or DialogSystem.is_open:
			get_viewport().set_input_as_handled()
			return
		# Block pause during speech challenge
		if has_node("/root/WordTracker"):
			var word_tracker = get_node("/root/WordTracker")
			if word_tracker.speech_challenge_active:
				get_viewport().set_input_as_handled()
				return
		if not is_paused:
			show_pause_menu()
		else:
			hide_pause_menu()
		get_viewport().set_input_as_handled()


func _game_over_open() -> bool:
	var game_over := get_node_or_null("/root/GameOver")
	return game_over != null and game_over.visible


func _is_menu_scene() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var scene_name := String(scene.name)
	return scene_name == "TitleScreen" or scene_name == "ComingSoon"

func show_pause_menu() -> void:
	get_tree().paused = true
	visible = true
	is_paused = true
	_fit_to_view()
	if input_layer == 0:
		input_layer = UiInputRouter.push_layer(&"pause", self)
	# Nothing listens behind the menu (the Mic toggle, voice-only mode).
	var stt := get_node_or_null("/root/STTManager")
	if stt and stt.has_method("hold_mic"):
		stt.hold_mic(&"pause")
	_sync_tutorial_buttons()
	_refresh_weapon_row()
	shown.emit()
	_route_pointer()
	current_page = 0
	_sync_music_controls()
	update_word_list_display()
	_refresh_inventory_empty()
	call_deferred("_place_close_icon")

## unpause=false is for closing the menu while a level load owns the pause:
## LevelManager unpauses once the new level has faded in.
func hide_pause_menu(unpause: bool = true) -> void:
	_save_close_token += 1
	_close_load_confirm()
	if _settings_node:
		_settings_node.hide_settings()
	# The menu's own volume sliders and Mute only change values in memory.
	SettingsManager.save_settings()
	UiInputRouter.pop_layer(input_layer)
	input_layer = 0
	var stt := get_node_or_null("/root/STTManager")
	if stt and stt.has_method("release_hold"):
		stt.release_hold(&"pause")
	if unpause:
		get_tree().paused = false
	visible = false
	is_paused = false
	if saved_note:
		saved_note.visible = false
	hidden.emit()


func update_word_list_display() -> void:
	if word_rows == null:
		return
	for child in word_rows.get_children():
		child.queue_free()

	var words: Array = []
	var total_words := 0
	if has_node("/root/WordTracker"):
		var word_tracker = get_node("/root/WordTracker")
		words = word_tracker.get_paginated_word_list(current_page, words_per_page)
		total_words = word_tracker.get_word_count()
	else:
		print("❌ WordTracker singleton not found. Word list will stay empty.")

	if words.is_empty():
		word_rows.add_child(_make_empty_label())
	else:
		for word_data in words:
			word_rows.add_child(_make_word_row(str(word_data)))

	var page_count := 1
	if total_words > 0:
		page_count = int(ceil(float(total_words) / float(words_per_page)))
	if page_label:
		page_label.text = "%d / %d" % [current_page + 1, page_count]
	if prev_page_button:
		prev_page_button.disabled = current_page <= 0 or total_words == 0
	if next_page_button:
		next_page_button.disabled = total_words == 0 or (current_page + 1) * words_per_page >= total_words


func _make_empty_label() -> Label:
	var label := Label.new()
	label.text = "No words yet."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", BODY_FONT)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", INK)
	return label


func _make_word_row(word_data: String) -> HBoxContainer:
	var parts := word_data.rsplit(": ", true, 1)
	var phrase := parts[0] if parts.size() > 0 else word_data
	var count := parts[1] if parts.size() > 1 else ""

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var phrase_label := Label.new()
	phrase_label.text = phrase
	phrase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phrase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phrase_label.add_theme_font_override("font", BODY_FONT)
	phrase_label.add_theme_font_size_override("font_size", 14)
	phrase_label.add_theme_color_override("font_color", INK)
	row.add_child(phrase_label)

	var count_label := Label.new()
	count_label.text = "x " + count
	count_label.custom_minimum_size = Vector2(48, 0)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	count_label.add_theme_font_override("font", BODY_FONT)
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_color_override("font_color", INK)
	row.add_child(count_label)
	return row

func _prev_page() -> void:
	if current_page > 0:
		print("[DEBUG] Moving to previous page.")
		current_page -= 1
		update_word_list_display()
	else:
		print("[DEBUG] Already on first page. Can't go back.")

func _next_page() -> void:
	if has_node("/root/WordTracker"):
		var word_tracker = get_node("/root/WordTracker")
		var total_words = word_tracker.get_word_count()
		if (current_page + 1) * words_per_page < total_words:
			print("[DEBUG] Moving to next page.")
			current_page += 1
			update_word_list_display()
		else:
			print("[DEBUG] Already on last page. Can't go forward.")

func _on_journal_pressed() -> void:
	if not is_paused:
		return
	_save_close_token += 1
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker and tracker.has_method("show_journal"):
		tracker.show_journal()


func _on_save_pressed() -> void:
	if not is_paused:
		return
	print("[DEBUG] Save game triggered.")
	SaveManager.save_game()
	if saved_note:
		saved_note.visible = true
	_save_close_token += 1
	var token := _save_close_token
	await get_tree().create_timer(0.8, true).timeout
	if is_paused and token == _save_close_token:
		hide_pause_menu()

func _on_load_pressed() -> void:
	if not is_paused:
		return
	if not SaveManager.has_save():
		print("[DEBUG] Load pressed but no save exists.")
		return
	_save_close_token += 1
	# Confirm first: unlike the title screen (which asks before loading), a
	# mis-tap here would silently discard the current run.
	_open_load_confirm()


func _open_load_confirm() -> void:
	if load_confirm == null:
		_build_load_confirm()
	if load_confirm.visible:
		return
	load_confirm.visible = true
	_load_confirm_layer = UiInputRouter.push_layer(&"pause_load_confirm", self)
	UiInputRouter.bind_button(load_confirm_button, _on_load_confirmed, _load_confirm_layer)
	UiInputRouter.bind_button(load_cancel_button, _on_load_cancelled, _load_confirm_layer)
	load_cancel_button.grab_focus()


func _close_load_confirm() -> void:
	if load_confirm == null or not load_confirm.visible:
		return
	load_confirm.visible = false
	UiInputRouter.pop_layer(_load_confirm_layer)
	_load_confirm_layer = 0


func _on_load_confirmed() -> void:
	_close_load_confirm()
	_do_load_game()


func _on_load_cancelled() -> void:
	_close_load_confirm()
	button_load.grab_focus()


func _build_load_confirm() -> void:
	load_confirm = Control.new()
	load_confirm.name = "LoadConfirm"
	load_confirm.visible = false
	load_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_confirm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(load_confirm)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.03, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	load_confirm.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_confirm.add_child(center)

	var panel := PanelContainer.new()
	var card := _menu_card as PanelContainer
	var card_style := card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	if card_style:
		card_style.bg_color.a = 1.0
		panel.add_theme_stylebox_override("panel", card_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	for text in ["Load saved game?", "Progress since your last save will be lost."]:
		var label := Label.new()
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", BODY_FONT)
		label.add_theme_font_size_override("font_size", 16)
		# Wraps on a 360-wide phone instead of running off the panel.
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = minf(330.0, get_viewport().get_visible_rect().size.x - 60.0)
		column.add_child(label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	load_confirm_button = _make_confirm_button("Load")
	load_cancel_button = _make_confirm_button("Cancel")
	row.add_child(load_confirm_button)
	row.add_child(load_cancel_button)
	var load_path := load_confirm_button.get_path_to(load_cancel_button)
	var cancel_path := load_cancel_button.get_path_to(load_confirm_button)
	for property in ["focus_neighbor_left", "focus_neighbor_right", "focus_neighbor_top",
			"focus_neighbor_bottom", "focus_next", "focus_previous"]:
		load_confirm_button.set(property, load_path)
		load_cancel_button.set(property, cancel_path)


func _make_confirm_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(110, 44)
	button.add_theme_font_override("font", BODY_FONT)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	for style in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(style, button_save.get_theme_stylebox(style))
	return button


func _do_load_game() -> void:
	print("[DEBUG] Load game triggered.")
	if not SaveManager.can_load():
		return
	SaveManager.load_game()
	await LevelManager.level_load_started
	hide_pause_menu(false)


func _on_settings_pressed() -> void:
	if not is_paused:
		return
	_save_close_token += 1
	var settings := _ensure_settings()
	if settings:
		settings.show_settings()


func _ensure_settings() -> SettingsNode:
	if _settings_node == null:
		var packed := load(SETTINGS_SCENE) as PackedScene
		if packed == null:
			print("❌ PauseMenu: settings scene missing at ", SETTINGS_SCENE)
			return null
		_settings_node = packed.instantiate() as SettingsNode
		if _settings_node == null:
			print("❌ PauseMenu: settings scene root is not a SettingsNode")
			return null
		add_child(_settings_node)
	return _settings_node


func _on_main_menu_pressed() -> void:
	if not is_paused or _leaving_to_title:
		return
	_leaving_to_title = true
	print("🏠 Returning to main menu.")
	# Drop transient UI state so the next visit starts clean.
	current_page = 0
	item_description.text = ""
	# Music is stopped before the fade so the menu does not fade in over level music.
	var music := get_node_or_null("/root/MusicManager")
	if music and music.has_method("stop_for_menu"):
		music.stop_for_menu()
	PlayerManager.player_spawned = false
	hide_pause_menu()
	# A dialog left open would keep its input layer over the title menu.
	if DialogSystem.is_open:
		DialogSystem.close()
	await LevelManager.load_new_level(TITLE_SCENE, "", Vector2.ZERO)
	_leaving_to_title = false

func _build_skip_button() -> void:
	# No signal copies: Load's `pressed` handler must not come along.
	button_skip_tutorial = button_load.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as Button
	button_skip_tutorial.name = "Button_SkipTutorial"
	button_skip_tutorial.unique_name_in_owner = false
	button_skip_tutorial.text = "Skip tutorial"
	button_skip_tutorial.custom_minimum_size = Vector2(110, 44)
	button_skip_tutorial.visible = false
	button_load.get_parent().add_child(button_skip_tutorial)


## Inside Training (or its camp tour): offer Skip, and hide Save, which would
## only save "go to the horde".
func _sync_tutorial_buttons() -> void:
	var in_tutorial := TrainingState.in_tutorial(get_tree())
	if button_skip_tutorial:
		button_skip_tutorial.visible = in_tutorial
	button_save.visible = not in_tutorial


func _on_skip_tutorial_pressed() -> void:
	if _skipping_tutorial or LevelManager.is_loading:
		return
	_skipping_tutorial = true
	print("✅ Skipping Guided Training")
	_end_open_challenge()
	TrainingState.mark_completed()
	TrainingState.tour_mode = false
	TrainingState.direct_start = true
	if is_paused:
		hide_pause_menu(false)
	if DialogSystem.is_open:
		DialogSystem.close()
	PlayerManager.player_spawned = false
	await LevelManager.load_new_level(TrainingState.HORDE_PATH, "", Vector2.ZERO)
	_skipping_tutorial = false


## A speech challenge left open would keep the game paused and the mic live
## across the level change.
func _end_open_challenge() -> void:
	var word_tracker := get_node_or_null("/root/WordTracker")
	if word_tracker == null or not word_tracker.speech_challenge_active:
		return
	word_tracker.speech_challenge_active = false
	var stt := get_node_or_null("/root/STTManager")
	if stt:
		stt.stop()
	for node in get_tree().get_nodes_in_group("touch_controls"):
		if node.has_method("end_challenge_mic"):
			node.end_challenge_mic()
	var hud := get_node_or_null("/root/PlayerHud")
	if hud and hud.has_method("hide_speech_challenge"):
		hud.hide_speech_challenge()
	print("⚠️ PauseMenu: closed an open speech challenge before skipping")


func update_item_description(new_text: String) -> void:
	item_description.text = new_text

func play_audio(audio: AudioStream) -> void:
	audio_stream_player.stream = audio
	audio_stream_player.play()


func _settings() -> Node:
	return get_node_or_null("/root/SettingsManager")


func _sync_music_controls() -> void:
	var settings := _settings()
	if settings == null or music_slider == null:
		return
	music_slider.set_value_no_signal(float(settings.music_volume) * 100.0)
	MuteLook.apply(music_mute_button, music_slider, settings.music_muted)


func _on_music_slider_changed(value: float) -> void:
	var settings := _settings()
	if settings == null:
		return
	settings.set_music_volume(value / 100.0)
	if settings.music_muted and value > 0.0:
		settings.set_music_muted(false)
	_sync_music_controls()


func _on_music_mute_pressed() -> void:
	var settings := _settings()
	if settings == null:
		return
	settings.set_music_muted(not settings.music_muted)
	_sync_music_controls()


func _on_music_quieter_pressed() -> void:
	var settings := _settings()
	if settings == null:
		return
	settings.set_music_volume(float(settings.music_volume) - 0.1)
	_sync_music_controls()


func _on_music_louder_pressed() -> void:
	var settings := _settings()
	if settings == null:
		return
	settings.set_music_volume(float(settings.music_volume) + 0.1)
	if settings.music_muted:
		settings.set_music_muted(false)
	_sync_music_controls()
