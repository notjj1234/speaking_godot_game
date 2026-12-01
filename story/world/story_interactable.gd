## Anything in a story level you walk up to and use (interact key / touch
## button): a rest fire, a sign to read aloud, the well, a door. Runs its
## StoryLines script through the level's StoryConversation. Built in code:
## a prop sprite (Props.png or StoryProps.png frame), a blocker, a badge.
class_name StoryInteractable
extends Node2D

const PROPS := "res://props/Sprites/Props.png"

@export var script_id := "rest"
@export var verb := "Use"
## Prop sheet and frame (16x3 cells of 64 px, offset (0, -16)); -1 = none.
@export_file("*.png") var sheet := PROPS
@export var frame := -1
@export var block_size := Vector2(24, 14)
@export var badge_icon := ""
@export var badge_word := ""

var _in_range := false
var _prompt: Label
var badge: JobBadge


func _ready() -> void:
	y_sort_enabled = true
	if frame >= 0 and ResourceLoader.exists(sheet):
		var s := Sprite2D.new()
		s.texture = load(sheet)
		s.hframes = 16
		s.vframes = 3
		s.frame = frame
		s.offset = Vector2(0, -16)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
	if block_size != Vector2.ZERO:
		var body := StaticBody2D.new()
		body.collision_layer = 16
		body.collision_mask = 0
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = block_size
		cs.shape = r
		body.add_child(cs)
		add_child(body)
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 4
	var ac := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 30.0
	ac.shape = c
	area.add_child(ac)
	add_child(area)
	area.area_entered.connect(func(_a): _set_range(true))
	area.area_exited.connect(func(_a): _set_range(false))
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 12)
	_prompt.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.position = Vector2(-40, -58)
	_prompt.custom_minimum_size = Vector2(80, 0)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.visible = false
	add_child(_prompt)
	if badge_icon != "":
		badge = JobBadge.make(StoryWords.icon(badge_icon), badge_word, -64.0)
		add_child(badge)


func _exit_tree() -> void:
	if PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.disconnect(player_interact)


func _set_range(on: bool) -> void:
	_in_range = on
	if on and not PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.connect(player_interact)
	elif not on and PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.disconnect(player_interact)
	_show_prompt(on)


func _show_prompt(on: bool) -> void:
	_prompt.text = CampFire.prompt_text(verb)
	_prompt.visible = on and not PlayerManager.dialog_open
	for node in get_tree().get_nodes_in_group("touch_controls"):
		if node.has_method("set_talk_prompt"):
			node.set_talk_prompt(on, verb)


func player_interact() -> void:
	if PlayerManager.dialog_open or not _in_range:
		return
	var conv := get_tree().get_first_node_in_group("camp_conversation")
	if conv == null:
		return
	_show_prompt(false)
	if conv.has_method("run_script"):
		conv.run_script(script_id, null, func(): _show_prompt(_in_range))
	else:
		conv.start(script_id, null, 1, func(): _show_prompt(_in_range))
