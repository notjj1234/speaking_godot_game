## Story mode's "say it" card (docs/story_mode/PLAN.md §4): a big picture,
## the phrase (each word turns green once heard), what was heard, tries,
## Listen / Speak, picture word tiles, Easier / Harder, and developer typing.
## Built in code; all taps go through UiInputRouter on its own modal layer.
## Fits a 360-wide view. Owned and driven by StorySpeechRunner.
class_name StorySpeechPanel
extends CanvasLayer

signal tile_picked(text: String)
signal listen_pressed
signal speak_pressed
signal typed_submitted(text: String)
signal tier_nudged(delta: int)
signal cancel_pressed

const LAYER := 9
const MAX_W := 460.0
const MARGIN := 12.0
const TOP := 56.0
const ICON_PX := 72.0
const GOOD := Color(0.13, 0.5, 0.16)
const MUTED := Color(0.45, 0.4, 0.32)

var target_text := ""
var _card: PanelContainer
var _heading: Label
var _tier_label: Label
var _icon: TextureRect
var _target: RichTextLabel
var _heard: RichTextLabel
var _status: Label
var _tools: HBoxContainer
var _listen_btn: Button
var _speak_btn: Button
var _easier_btn: Button
var _harder_btn: Button
var _cancel_btn: Button
var _tiles: HFlowContainer
var _typed_row: HBoxContainer
var _typed: LineEdit
var _layer_id := 0
var _tile_buttons: Array = []


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build()
	_layer_id = UiInputRouter.push_layer(&"story_speech", self)
	for pair in [[_listen_btn, func(): listen_pressed.emit()], [_speak_btn, func(): speak_pressed.emit()],
			[_easier_btn, func(): tier_nudged.emit(-1)], [_harder_btn, func(): tier_nudged.emit(1)],
			[_cancel_btn, func(): cancel_pressed.emit()]]:
		UiInputRouter.bind_button(pair[0], pair[1], _layer_id)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _exit_tree() -> void:
	if _layer_id != 0:
		UiInputRouter.pop_layer(_layer_id)
		_layer_id = 0


## Shows a phrase. `tier` is shown as a small T0..T3 tag.
func open(text: String, icon: Texture2D, heading: String, tier: int) -> void:
	target_text = text
	_heading.text = heading
	_tier_label.text = "T%d" % tier
	_icon.texture = icon
	_icon.visible = icon != null
	_render_target(PackedByteArray())
	_heard.text = ""
	_status.text = ""


func set_heard(heard: String, label: String = "Hearing:") -> void:
	if heard.strip_edges().is_empty():
		_heard.text = ""
		return
	var words := _words(heard)
	var target_words := _words(target_text)
	var hits := PhoneticMatcher.match_words(words, target_words)
	var heard_hits: Array = hits.get("heard_hits", [])
	var parts: Array = []
	for i in words.size():
		var w := _bb(words[i])
		var hit: bool = i < heard_hits.size() and bool(heard_hits[i])
		parts.append("[color=#%s]%s[/color]" % [(GOOD if hit else MUTED).to_html(false), w])
	_heard.text = "[color=#%s]%s[/color] %s" % [MUTED.to_html(false), label, " ".join(parts)]
	var target_hits: Array = hits.get("target_hits", [])
	var mask := PackedByteArray()
	for h in target_hits:
		mask.append(1 if h else 0)
	_render_target(mask)


func set_status(text: String, good: bool = false) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", GOOD if good else DialogSystemNode.SAY_MISS)


func set_tries(left: int, total: int) -> void:
	if _status.text.is_empty():
		_status.add_theme_color_override("font_color", MUTED)
		_status.text = "Tries: %s" % ("o".repeat(left) + ".".repeat(maxi(total - left, 0)))


func set_tools(listen: bool, speak: bool, typed: bool, nudge: bool, cancel: bool) -> void:
	_listen_btn.visible = listen
	_speak_btn.visible = speak
	_easier_btn.visible = nudge
	_harder_btn.visible = nudge
	_cancel_btn.visible = cancel
	_typed_row.visible = typed


func set_listening(on: bool) -> void:
	_speak_btn.text = "Listening..." if on else "Speak"
	_speak_btn.disabled = on


## Picture tiles: [{text, icon}]. [] hides them.
func set_tiles(options: Array) -> void:
	for b in _tile_buttons:
		UiInputRouter.unbind(b)
		b.queue_free()
	_tile_buttons.clear()
	for opt in options:
		var b := Button.new()
		b.text = str(opt.get("text", ""))
		b.icon = opt.get("icon")
		b.expand_icon = false
		b.custom_minimum_size = Vector2(96, 48)
		b.add_theme_stylebox_override("normal", DialogSystemNode.parchment_style(2, 6, 6))
		b.add_theme_stylebox_override("hover", DialogSystemNode.parchment_style(2, 6, 6))
		b.add_theme_stylebox_override("pressed", DialogSystemNode.parchment_style(3, 6, 6, Color(0.9, 0.95, 0.85)))
		b.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
		b.add_theme_font_size_override("font_size", 15)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_tiles.add_child(b)
		_tile_buttons.append(b)
		var text := b.text
		UiInputRouter.bind_button(b, func(): tile_picked.emit(text), _layer_id)
	_tiles.visible = not options.is_empty()


