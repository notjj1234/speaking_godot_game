class_name TitleHero
extends Button
## The player's own hero in the title screen's bottom-right corner, in their
## look, doing little things (breathing, looking around, a stroll, a hop, a
## wave). Tapping it opens the look editor (title_screen.gd binds it through
## UiInputRouter). A small "Edit" tag says it can be tapped.

const SHEET := preload("res://player/Sprites/PlayerSprite03.png")
const BODY_FONT := preload("res://gui/fonts/Abaddon Light.ttf")
const MARGIN := 16.0
## Button size in sheet pixels (the stroll moves the hero inside it).
const BOX := Vector2(56, 66)
## Where the hero stands in the box (sheet px): body centre x, feet y.
const REST := Vector2(38, 56)
## One beat = a body frame, a facing (flip), an offset in sheet px, a tilt
## and how long it lasts. Walks ping-pong like the hero's own walk.
const ROUTINE := [
	# Breathing.
	{"frame": 0, "sec": 0.3}, {"frame": 1, "sec": 0.3}, {"frame": 2, "sec": 0.3}, {"frame": 1, "sec": 0.3},
	{"frame": 0, "sec": 0.3}, {"frame": 1, "sec": 0.3}, {"frame": 2, "sec": 0.3}, {"frame": 1, "sec": 0.3},
	# Look around.
	{"frame": 6, "flip": true, "sec": 0.7}, {"frame": 6, "sec": 0.7}, {"frame": 0, "sec": 0.4},
	# Stroll left and back.
	{"frame": 17, "flip": true, "dx": -1, "walk": true, "sec": 0.1},
	{"frame": 18, "flip": true, "dx": -2, "walk": true, "sec": 0.1},
	{"frame": 19, "flip": true, "dx": -3, "walk": true, "sec": 0.1},
	{"frame": 20, "flip": true, "dx": -4, "walk": true, "sec": 0.1},
	{"frame": 19, "flip": true, "dx": -5, "walk": true, "sec": 0.1},
	{"frame": 18, "flip": true, "dx": -6, "walk": true, "sec": 0.1},
	{"frame": 17, "flip": true, "dx": -7, "walk": true, "sec": 0.1},
	{"frame": 18, "flip": true, "dx": -8, "walk": true, "sec": 0.1},
	{"frame": 6, "flip": true, "dx": -8, "sec": 0.5},
	{"frame": 17, "dx": -7, "walk": true, "sec": 0.1},
	{"frame": 18, "dx": -6, "walk": true, "sec": 0.1},
	{"frame": 19, "dx": -5, "walk": true, "sec": 0.1},
	{"frame": 20, "dx": -4, "walk": true, "sec": 0.1},
	{"frame": 19, "dx": -3, "walk": true, "sec": 0.1},
	{"frame": 18, "dx": -2, "walk": true, "sec": 0.1},
	{"frame": 17, "dx": -1, "walk": true, "sec": 0.1},
	{"frame": 18, "dx": 0, "walk": true, "sec": 0.1},
	{"frame": 0, "sec": 0.5},
	# A little hop.
	{"frame": 0, "dy": -3, "sec": 0.07}, {"frame": 0, "dy": -5, "sec": 0.09}, {"frame": 0, "dy": -3, "sec": 0.07},
	{"frame": 0, "sec": 0.5},
	# Wave (a happy wiggle facing you).
	{"frame": 0, "rot": 8.0, "sec": 0.16}, {"frame": 0, "rot": -8.0, "sec": 0.16},
	{"frame": 0, "rot": 8.0, "sec": 0.16}, {"frame": 0, "rot": -8.0, "sec": 0.16},
	{"frame": 0, "sec": 0.6},
]
## Reduce motion: breathing only.
const CALM_BEATS := 8

var _sprite: Sprite2D
var _look: PlayerLook
var _tag: Label
var _i := 0
var _t := 0.0
var _k := 2.0


static func routine_length() -> int:
	return ROUTINE.size()


static func beat(i: int) -> Dictionary:
	return ROUTINE[posmod(i, ROUTINE.size())]


func _ready() -> void:
	name = "TitleHero"
	flat = true
	focus_mode = Control.FOCUS_NONE
	text = ""
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, empty)
	_sprite = Sprite2D.new()
	_sprite.name = "Body"
	_sprite.texture = SHEET
	_sprite.hframes = 16
	_sprite.vframes = 3
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_look = PlayerLook.new()
	_look.name = "Look"
	_look.look = PlayerManager.appearance.duplicate()
	_sprite.add_child(_look)
	_tag = Label.new()
	_tag.name = "EditTag"
	_tag.text = "Edit"
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.add_theme_font_override("font", BODY_FONT)
	_tag.add_theme_color_override("font_color", Color(0.2, 0.14, 0.05, 1))
	_tag.add_theme_stylebox_override("normal", DialogSystem.parchment_style(2, 6, 2))
	add_child(_tag)
	PlayerManager.appearance_changed.connect(refresh)
	get_viewport().size_changed.connect(_place)
	_place()
	_show_beat()


func _exit_tree() -> void:
	if PlayerManager.appearance_changed.is_connected(refresh):
		PlayerManager.appearance_changed.disconnect(refresh)


## Re-dress in the current look (after the editor closes).
func refresh() -> void:
	if _look and _look.body:
		_look.apply(PlayerManager.appearance)


func body_material() -> ShaderMaterial:
	return _sprite.material as ShaderMaterial if _sprite else null


func _process(delta: float) -> void:
	_t += delta
	var b := beat(_i)
	if _t < float(b.get("sec", 0.3)):
		return
	_t = 0.0
	_i += 1
	if SettingsManager.reduce_motion:
		_i = posmod(_i, CALM_BEATS)
	elif _i >= ROUTINE.size():
		_i = 0
	_show_beat()


func _show_beat() -> void:
	var b := beat(_i)
	_sprite.frame = int(b["frame"])
	_sprite.scale = Vector2(-_k if b.get("flip", false) else _k, _k)
	_sprite.rotation_degrees = float(b.get("rot", 0.0))
	# The frame is 64x64, centred; the feet sit 26 px below its centre.
	_sprite.position = Vector2(REST.x + float(b.get("dx", 0)), REST.y - 26.0 + float(b.get("dy", 0))) * _k


func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	_k = 2.5 if view.y > view.x else 2.0
	size = BOX * _k
	custom_minimum_size = size
	var font := 14 if _k < 2.4 else 17
	_tag.add_theme_font_size_override("font_size", font)
	_tag.reset_size()
	var tag_size := _tag.get_combined_minimum_size()
	_tag.size = Vector2(maxf(tag_size.x, 44.0), tag_size.y)
	_tag.position = Vector2(REST.x * _k - _tag.size.x * 0.5, size.y - _tag.size.y)
	position = view - size - Vector2(MARGIN, MARGIN)
	_show_beat()
