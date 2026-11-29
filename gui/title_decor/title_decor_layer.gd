class_name TitleDecorLayer
extends Control
## Draws the player's title-screen stickers (and their hero, "@hero") over the
## backdrop, under the menu. Never takes taps: the DecorateScreen edits it.

const SHEET := preload("res://player/Sprites/PlayerSprite03.png")
const HERO_FRAMES := [0, 1, 2, 1]
const HERO_FRAME_SEC := 0.35
const BOB_PX := 3.0
const BOB_SEC := 1.4

var _stickers: Array = []
var _items: Array[Control] = []
var _selected := -1
var _hero_sprite: Sprite2D
var _hero_t := 0.0
var _hero_i := 0
var _bob_t := 0.0


func _ready() -> void:
	name = "DecorLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place_all)


func _process(delta: float) -> void:
	_bob_t += delta
	if is_instance_valid(_hero_sprite):
		_hero_t += delta
		if _hero_t >= HERO_FRAME_SEC:
			_hero_t = 0.0
			_hero_i += 1
			_hero_sprite.frame = HERO_FRAMES[_hero_i % HERO_FRAMES.size()]
	if SettingsManager.reduce_motion:
		return
	for i in _items.size():
		if i < _stickers.size() and StickerCatalog.is_bob(str(_stickers[i]["id"])):
			_place(i, sin(_bob_t * TAU / BOB_SEC + i) * BOB_PX)


## Rebuild from a sticker list (see TitleDecor). `selected` gets a gold box.
func show_stickers(stickers: Array, selected: int = -1) -> void:
	for c in _items:
		c.queue_free()
	_items.clear()
	_hero_sprite = null
	_stickers = stickers
	_selected = selected
	for i in stickers.size():
		var d: Dictionary = stickers[i]
		var item: Control
		if d["id"] == TitleDecor.HERO:
			item = _make_hero()
		else:
			var tr := TextureRect.new()
			tr.texture = StickerCatalog.texture(str(d["id"]))
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.flip_h = bool(d["f"])
			item = tr
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(item)
		_items.append(item)
		if i == selected:
			item.add_child(_select_box())
	_place_all()


## Re-place every sticker after their x / y changed (a drag).
func relayout() -> void:
	_place_all()


func item_count() -> int:
	return _items.size()


func has_hero() -> bool:
	return is_instance_valid(_hero_sprite)


## Screen rect of sticker i (for hit tests).
func item_rect(i: int) -> Rect2:
	if i < 0 or i >= _items.size():
		return Rect2()
	return _items[i].get_global_rect()


## Topmost sticker under a screen point, or -1.
func hit(pos: Vector2) -> int:
	for i in range(_items.size() - 1, -1, -1):
		if item_rect(i).grow(4).has_point(pos):
			return i
	return -1


func _size_of(d: Dictionary) -> Vector2:
	var k: float = TitleDecor.BASE_PX * int(d["s"])
	if d["id"] == TitleDecor.HERO:
		return Vector2(24, 38) * k
	var tex := StickerCatalog.texture(str(d["id"]))
	return (tex.get_size() if tex else Vector2(16, 16)) * k


func _place_all() -> void:
	for i in _items.size():
		_place(i, 0.0)


func _place(i: int, bob: float) -> void:
	if i >= _stickers.size():
		return
	var d: Dictionary = _stickers[i]
	var view := size if size.x > 0 else get_viewport_rect().size
	var sz := _size_of(d)
	var item := _items[i]
	item.size = sz
	item.position = Vector2(float(d["x"]) * view.x, float(d["y"]) * view.y) - sz * 0.5 + Vector2(0, bob)
	if d["id"] == TitleDecor.HERO and is_instance_valid(_hero_sprite):
		var k: float = TitleDecor.BASE_PX * int(d["s"])
		_hero_sprite.scale = Vector2(k * (-1.0 if bool(d["f"]) else 1.0), k)
		_hero_sprite.position = sz * 0.5 + Vector2(0, 2 * k)


func _make_hero() -> Control:
	var holder := Control.new()
	holder.name = "Hero"
	_hero_sprite = Sprite2D.new()
	_hero_sprite.texture = SHEET
	_hero_sprite.hframes = 16
	_hero_sprite.vframes = 3
	_hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(_hero_sprite)
	var look := PlayerLook.new()
	look.name = "Look"
	_hero_sprite.add_child(look)
	var saved: Dictionary = SettingsManager.decor_hero_look
	look.look = saved if not saved.is_empty() else LookCatalog.defaults()
	return holder


func _select_box() -> Panel:
	var p := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = Color(0.93, 0.71, 0.18, 1)
	box.set_border_width_all(2)
	box.set_corner_radius_all(3)
	p.add_theme_stylebox_override("panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_left = -3
	p.offset_top = -3
	p.offset_right = 3
	p.offset_bottom = 3
	return p
