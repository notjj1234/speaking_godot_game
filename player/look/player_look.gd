class_name PlayerLook
extends Node2D
## Dresses a hero Sprite2D (its parent) in a look: the palette shader on the
## body (hairstyle = parts map, colours = palette) plus one overlay sprite per
## hat / face / neck / back item, the girl's face and the bottoms (skirts). Overlays are the body's own children on the
## same 16x3 grid and copy its frame, so walk bob, attacks, stun and the left
## flip line up for free. Used by the player and by the mirror's preview.

const SHADER := preload("res://player/look/hero_palette.gdshader")
## Drawn in this order; "back" goes behind the body except when facing up.
const OVERLAYS := ["back", "body", "bottom", "neck", "face", "hat"]
const UP_FRAMES := [3, 4, 5, 13, 14, 15, 16, 24, 25, 26, 31]

var body: Sprite2D
var look: Dictionary = {}
var palette_texture: ImageTexture
## The CPU copy of the palette last sent to the shader.
var palette: Image
var _layers := {}


func _ready() -> void:
	body = get_parent() as Sprite2D
	if body == null:
		push_warning("⚠️ PlayerLook: parent is not a Sprite2D")
		return
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	body.material = mat
	palette_texture = ImageTexture.create_from_image(LookCatalog.palette_image(LookCatalog.defaults()))
	mat.set_shader_parameter("palette", palette_texture)
	var at := get_index()
	for cat in OVERLAYS:
		var s := Sprite2D.new()
		s.name = "Look" + cat.capitalize()
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.hframes = body.hframes
		s.vframes = body.vframes
		s.centered = body.centered
		s.offset = body.offset
		s.visible = false
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("palette", palette_texture)
		s.material = m
		body.add_child.call_deferred(s)
		_layers[cat] = s
	_place_layers.call_deferred(at)
	body.frame_changed.connect(_sync_frame)
	apply(look if not look.is_empty() else LookCatalog.defaults())


func _place_layers(at: int) -> void:
	for cat in OVERLAYS:
		var s: Sprite2D = _layers[cat]
		if s.get_parent() == body:
			body.move_child(s, mini(at, body.get_child_count() - 1))
			at += 1
	_sync_frame()


## The overlay sprite for "back", "body", "bottom", "neck", "face" or "hat".
func layer(cat: String) -> Sprite2D:
	return _layers.get(cat)


func apply(new_look: Dictionary) -> void:
	look = LookCatalog.sanitize(new_look)
	if body == null:
		return
	palette = LookCatalog.palette_image(look)
	palette_texture.update(palette)
	var mat := body.material as ShaderMaterial
	var girl := LookCatalog.is_girl(look)
	var style := LookCatalog.get_option("style", look["style"])
	mat.set_shader_parameter("parts", style.parts_girl if girl and style.parts_girl else style.parts)
	for cat in OVERLAYS:
		var s: Sprite2D = _layers[cat]
		var o := LookCatalog.get_option(cat, look[cat])
		var tex: Texture2D = null
		if o:
			tex = o.overlay_girl if girl and o.overlay_girl else o.overlay
		s.texture = tex
		s.visible = tex != null
		(s.material as ShaderMaterial).set_shader_parameter("parts", tex)
	_sync_frame()


func _sync_frame() -> void:
	if body == null:
		return
	for cat in _layers:
		var s: Sprite2D = _layers[cat]
		if s.texture:
			s.frame = body.frame
	var back: Sprite2D = _layers.get("back")
	if back:
		# From behind (facing up) his back is towards us.
		back.show_behind_parent = not UP_FRAMES.has(body.frame)
