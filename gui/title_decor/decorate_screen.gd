class_name DecorateScreen
extends CanvasLayer
## Decorate the title screen: pick a sticker in the tray, tap the screen to
## stick it there, tap a sticker to select it and drag it around; Bigger /
## Smaller / Flip / Front / Delete / Clear, plus Backdrop, Tint and Hero.
## Tap-only: buttons go through UiInputRouter, the stage reads touches (the
## project emulates touch from the mouse). Done saves to settings.cfg.
##   var screen := DecorateScreen.open(title); await screen.closed

signal closed

const BODY_FONT := preload("res://gui/fonts/Abaddon Light.ttf")
const GOLD := Color(0.93, 0.71, 0.18, 1)
const INK := Color(0.2, 0.14, 0.05, 1)
const PAPER := Color(0.98, 0.96, 0.9, 1)
const TRAY_PAGE := 8
const TOOLS := [
	["bigger", "Bigger"], ["smaller", "Smaller"], ["flip", "Flip"], ["front", "Front"],
	["delete", "Delete"], ["clear", "Clear all"], ["backdrop", "Backdrop"], ["tint", "Tint"],
	["hero", "Hero"], ["done", "Done"],
]

var host: Node
var input_layer := 0

var _stickers: Array = []
var _selected := -1
var _armed := ""
var _dragging := false
var _drag_offset := Vector2.ZERO
var _clear_armed := false
var _backdrop := 0
var _tint := "dark"
var _page := 0
var _closing := false

var _top: PanelContainer
var _tray: PanelContainer
var _tools: HFlowContainer
var _hint: Label
var _grid: GridContainer
var _page_label: Label
var _buttons := {}


static func open(title: Node) -> DecorateScreen:
	var s := DecorateScreen.new()
	s.host = title
	title.add_child(s)
	return s


func _ready() -> void:
	layer = 20
	add_to_group("decorate_screen")
	_stickers = TitleDecor.sanitize_stickers(SettingsManager.decor_stickers)
	_backdrop = SettingsManager.decor_backdrop
	_tint = SettingsManager.decor_tint
	input_layer = UiInputRouter.push_layer(&"decorate", self)
	_build()
	if host and host.has_method("show_menu"):
		host.show_menu(false)
	_refresh_stage()
	_rebuild_tray()
	get_viewport().size_changed.connect(_layout)
	_layout()
	print("✅ DecorateScreen: open (%d stickers)" % _stickers.size())


func _exit_tree() -> void:
	UiInputRouter.pop_layer(input_layer)
	input_layer = 0


# ------------------------------------------------------------- public (tests)
func stickers() -> Array:
	return _stickers


func selected() -> int:
	return _selected


func backdrop() -> int:
	return _backdrop


func tint() -> String:
	return _tint


func tray_buttons() -> Array:
	return _grid.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())


func tray_page_count() -> int:
	return maxi(1, ceili(float(StickerCatalog.ids().size()) / TRAY_PAGE))


func fits_view() -> bool:
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(1)
	return view.encloses(_top.get_global_rect()) and view.encloses(_tray.get_global_rect())


## Pick a tray sticker; the next tap on the screen places it. False if locked.
func arm(id: String) -> bool:
	if not StickerCatalog.is_unlocked(id):
		_say("Find it in a treasure chest!")
		Sfx.play(&"error")
		return false
	_armed = id
	_say("Tap the screen to stick it")
	_rebuild_tray()
	return true


func stage_press(pos: Vector2) -> void:
	_reset_clear()
	if _armed != "":
		if _stickers.size() >= TitleDecor.MAX_STICKERS:
			_say("That's the most stickers!")
			Sfx.play(&"error")
			_armed = ""
			_rebuild_tray()
			return
		var view := _view()
		_stickers.append({"id": _armed, "x": clampf(pos.x / view.x, 0, 1), "y": clampf(pos.y / view.y, 0, 1),
			"s": 2, "f": false})
		_selected = _stickers.size() - 1
		_armed = ""
		_dragging = false
		Sfx.play(&"accept")
		_say("Drag it, or use the tools")
		_refresh_stage()
		_rebuild_tray()
		return
	var layer := _layer()
	var i := layer.hit(pos) if layer else -1
	_selected = i
	_dragging = i >= 0
	if i >= 0:
		var d: Dictionary = _stickers[i]
		_drag_offset = Vector2(float(d["x"]), float(d["y"])) * _view() - pos
		Sfx.play(&"click")
	_refresh_stage()


