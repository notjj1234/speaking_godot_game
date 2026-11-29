extends Node2D
## Female NPCs at camp: hero-style sheets (the hero grid, baked looks) with
## generated portraits; Mira the Tailor opens the look screen.
##   Godot --headless --path <copy> res://tools/tests/test_npcs_female.tscn

const IDS := ["tailor", "collector", "scout", "bard"]
const NAMES := {"tailor": "Mira", "collector": "Pip", "scout": "Wren", "bard": "Lyra"}
const SCENE := "res://npc/npc_hero_style.tscn"
const CAMP := "res://levels/endless_horde/camp/camp.tscn"

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _frames(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_test_resources()
	await _test_scene()
	_test_camp()
	await _test_tailor()
	await _test_dialog()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _res(id: String) -> NPCResource:
	return load("res://npc/00_npcs/camp_%s.tres" % id) as NPCResource


## The neutral portrait (frame 0) is the sheet's frame 0 head and shoulders
## (crop 16,3 - 48,46) at 3x, placed at (2, 17) on the card (make_npcs.py):
## pixels that differ where the sheet is solid.
func _portrait_mismatch(r: NPCResource) -> int:
	if r.sprite == null or r.portrait == null:
		return -1
	var sheet: Image = r.sprite.get_image()
	var card: Image = r.portrait.get_image()
	var bad := 0
	for y in range(3, 46):
		for x in range(16, 48):
			var s: Color = sheet.get_pixel(x, y)
			if s.a8 < 255:
				continue
			var p: Color = card.get_pixel(2 + (x - 16) * 3 + 1, 17 + (y - 3) * 3 + 1)
			if p.to_rgba32() != s.to_rgba32():
				bad += 1
	return bad


func _test_resources() -> void:
	for id in IDS:
		var r := _res(id)
		_check("%s: resource loads" % id, r != null)
		if r == null:
			continue
		_check("%s: is called %s" % [id, NAMES[id]], r.npc_name.begins_with(NAMES[id]), r.npc_name)
		_check("%s: sheet is the hero grid (1024x192)" % id, r.sprite != null and r.sprite.get_size() == Vector2(1024, 192),
			str(r.sprite.get_size()) if r.sprite else "none")
		_check("%s: portrait is 4 frames of 100x148" % id, r.portrait != null and r.portrait.get_size() == Vector2(400, 148)
			and r.portrait_hframes == 4)
		_check("%s: has something to say" % id, r.conversation_id != "" or r.dialog_lines.size() >= 2)
		for line in r.dialog_lines:
			var ascii := true
			for ch in line:
				ascii = ascii and ch.unicode_at(0) < 128
			_check("%s: line is ASCII" % id, ascii, line)
		_check("%s: portrait shows the same girl as the sheet" % id, _portrait_mismatch(r) == 0,
			"%d pixels differ" % _portrait_mismatch(r))
	var tailor := _res("tailor")
	_check("tailor: uses a camp conversation", tailor != null and tailor.conversation_id == "tailor")
	_check("tailor: the conversation exists", not CampLines.npc("tailor").is_empty())


func _test_scene() -> void:
	var packed := load(SCENE) as PackedScene
	_check("scene: npc_hero_style exists", packed != null)
	if packed == null:
		return
	var npc := packed.instantiate() as NPC
	npc.npc_resource = _res("bard")
	add_child(npc)
	await _frames()
	var sprite: Sprite2D = npc.get_node("Sprite2D")
	_check("scene: 16x3 grid", sprite.hframes == 16 and sprite.vframes == 3)
	_check("scene: shows the NPC's sheet", sprite.texture == _res("bard").sprite)
	var anim: AnimationPlayer = npc.get_node("AnimationPlayer")
	for a in ["idle_down", "idle_up", "idle_side", "walk_down", "walk_up", "walk_side"]:
		_check("scene: has %s" % a, anim.has_animation(a))
	# Walks go there and back (like the hero), never jumping from the last frame to the first.
	for a in ["walk_down", "walk_up", "walk_side"]:
		var vals: Array = []
		if anim.has_animation(a):
			var an := anim.get_animation(a)
			for k in an.track_get_key_count(0):
				vals.append(int(an.track_get_key_value(0, k)))
		var smooth := vals.size() >= 4
		for i in vals.size():
			if absi(vals[i] - vals[(i + 1) % vals.size()]) > 1:
				smooth = false
		_check("scene: %s never jumps (no limp)" % a, smooth, str(vals))
	npc.state = "walk"
	npc.direction_name = "up"
	npc.update_animation()
	await get_tree().create_timer(0.2, true, false, true).timeout
	_check("scene: walking up uses the hero's up frames", sprite.frame in [13, 14, 15, 16], str(sprite.frame))
	npc.queue_free()
	await _frames()


func _test_camp() -> void:
	var state := (load(CAMP) as PackedScene).get_state()
	var found := {}
	for i in state.get_node_count():
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == "npc_resource":
				var r = state.get_node_property_value(i, p)
				if r is NPCResource:
					found[r.resource_path] = true
	for id in IDS:
		_check("camp: %s is there" % id, found.has("res://npc/00_npcs/camp_%s.tres" % id))


func _test_tailor() -> void:
	var camp := (load(CAMP) as PackedScene).instantiate()
	add_child(camp)
	await _frames(3)
	var conv: CampConversation = camp.get_node("CampConversation")
	var tailor := _res("tailor")
	conv.start("tailor", tailor.portrait, tailor.portrait_hframes, func() -> void: pass)
	await _frames(2)
	_check("tailor: the conversation is open", conv.is_active())
	conv.choose("look")
	await _frames(4)
	var screen := get_tree().get_first_node_in_group("look_screen") as LookScreen
	_check("tailor: New look opens the look screen", screen != null)
	if screen:
		_check("tailor: it is the mirror screen, not first play", not screen.first_time)
		screen.press_done()
		await _frames(3)
	DialogSystem.close()
	camp.queue_free()
	get_tree().paused = false
	await _frames(3)


func _test_dialog() -> void:
	var packed := load(SCENE) as PackedScene
	var npc := packed.instantiate() as NPC
	npc.npc_resource = _res("collector")
	add_child(npc)
	await _frames()
	npc.player_interact()
	await _frames(2)
	_check("collector: talking opens her lines", DialogSystem.is_open)
	DialogSystem.close()
	npc.queue_free()
	await _frames(2)
