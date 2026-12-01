## A full-screen title card ("Chapter 1: The Road to Market"), faded in and
## out over the paused world. Tap or wait to continue. With a picture id
## (story/panels/bg_<id>.png) the chapter's scene shows, dimmed, behind it.
class_name StoryCard
extends CanvasLayer

const HOLD_SEC := 2.2

var _done := false


static func show_card(host: Node, text: String, sub: String = "", picture: String = "") -> void:
	var card := StoryCard.new()
	host.get_tree().root.add_child(card)
	await card._play(text, sub, picture)


func _init() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS


func _play(text: String, sub: String, picture: String = "") -> void:
	add_to_group("story_card")
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.03, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var path := StoryPanels.bg_path(picture) if picture != "" else ""
	if path != "" and ResourceLoader.exists(path):
		var pic := TextureRect.new()
		pic.texture = load(path)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.modulate = Color(0.55, 0.55, 0.6)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(pic)
		bg.color = Color(0.05, 0.04, 0.03, 1.0)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	bg.add_child(box)
	var crown := TextureRect.new()
	crown.texture = StoryWords.icon("crown")
	crown.custom_minimum_size = Vector2(64, 64)
	crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(crown)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.8))
	box.add_child(label)
	if sub != "":
		var s := Label.new()
		s.text = sub
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add_theme_font_size_override("font_size", 16)
		s.add_theme_color_override("font_color", Color(0.85, 0.8, 0.65))
		box.add_child(s)
	var view := get_viewport().get_visible_rect().size
	box.custom_minimum_size = Vector2(minf(view.x - 32.0, 520.0), 0)
	box.position = (view - box.get_combined_minimum_size()) * 0.5
	var id := UiInputRouter.push_layer(&"story_card", self)
	UiInputRouter.bind(bg, func(): _done = true, id)
	bg.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(bg, "modulate:a", 1.0, 0.4)
	await t.finished
	var timer := get_tree().create_timer(HOLD_SEC, true, false, true)
	while not _done and timer.time_left > 0.0:
		await get_tree().process_frame
	t = create_tween()
	t.tween_property(bg, "modulate:a", 0.0, 0.35)
	await t.finished
	UiInputRouter.pop_layer(id)
	queue_free()