func stage_drag(pos: Vector2) -> void:
	if not _dragging or _selected < 0 or _selected >= _stickers.size():
		return
	var view := _view()
	var c := pos + _drag_offset
	_stickers[_selected]["x"] = clampf(c.x / view.x, 0, 1)
	_stickers[_selected]["y"] = clampf(c.y / view.y, 0, 1)
	var layer := _layer()
	if layer:
		layer.relayout()


func stage_release(_pos: Vector2) -> void:
	_dragging = false


func press_tool(key: String) -> void:
	if key != "clear":
		_reset_clear()
	var has_sel := _selected >= 0 and _selected < _stickers.size()
	match key:
		"bigger", "smaller":
			if has_sel:
				var d: Dictionary = _stickers[_selected]
				d["s"] = clampi(int(d["s"]) + (1 if key == "bigger" else -1), 1, TitleDecor.MAX_SCALE)
		"flip":
			if has_sel:
				_stickers[_selected]["f"] = not bool(_stickers[_selected]["f"])
		"front":
			if has_sel:
				var d = _stickers[_selected]
				_stickers.remove_at(_selected)
				_stickers.append(d)
				_selected = _stickers.size() - 1
		"delete":
			if has_sel:
				_stickers.remove_at(_selected)
				_selected = -1
		"clear":
			if not _clear_armed:
				_clear_armed = true
				_buttons["clear"].text = "Sure?"
				_say("Tap Sure? to remove every sticker")
				return
			_stickers.clear()
			_selected = -1
			_reset_clear()
		"backdrop":
			_backdrop = (_backdrop + 1) % TitleDecor.BACKDROPS.size()
			if host and host.has_method("set_backdrop"):
				host.set_backdrop(_backdrop)
		"tint":
			var i := TitleDecor.TINT_ORDER.find(_tint)
			_tint = str(TitleDecor.TINT_ORDER[(i + 1) % TitleDecor.TINT_ORDER.size()])
			if host and host.has_method("set_tint"):
				host.set_tint(_tint)
		"hero":
			var at := _hero_index()
			if at >= 0:
				_stickers.remove_at(at)
				_selected = -1
			else:
				_stickers.append({"id": TitleDecor.HERO, "x": 0.5, "y": 0.72, "s": 2, "f": false})
				_selected = _stickers.size() - 1
		"done":
			press_done()
			return
	Sfx.play(&"click")
	_refresh_stage()


func press_done() -> void:
	if _closing:
		return
	_closing = true
	SettingsManager.decor_stickers = TitleDecor.sanitize_stickers(_stickers)
	SettingsManager.decor_backdrop = _backdrop
	SettingsManager.decor_tint = _tint
	SettingsManager.decor_show_hero = _hero_index() >= 0
	SettingsManager.save_settings()
	_selected = -1
	_refresh_stage()
	if host and host.has_method("show_menu"):
		host.show_menu(true)
	Sfx.play(&"accept")
	print("✅ DecorateScreen: saved %d stickers" % SettingsManager.decor_stickers.size())
	closed.emit()
	queue_free()


# ------------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.index != 0:
			return
		if t.pressed:
			if _over_panels(t.position):
				return
			stage_press(t.position)
			get_viewport().set_input_as_handled()
		else:
			if _dragging:
				get_viewport().set_input_as_handled()
			stage_release(t.position)
	elif event is InputEventScreenDrag and _dragging:
		var dr := event as InputEventScreenDrag
		if dr.index == 0:
			stage_drag(dr.position)
			get_viewport().set_input_as_handled()


func _over_panels(pos: Vector2) -> bool:
	return _top.get_global_rect().has_point(pos) or _tray.get_global_rect().has_point(pos)


# --------------------------------------------------------------- building
func _build() -> void:
	_top = PanelContainer.new()
	_top.add_theme_stylebox_override("panel", DialogSystem.parchment_style(3, 8, 6))
	add_child(_top)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_top.add_child(col)
	_hint = _label("Pick a sticker below, then tap the screen", 15)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)
	_tools = HFlowContainer.new()
	_tools.alignment = FlowContainer.ALIGNMENT_CENTER
	_tools.add_theme_constant_override("h_separation", 4)
	_tools.add_theme_constant_override("v_separation", 4)
	col.add_child(_tools)
	for t in TOOLS:
		var b := _chip(str(t[1]), press_tool.bind(str(t[0])))
		_style_chip(b, t[0] == "done")
		_tools.add_child(b)
		_buttons[t[0]] = b

	_tray = PanelContainer.new()
	_tray.add_theme_stylebox_override("panel", DialogSystem.parchment_style(3, 8, 6))
	add_child(_tray)
	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", 4)
	_tray.add_child(tcol)
	_grid = GridContainer.new()
	_grid.columns = TRAY_PAGE
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	tcol.add_child(_grid)
	var pager := HBoxContainer.new()
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	pager.add_theme_constant_override("separation", 8)
	tcol.add_child(pager)
	var prev := _chip("<", func() -> void: _flip_page(-1))
	prev.custom_minimum_size = Vector2(44, 30)
	_style_chip(prev, false)
	pager.add_child(prev)
	_buttons["page_prev"] = prev
	_page_label = _label("1/1", 14)
	pager.add_child(_page_label)
	var next := _chip(">", func() -> void: _flip_page(1))
	next.custom_minimum_size = Vector2(44, 30)
	_style_chip(next, false)
	pager.add_child(next)
	_buttons["page_next"] = next


