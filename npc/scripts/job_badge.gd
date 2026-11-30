class_name JobBadge
extends Node2D
## A camp helper's job at a glance (players couldn't tell what the camp NPCs
## do): a small icon on a parchment disc over the head, always shown, and the
## job word under it ("Weapons"), shown while the player is near or while the
## camp's guided walk points at it (reveal). Hidden while a dialog is open.
## Icons come from tools/art/make_job_icons.py (npc/sprites/job_icons/).

const WORD_RADIUS := 80.0
const DISC_RADIUS := 12.0
const BOB_PX := 1.5
const BOB_HZ := 1.1
const PARCHMENT := Color(0.98, 0.96, 0.9, 1)
const INK := Color(0.08, 0.04, 0.09, 1)
const WORD_WIDTH := 120.0

var icon: Texture2D
var word := ""
var _base_y := 0.0
var _revealed := false
var _time := 0.0
var _label: Label


static func make(icon_texture: Texture2D, job_word: String, height: float) -> JobBadge:
	var badge := JobBadge.new()
	badge.name = "JobBadge"
	badge.icon = icon_texture
	badge.word = job_word
	badge._base_y = height
	badge.position = Vector2(0, height)
	return badge


func _ready() -> void:
	z_index = 30
	var sprite := Sprite2D.new()
	sprite.name = "Icon"
	sprite.texture = icon
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	_label = Label.new()
	_label.name = "Word"
	_label.text = word
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.size = Vector2(WORD_WIDTH, 14)
	_label.position = Vector2(-WORD_WIDTH * 0.5, DISC_RADIUS + 1.0)
	var bold := load("res://gui/fonts/Abaddon Bold.ttf")
	if bold:
		_label.add_theme_font_override("font", bold)
	_label.add_theme_font_size_override("font_size", 10)
	_label.add_theme_color_override("font_color", Color(1, 0.97, 0.86, 1))
	_label.add_theme_color_override("font_outline_color", INK)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	_label.visible = false


func _draw() -> void:
	draw_circle(Vector2.ZERO, DISC_RADIUS + 1.0, INK)
	draw_circle(Vector2.ZERO, DISC_RADIUS, PARCHMENT)


func _process(delta: float) -> void:
	visible = not DialogSystem.is_open
	if not visible:
		return
	_time += delta
	var bob := 0.0 if SettingsManager.reduce_motion else sin(_time * TAU * BOB_HZ) * BOB_PX
	position.y = _base_y + round(bob)
	_label.visible = _revealed or _player_near()


## The guided walk shows the word while it points here.
func reveal(on: bool) -> void:
	_revealed = on
	if _label:
		_label.visible = on or _player_near()


func word_visible() -> bool:
	return visible and _label != null and _label.visible


func _player_near() -> bool:
	var player := PlayerManager.player
	var owner_node := get_parent() as Node2D
	if player == null or owner_node == null or not player.is_inside_tree():
		return false
	return player.global_position.distance_to(owner_node.global_position) <= WORD_RADIUS
