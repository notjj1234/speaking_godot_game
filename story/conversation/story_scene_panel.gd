## The picture half of a story beat (story overhaul D.2): a framed scene above
## the DialogSystem bar, which stays the text half. The background is a
## generated picture (story/panels/bg_<id>.png, tools/story_build/
## build_story_panels.py); the characters are placed live on top (the hero in
## the player's own look, NPC sheets, monsters), and Vale-talk pictures show
## as a speech bubble over whoever speaks. Input passes through to the bar.
## It fades out while a speech card is open (that card sits in the same
## space) and fits any view down to 360 wide.
class_name StoryScenePanel
extends CanvasLayer

const LAYER := 6
const STAGE := Vector2(256, 144)
const MAX_W := 512.0
const MARGIN := 12.0
const TOP_PORTRAIT := 50.0
const TOP_LANDSCAPE := 12.0
const HERO_SHEET := preload("res://player/Sprites/PlayerSprite03.png")
const BUBBLE_ICON := 20.0

## Tests: the panel id on show and the background in use.
var panel_id := ""
var bg_id := ""

var _frame: PanelContainer
var _clip: Control
var _stage: Control
var _bg: TextureRect
var _actors: Node2D
var _bubble: PanelContainer
var _bubble_row: HBoxContainer
var _actor_nodes: Dictionary = {}
var _bar_h := 0.0
var _faded := false


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_scene_panel")


func _ready() -> void:
	_frame = PanelContainer.new()
	_frame.add_theme_stylebox_override("panel", DialogSystemNode.parchment_style(3, 6, 3))
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_clip)
	_stage = Control.new()
	_stage.size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_stage)
	_bg = TextureRect.new()
	_bg.size = STAGE
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_bg)
	_actors = Node2D.new()
	_actors.y_sort_enabled = true
	_stage.add_child(_actors)
	_bubble = PanelContainer.new()
	_bubble.add_theme_stylebox_override("panel", DialogSystemNode.parchment_style(2, 6, 3))
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.visible = false
	_stage.add_child(_bubble)
	_bubble_row = HBoxContainer.new()
	_bubble_row.add_theme_constant_override("separation", 2)
	_bubble_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_child(_bubble_row)
	_frame.modulate.a = 0.0
	_fit()


## Shows a panel from StoryPanels (an id, or a built dict).
func show_panel(id: String, data: Dictionary) -> void:
	if not is_node_ready():
		await ready
	var same_bg := str(data.get("bg", "")) == bg_id
	panel_id = id
	bg_id = str(data.get("bg", ""))
	var path := StoryPanels.bg_path(bg_id)
	_bg.texture = load(path) if ResourceLoader.exists(path) else null
	_set_actors(data.get("actors", []))
	set_bubble([], "")
	if not same_bg:
		_frame.modulate.a = 0.0
	_fit()


## Vale-talk pictures over an actor ("" = the first one who isn't the hero).
func set_bubble(icons: Array, who: String) -> void:
	if not is_node_ready():
		return
	for c in _bubble_row.get_children():
		c.queue_free()
	_bubble.visible = not icons.is_empty()
	if icons.is_empty():
		return
	for id in icons:
		var t := TextureRect.new()
		t.texture = StoryWords.icon(str(id))
		t.custom_minimum_size = Vector2(BUBBLE_ICON, BUBBLE_ICON)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bubble_row.add_child(t)
	var anchor := _speaker_anchor(who)
	_bubble.reset_size()
	var s := _bubble.get_combined_minimum_size()
	_bubble.size = s
	_bubble.position = Vector2(clampf(anchor.x - s.x * 0.5, 2.0, STAGE.x - s.x - 2.0),
		clampf(anchor.y - s.y, 2.0, STAGE.y - s.y - 2.0))


func bubble_count() -> int:
	return _bubble_row.get_child_count() if _bubble_row and _bubble.visible else 0


func actor_ids() -> Array:
	return _actor_nodes.keys()


## The picture box in view coordinates (tests check it never meets the bar).
func picture_rect() -> Rect2:
	return Rect2(_frame.position, _frame.size) if _frame else Rect2()


func is_shown() -> bool:
	return _frame != null and _frame.visible and _frame.modulate.a > 0.01 and not _faded


func _speaker_anchor(who: String) -> Vector2:
	var node: Node2D = _actor_nodes.get(who)
	if node == null:
		for k in _actor_nodes:
			if k != "hero":
				node = _actor_nodes[k]
				break
	if node == null:
		return Vector2(STAGE.x * 0.5, 40)
	return node.position + Vector2(0, -float(node.get_meta("height", 44.0)) - 2.0)