func _layout() -> void:
	if _top == null:
		return
	var view := _view()
	var portrait := view.y > view.x
	_grid.columns = 4 if portrait else TRAY_PAGE
	var w := minf(view.x - 16.0, 640.0)
	for p in [_top, _tray]:
		p.custom_minimum_size = Vector2(w, 0)
		p.reset_size()
		p.size = Vector2(w, p.get_combined_minimum_size().y)
	_top.position = Vector2((view.x - w) * 0.5, 6)
	_tray.position = Vector2((view.x - w) * 0.5, view.y - _tray.size.y - 6)


func _rebuild_tray() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		UiInputRouter.unbind(c)
		_grid.remove_child(c)
		c.queue_free()
	var ids := StickerCatalog.ids()
	_page = clampi(_page, 0, tray_page_count() - 1)
	for i in range(_page * TRAY_PAGE, mini((_page + 1) * TRAY_PAGE, ids.size())):
		var id := ids[i]
		var b := Button.new()
		b.set_meta("sticker_id", id)
		b.tooltip_text = StickerCatalog.display_name(id)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(52, 52)
		b.icon = StickerCatalog.texture(id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 40)
		var unlocked := StickerCatalog.is_unlocked(id)
		var tint := Color.WHITE if unlocked else Color(0.15, 0.12, 0.2, 0.85)
		for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(k, tint)
		if not unlocked:
			b.text = "?"
			b.add_theme_font_override("font", BODY_FONT)
			b.add_theme_font_size_override("font_size", 20)
			b.add_theme_color_override("font_color", GOLD)
		var on := id == _armed
		var box := _box(GOLD if on else Color(INK, 0.35), 3 if on else 1)
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(state, box)
		UiInputRouter.bind_button(b, func() -> void: arm(id), input_layer)
		_grid.add_child(b)
	_page_label.text = "%d/%d" % [_page + 1, tray_page_count()]
	_buttons["page_prev"].disabled = _page == 0
	_buttons["page_next"].disabled = _page >= tray_page_count() - 1


func _flip_page(step: int) -> void:
	_page = clampi(_page + step, 0, tray_page_count() - 1)
	_rebuild_tray()
	Sfx.play(&"click")


func _refresh_stage() -> void:
	var layer := _layer()
	if layer:
		layer.show_stickers(_stickers, _selected)
	var has_sel := _selected >= 0
	for k in ["bigger", "smaller", "flip", "front", "delete"]:
		_buttons[k].disabled = not has_sel
	_buttons["hero"].text = "Hero off" if _hero_index() >= 0 else "Hero"


func _reset_clear() -> void:
	if _clear_armed:
		_clear_armed = false
		_buttons["clear"].text = "Clear all"


func _hero_index() -> int:
	for i in _stickers.size():
		if _stickers[i]["id"] == TitleDecor.HERO:
			return i
	return -1


func _layer() -> TitleDecorLayer:
	return host.get("decor_layer") if host else null


func _view() -> Vector2:
	return get_viewport().get_visible_rect().size


func _say(text: String) -> void:
	if _hint:
		_hint.text = text


# ----------------------------------------------------------------- widgets
func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", BODY_FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	return l


func _box(border: Color, width: int, bg: Color = PAPER) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(4)
	return box


func _chip(text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_override("font", BODY_FONT)
	b.add_theme_font_size_override("font_size", 14)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, INK if k != "font_disabled_color" else Color(INK, 0.4))
	UiInputRouter.bind_button(b, handler, input_layer)
	return b


func _style_chip(b: Button, on: bool) -> void:
	var box := _box(GOLD if on else Color(INK, 0.5), 3 if on else 1, Color(1, 0.93, 0.7, 1) if on else PAPER)
	box.set_content_margin(SIDE_LEFT, 8)
	box.set_content_margin(SIDE_RIGHT, 8)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, box)
