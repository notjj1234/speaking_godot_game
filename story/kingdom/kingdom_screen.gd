## The Kingdom board (docs/story_mode/PLAN.md §3, milestone 8): every
## building with its picture, cost, settlers needed and what it does. "Build"
## asks for the building's order phrase (StorySpeechRunner, any tier; tiles
## if needed), then pays and raises it. Pauses the world, modal router layer,
## scrolls, fits 360 px.
class_name KingdomScreen
extends CanvasLayer

signal closed

const MAX_W := 520.0

var _layer_id := 0
var _was_paused := false
var _box: VBoxContainer
var _status: Label
var _close: Button
var _buttons: Array = []
var runner: StorySpeechRunner


static func open(tree: SceneTree) -> KingdomScreen:
	var s := KingdomScreen.new()
	tree.root.add_child(s)
	return s


func _init() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_to_group("quest_log")
	add_to_group("kingdom_screen")
	_was_paused = get_tree().paused
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", DialogSystemNode.parchment_style(3, 10, 12))
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := _label(StoryKingdom.summary(), 16)
	title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_close = _button("Close", Vector2(80, 44))
	top.add_child(_close)
	_status = _label("Say the order to build. Coins: %d" % PlayerManager.bonfire_points, 14)
	col.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_box)
	_layer_id = UiInputRouter.push_layer(&"kingdom", self)
	UiInputRouter.bind_button(_close, close, _layer_id)
	_fill()
	get_viewport().size_changed.connect(_fit)
	_fit()


func close() -> void:
	if runner and runner.is_busy():
		return
	if _layer_id != 0:
		UiInputRouter.pop_layer(_layer_id)
		_layer_id = 0
	get_tree().paused = _was_paused
	for b in get_tree().get_nodes_in_group("story_building"):
		b.refresh()
	closed.emit()
	queue_free()


func build_button(id: String) -> Button:
	for b in _buttons:
		if b.get_meta("building", "") == id:
			return b
	return null


func _fill() -> void:
	for b in _buttons:
		UiInputRouter.unbind(b)
	_buttons.clear()
	for c in _box.get_children():
		c.queue_free()
	for id in StoryKingdom.ORDER:
		var d: Dictionary = StoryKingdom.BUILDINGS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var t := TextureRect.new()
		t.texture = StoryWords.icon(str(d.icon))
		t.custom_minimum_size = Vector2(40, 40)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(t)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(_label("%s - %d coins, %d settlers" % [d.name, int(d.cost), int(d.needs)], 14))
		info.add_child(_label(str(d.perk), 12))
		row.add_child(info)
		var built := StoryKingdom.has_building(id)
		var b := _button("Built" if built else "Build", Vector2(76, 44))
		b.disabled = built or StoryKingdom.refusal(id) != ""
		b.set_meta("building", id)
		row.add_child(b)
		_box.add_child(row)
		_buttons.append(b)
		var bid: String = id
		UiInputRouter.bind_button(b, func(): _on_build(bid), _layer_id)
	(get_node("Panel").find_child("Title", true, false) as Label).text = StoryKingdom.summary()


func _on_build(id: String) -> void:
	var why := StoryKingdom.refusal(id)
	if why != "":
		_status.text = why
		return
	if runner == null:
		runner = StorySpeechRunner.new()
		add_child(runner)
	if runner.is_busy():
		return
	runner.run(str(StoryKingdom.BUILDINGS[id].word), {"min_tier": 0, "heading": "Give the order", "cancellable": true})
	var res: Dictionary = await runner.finished
	if bool(res.get("cancelled", false)):
		return
	if bool(res.get("passed", false)) and StoryKingdom.build(id):
		_status.text = "The %s is built! Coins: %d" % [StoryKingdom.BUILDINGS[id].name, PlayerManager.bonfire_points]
		var sfx := get_node_or_null("/root/Sfx")
		if sfx:
			sfx.play(&"victory")
	else:
		_status.text = "The builders did not understand. Try again!"
	_fill()


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	return l


func _button(text: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.38))
	b.add_theme_stylebox_override("normal", DialogSystemNode.parchment_style(2, 6, 6))
	b.add_theme_stylebox_override("hover", DialogSystemNode.parchment_style(2, 6, 6))
	b.add_theme_stylebox_override("pressed", DialogSystemNode.parchment_style(3, 6, 6))
	b.add_theme_stylebox_override("disabled", DialogSystemNode.parchment_style(2, 6, 6, Color(0.9, 0.88, 0.82)))
	return b


func _fit() -> void:
	var panel := get_node("Panel") as PanelContainer
	var view := get_viewport().get_visible_rect().size
	var w := minf(view.x - 24.0, MAX_W)
	var h := view.y - 80.0
	panel.custom_minimum_size = Vector2(w, h)
	panel.size = Vector2(w, h)
	panel.position = Vector2((view.x - w) * 0.5, 40.0)
