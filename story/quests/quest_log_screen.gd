## The quest log (from the story HUD's Quests button): active quests with
## their current step, finished ones, the party, the kingdom and the words
## learned (with pictures). Pauses the world; modal router layer; scrolls;
## fits 360 px.
class_name QuestLogScreen
extends CanvasLayer

const MAX_W := 520.0

var _layer_id := 0
var _was_paused := false
var _close: Button
var _box: VBoxContainer


static func open(tree: SceneTree) -> QuestLogScreen:
	if is_open(tree):
		return null
	var s := QuestLogScreen.new()
	tree.root.add_child(s)
	return s


static func is_open(tree: SceneTree) -> bool:
	return not tree.get_nodes_in_group("quest_log").is_empty()


func _init() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_to_group("quest_log")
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
	var title := _label(StoryChapters.title(StoryState.chapter), 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_close = Button.new()
	_close.text = "Close"
	_close.custom_minimum_size = Vector2(80, 44)
	_close.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	_close.add_theme_stylebox_override("normal", DialogSystemNode.parchment_style(2, 6, 6))
	_close.add_theme_stylebox_override("hover", DialogSystemNode.parchment_style(2, 6, 6))
	_close.add_theme_stylebox_override("pressed", DialogSystemNode.parchment_style(3, 6, 6))
	top.add_child(_close)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_box)
	_fill()
	_layer_id = UiInputRouter.push_layer(&"quest_log", self)
	UiInputRouter.bind_button(_close, close, _layer_id)
	get_viewport().size_changed.connect(_fit)
	_fit()


func close() -> void:
	if _layer_id != 0:
		UiInputRouter.pop_layer(_layer_id)
		_layer_id = 0
	get_tree().paused = _was_paused
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _fill() -> void:
	_box.add_child(_section("Quests"))
	var active := StoryQuests.active_ids()
	if active.is_empty():
		_box.add_child(_label("No quests right now. Talk to people!", 14))
	for id in active:
		var q: Dictionary = StoryQuests.QUESTS[id]
		_box.add_child(_entry(str(q.icon), ("* " if bool(q.get("main", false)) else "") + str(q.title),
			str(StoryQuests.current_step_data(id).get("text", ""))))
	var done := StoryQuests.done_ids()
	if not done.is_empty():
		_box.add_child(_section("Done"))
		_box.add_child(_label(", ".join(done.map(func(id): return StoryQuests.title(id))), 13))
	_box.add_child(_section("Party"))
	for m in StoryState.party:
		_box.add_child(_label("%s  Lv %d  HP %d/%d" % [StoryParty.display_name(str(m.id)), int(m.level),
			int(m.hp), int(m.max_hp)], 14))
	if StoryKingdom.founded():
		_box.add_child(_section("Kingdom"))
		_box.add_child(_label(StoryKingdom.summary(), 14))
	var learned := StoryCurriculum.learned()
	_box.add_child(_section("Words you can say: %d   (level T%d)" % [learned.size(), StoryState.tier_pref]))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	for id in learned:
		var t := TextureRect.new()
		t.texture = StoryWords.icon(id)
		t.custom_minimum_size = Vector2(32, 32)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.tooltip_text = StoryWords.display(id, 0)
		flow.add_child(t)
	_box.add_child(flow)


func _entry(icon: String, title: String, text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var t := TextureRect.new()
	t.texture = StoryWords.icon(icon)
	t.custom_minimum_size = Vector2(40, 40)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(t)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_label(title, 15))
	col.add_child(_label(text, 13))
	row.add_child(col)
	return row


func _section(text: String) -> Label:
	var l := _label(text, 15)
	l.add_theme_color_override("font_color", Color(0.45, 0.25, 0.08))
	return l


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	return l


func _fit() -> void:
	var panel := get_node("Panel") as PanelContainer
	var view := get_viewport().get_visible_rect().size
	var w := minf(view.x - 24.0, MAX_W)
	var h := view.y - 80.0
	panel.custom_minimum_size = Vector2(w, h)
	panel.size = Vector2(w, h)
	panel.position = Vector2((view.x - w) * 0.5, 40.0)
