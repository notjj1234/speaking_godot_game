## Vale-talk and picture hints: a row of word icons in a parchment bubble
## above the dialog bar, so a line can be "read" without English.
class_name StoryPictureBubble
extends CanvasLayer

const ICON_PX := 48.0

var _panel: PanelContainer
var _row: HBoxContainer


func _init() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", DialogSystemNode.parchment_style(3, 14, 8))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	_panel.add_child(_row)
	get_viewport().size_changed.connect(_fit)


func show_icons(ids: Array) -> void:
	if _row == null:
		await ready
	for c in _row.get_children():
		c.queue_free()
	for id in ids:
		var t := TextureRect.new()
		t.texture = StoryWords.icon(str(id))
		t.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(t)
	_fit.call_deferred()


func icon_count() -> int:
	return _row.get_child_count() if _row else 0


func _fit() -> void:
	if _panel == null:
		return
	var view := get_viewport().get_visible_rect().size
	_panel.reset_size()
	var s := _panel.get_combined_minimum_size()
	_panel.position = Vector2((view.x - s.x) * 0.5, view.y * 0.36 - s.y * 0.5)