func _set_actors(list: Array) -> void:
	for c in _actors.get_children():
		c.queue_free()
	_actor_nodes.clear()
	for a in list:
		var node := _make_actor(a)
		if node:
			_actors.add_child(node)
			# Two of the same monster: the second is "m:goblin#2".
			var key := str(a.get("who", ""))
			var n := 2
			while _actor_nodes.has(key):
				key = "%s#%d" % [str(a.get("who", "")), n]
				n += 1
			_actor_nodes[key] = node


func _make_actor(a: Dictionary) -> Node2D:
	var who := str(a.get("who", ""))
	var node := Node2D.new()
	node.name = "Actor_" + who.replace(":", "_")
	node.position = Vector2(float(a.get("x", 128)), float(a.get("y", 124)))
	var sprite := Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.add_child(sprite)
	var face := str(a.get("face", "down"))
	var height := 44.0
	if who.begins_with("m:"):
		var data := StoryMonsters.get_monster(who.substr(2))
		var art: Dictionary = data.art
		if not ResourceLoader.exists(str(art.sheet)):
			return null
		sprite.texture = load(str(art.sheet))
		sprite.hframes = int(art.hframes)
		sprite.vframes = int(art.vframes)
		sprite.frame = 0
		sprite.modulate = data.get("tint", Color.WHITE)
		var cell := float(art.cell)
		var sc := float(a.get("scale", 1.0 if cell == 64 else 0.6))
		sprite.scale = Vector2(sc, sc)
		sprite.offset = Vector2(0, -cell * 0.5 + (8.0 if cell == 64 else 0.0))
		height = cell * sc * (0.75 if cell == 64 else 0.95)
	else:
		var tex: Texture2D = HERO_SHEET
		if who != "hero":
			var res_path := "res://story/npcs/%s.tres" % who
			if not ResourceLoader.exists(res_path):
				return null
			var res: NPCResource = load(res_path)
			if res == null or res.sprite == null or res.sprite.get_width() != 1024:
				return null
			tex = res.sprite
		sprite.texture = tex
		sprite.hframes = 16
		sprite.vframes = 3
		sprite.frame = {"down": 0, "up": 3, "right": 6, "left": 6}.get(face, 0)
		sprite.offset = Vector2(0, -22)
		if face == "left":
			sprite.scale.x = -1.0
		if who == "hero":
			var look := PlayerLook.new()
			look.name = "Look"
			look.look = PlayerManager.appearance.duplicate()
			sprite.add_child(look)
		var s := float(a.get("scale", 1.0))
		node.scale = Vector2(s, s)
		height = 44.0 * s
	node.set_meta("height", height)
	return node


func _process(delta: float) -> void:
	_fit()
	# A speech card sits where the picture is: fade out while one is open.
	var want_fade := bool(WordTracker.get("speech_challenge_active"))
	var talk := get_parent()
	if talk is StoryConversation and talk.runner and talk.runner.is_busy():
		want_fade = true
	_faded = want_fade
	var target := 0.0 if want_fade or _bg.texture == null else 1.0
	_frame.modulate.a = move_toward(_frame.modulate.a, target, delta * 5.0)


func _fit() -> void:
	if _frame == null:
		return
	var view := get_viewport().get_visible_rect().size
	if DialogSystem.is_open:
		# The bar's tallest height in this talk (so the picture doesn't jump
		# when chips come and go); a first-frame measure at zero width can
		# be absurdly tall, so those are ignored.
		var h: float = DialogSystem.bar_rect_for(view).size.y
		if h <= view.y * 0.45:
			_bar_h = maxf(_bar_h, h)
	var portrait := view.y > view.x
	var top := TOP_PORTRAIT if portrait else TOP_LANDSCAPE
	var bottom: float = view.y - DialogSystemNode.BAR_MARGIN - maxf(_bar_h, 96.0) - MARGIN
	var avail := Vector2(minf(view.x - MARGIN * 2.0, MAX_W), maxf(bottom - top, 60.0))
	var pad := 6.0
	var sc := minf((avail.x - pad) / STAGE.x, (avail.y - pad) / STAGE.y)
	sc = maxf(sc, 0.4)
	var inner := STAGE * sc
	_stage.scale = Vector2(sc, sc)
	_clip.custom_minimum_size = inner
	_clip.size = inner
	_frame.size = inner + Vector2(pad, pad)
	# Low in the free space (close to the text it belongs to).
	_frame.position = Vector2((view.x - _frame.size.x) * 0.5, maxf(top, bottom - _frame.size.y))
