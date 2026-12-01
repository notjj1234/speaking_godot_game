## A kingdom building's plot in the hamlet: an empty plot (flagstones) until
## StoryKingdom says it is built, then the building (StoryProps.png) with a
## blocker. Refreshed when talks end (StoryHud.refresh_all) and when the
## Kingdom board closes.
class_name StoryBuilding
extends Node2D

const SHEET := "res://story/props/StoryProps.png"
## building id -> (built frame, plot frame) in StoryProps.png
const ART := {
	"well": [4, 20], "houses": [1, 20], "farm": [33, 8], "market": [5, 35],
	"school": [32, 20], "wall": [34, 20], "hall": [31, 35],
}

@export var building := "well"

var _sprite: Sprite2D
var _body: StaticBody2D
var _label: Label


func _ready() -> void:
	add_to_group("story_building")
	y_sort_enabled = true
	_sprite = Sprite2D.new()
	_sprite.texture = load(SHEET)
	_sprite.hframes = 16
	_sprite.vframes = 3
	_sprite.offset = Vector2(0, -16)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_body = StaticBody2D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(56, 22)
	cs.shape = r
	cs.position = Vector2(0, 2)
	_body.add_child(cs)
	add_child(_body)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	_label.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	_label.add_theme_constant_override("outline_size", 4)
	_label.position = Vector2(-40, -8)
	_label.custom_minimum_size = Vector2(80, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	refresh()


func refresh() -> void:
	var built := StoryKingdom.has_building(building)
	var art: Array = ART.get(building, [20, 20])
	_sprite.frame = int(art[0] if built else art[1])
	_body.collision_layer = 16 if built else 0
	_label.visible = not built and StoryKingdom.founded()
	_label.text = "%s plot" % StoryKingdom.BUILDINGS.get(building, {}).get("name", building)