func tile_texts() -> Array:
	return _tile_buttons.map(func(b): return b.text)


func tile_button(text: String) -> Button:
	for b in _tile_buttons:
		if b.text == text:
			return b
	return null


func card_rect() -> Rect2:
	return _card.get_global_rect() if _card else Rect2()


# --- building ------------------------------------------------------------------

func _build() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", DialogSystemNode.parchment_style(3, 10, 12))
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_card.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)
	_heading = _label("Say it!", 15)
	_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	_heading.clip_text = true
	_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_heading.custom_minimum_size = Vector2(60, 0)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_heading)
	_tier_label = _label("T0", 13)
	_tier_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tier_label.add_theme_color_override("font_color", MUTED)
	top.add_child(_tier_label)
	_easier_btn = _button("Easier", 13, Vector2(64, 44))
	top.add_child(_easier_btn)
	_harder_btn = _button("Harder", 13, Vector2(64, 44))
	top.add_child(_harder_btn)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	col.add_child(mid)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mid.add_child(_icon)
	_target = _rich(26)
	_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_child(_target)

	_heard = _rich(15)
	col.add_child(_heard)
	_status = _label("", 15)
	col.add_child(_status)

	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 8)
	col.add_child(_tools)
	_listen_btn = _button("Listen", 16, Vector2(96, 44))
	_listen_btn.icon = StoryWords.icon("listen")
	_tools.add_child(_listen_btn)
	_speak_btn = _button("Speak", 16, Vector2(96, 44))
	_speak_btn.icon = StoryWords.icon("speak")
	_tools.add_child(_speak_btn)
	_cancel_btn = _button("Back", 16, Vector2(80, 44))
	_tools.add_child(_cancel_btn)

	_tiles = HFlowContainer.new()
	_tiles.add_theme_constant_override("h_separation", 6)
	_tiles.add_theme_constant_override("v_separation", 6)
	_tiles.visible = false
	col.add_child(_tiles)

	_typed_row = HBoxContainer.new()
	_typed_row.visible = false
	col.add_child(_typed_row)
	_typed = LineEdit.new()
	_typed.placeholder_text = "Type (developer mode)"
	_typed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_typed.text_submitted.connect(func(t): _submit_typed(t))
	_typed_row.add_child(_typed)
	var ok := _button("OK", 15, Vector2(52, 40))
	_typed_row.add_child(ok)
	UiInputRouter.bind_button(ok, func(): _submit_typed(_typed.text))


func _submit_typed(t: String) -> void:
	if t.strip_edges().is_empty():
		return
	_typed.text = ""
	typed_submitted.emit(t)


func _fit() -> void:
	if _card == null:
		return
	var view := get_viewport().get_visible_rect().size
	var w := minf(view.x - MARGIN * 2.0, MAX_W)
	_card.custom_minimum_size = Vector2(w, 0)
	_card.size = Vector2(w, 0)
	_card.reset_size()
	_card.position = Vector2((view.x - w) * 0.5, TOP)
	_icon.custom_minimum_size = Vector2.ONE * (ICON_PX if view.x >= 420 else 56.0)


func _render_target(mask: PackedByteArray) -> void:
	var words := _words(target_text)
	var parts: Array = []
	for i in words.size():
		var hit := i < mask.size() and mask[i] == 1
		parts.append(("[color=#%s]%s[/color]" % [GOOD.to_html(false), _bb(words[i])]) if hit else _bb(words[i]))
	_target.text = "[b]%s[/b]" % " ".join(parts)


func _words(text: String) -> PackedStringArray:
	return text.strip_edges().split(" ", false)


func _bb(t: String) -> String:
	return t.replace("[", "(").replace("]", ")")


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _rich(size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", DialogSystemNode.SAY_INK)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _button(text: String, size: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_stylebox_override("normal", DialogSystemNode.parchment_style(2, 6, 6))
	b.add_theme_stylebox_override("hover", DialogSystemNode.parchment_style(2, 6, 6))
	b.add_theme_stylebox_override("pressed", DialogSystemNode.parchment_style(3, 6, 6, Color(0.9, 0.95, 0.85)))
	b.add_theme_stylebox_override("disabled", DialogSystemNode.parchment_style(2, 6, 6, Color(0.9, 0.88, 0.82)))
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return b
