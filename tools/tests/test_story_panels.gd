extends Node
## Story overhaul: the picture-plus-text scene panel.
##   Godot --headless --path <copy> res://tools/tests/test_story_panels.tscn
## - every picture in StoryPanels loads, with its characters
## - at 360x720 portrait and 640x480 landscape the picture fits the view and
##   never meets the dialog bar
## - Vale-talk pictures sit inside the picture, over the speaker
## - the picture hides while a speech card is open

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	await _test_every_panel()
	await _test_layout(Vector2i(360, 720), "portrait 360x720")
	await _test_layout(Vector2i(640, 480), "landscape 640x480")
	await _test_bubble_and_speech()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _test_every_panel() -> void:
	var panel := StoryScenePanel.new()
	add_child(panel)
	await _frames(1)
	var bad: Array = []
	for id in StoryPanels.PANELS:
		var data: Dictionary = StoryPanels.get_panel(id)
		await panel.show_panel(id, data)
		if panel._bg.texture == null or panel.actor_ids().size() != (data.actors as Array).size():
			bad.append(id)
	_check("every picture loads with all its characters", bad.is_empty(), str(bad))
	var auto := StoryPanels.auto("dunmire", "hesk")
	await panel.show_panel("auto:hesk", auto)
	_check("a talk's automatic picture shows the speaker and the hero",
		panel.actor_ids().has("hesk") and panel.actor_ids().has("hero"), str(panel.actor_ids()))
	panel.queue_free()
	await _frames(1)


func _test_layout(size: Vector2i, label: String) -> void:
	get_window().size = size
	get_tree().root.content_scale_size = size
	await _frames(3)
	DialogSystem.show_conversation("Grandma Hesk", null, 1, func(): pass)
	DialogSystem.set_conversation_line("(Hesk shows you the seed jar. Empty.)")
	DialogSystem.set_choices([{"id": "next", "label": "Next"}], func(_id): pass)
	var panel := StoryScenePanel.new()
	add_child(panel)
	await panel.show_panel("p_hesk", StoryPanels.get_panel("p_hesk"))
	await _frames(20)
	var view := get_viewport().get_visible_rect().size
	var pic := panel.picture_rect()
	var bar := DialogSystem.bar_rect_for(view)
	_check("%s: the picture is inside the view" % label,
		pic.position.x >= 0 and pic.end.x <= view.x and pic.position.y >= 0, "%s in %s" % [pic, view])
	_check("%s: the picture never meets the text bar" % label, pic.end.y <= bar.position.y, "%s vs bar %s" % [pic, bar])
	_check("%s: the picture is big enough to read" % label, pic.size.x >= 0.8 * minf(view.x - 24.0, 336.0),
		"%s view %s bar %s" % [pic.size, view, bar])
	_check("%s: the picture shows" % label, panel.is_shown())
	panel.queue_free()
	DialogSystem.close()
	await _frames(2)


func _test_bubble_and_speech() -> void:
	var panel := StoryScenePanel.new()
	add_child(panel)
	await panel.show_panel("p_hesk", StoryPanels.get_panel("p_hesk"))
	panel.set_bubble(["seed", "no"], "hesk")
	await _frames(2)
	_check("Vale-talk pictures show in the picture", panel.bubble_count() == 2)
	var hesk: Node2D = panel._actor_nodes.get("hesk")
	var b := Rect2(panel._bubble.position, panel._bubble.size)
	_check("the bubble sits over the speaker", hesk != null and b.end.y <= hesk.position.y
		and absf(b.get_center().x - hesk.position.x) < 40.0, "%s vs %s" % [b, hesk.position if hesk else Vector2.ZERO])
	panel.set_bubble([], "")
	_check("the bubble clears", panel.bubble_count() == 0)
	WordTracker.speech_challenge_active = true
	await _frames(30)
	_check("the picture hides under a speech card", not panel.is_shown() and panel._frame.modulate.a < 0.05)
	WordTracker.speech_challenge_active = false
	await _frames(30)
	_check("and comes back after", panel.is_shown() and panel._frame.modulate.a > 0.95)
	panel.queue_free()
