class_name LookScreen
extends CanvasLayer
## The mirror: change the hero's hair, skin, clothes, hats and more with taps.
## Opened by the camp mirror, the hero on the title screen, and once before the
## first Training. Pauses the
## game while open; every control goes through UiInputRouter (no typing).
##   var screen := LookScreen.open(host, first_time); await screen.closed

signal closed

const BODY_FONT := preload("res://gui/fonts/Abaddon Light.ttf")
const SHEET := preload("res://player/Sprites/PlayerSprite03.png")
const GOLD := Color(0.93, 0.71, 0.18, 1)
const INK := Color(0.2, 0.14, 0.05, 1)
const PAPER := Color(0.98, 0.96, 0.9, 1)
const PAGE_SIZE := 8
const OUTFITS := "outfits"
## Group chip -> its categories (first is picked when the group opens).
const GROUPS := {
	"Outfits": [OUTFITS],
	"Hair": ["hair", "style"],
	"Body": ["body", "skin", "eyes"],
	"Clothes": ["cape", "shirt", "pants", "bottom", "boots", "gloves", "metal"],
	"Extras": ["hat", "face", "neck", "back"],
}
const CATEGORY_LABEL := {
	OUTFITS: "Outfits", "hair": "Colour", "style": "Style", "skin": "Skin", "eyes": "Eyes",
	"cape": "Cape", "shirt": "Shirt", "pants": "Pants", "boots": "Boots", "gloves": "Gloves",
	"metal": "Buckle", "hat": "Hat", "face": "Face", "neck": "Neck", "back": "Back",
	"body": "Girl/Boy", "bottom": "Bottom",
}
## "Who is your hero?" -> Girl puts these on (tools/art/look_data.GIRL_STARTER).
const GIRL_STARTER := {"body": "girl", "style": "long", "bottom": "skirt"}
## ... and Boy these (colours and extras stay, so switching back is gentle).
const BOY_STARTER := {"body": "boy", "style": "mop", "bottom": "pants"}
## Preview: walk frames per facing; "left" is "side" flipped. Like the hero's
## own walk (player.tscn, ping-pong) the legs go there and back: no limp.
const FACINGS := ["down", "side", "up", "left"]
const WALK := {"down": [9, 10, 11, 12, 11, 10], "up": [13, 14, 15, 16, 15, 14],
	"side": [17, 18, 19, 20, 19, 18], "left": [17, 18, 19, 20, 19, 18]}
const FRAME_SEC := 0.1

var first_time := false
## Opened from the title screen: no level is loaded, so Done saves the look
## into settings and patches it into the save file instead of save_game().
var on_title := false
var input_layer := 0
var category := "hair"
var page := 0

var _opening_look: Dictionary = {}
var _closing := false
var _saving := false
var _group := "Hair"
var _facing := 1
var _anim_t := 0.0
var _anim_i := 0

var _card: PanelContainer
var _body: BoxContainer
var _title: Label
var _choice_label: Label
var _preview_sprite: Sprite2D
var _preview_look: PlayerLook
var _group_box: HBoxContainer
var _sub_box: HFlowContainer
var _grid: GridContainer
var _page_label: Label
var _slot_box: HBoxContainer
var _save_btn: Button
var _buttons := {}  # name -> Button for the fixed controls
var _hero_page: VBoxContainer
var _hero_buttons := {}  # "girl" / "boy" -> Button
var _hero_back: Button
var _hero_switch: Button
## Off: only the hero's own (girl / boy) items plus neutral ones are listed.
var _show_all := false
var _show_all_btn: Button
var _editor_rows: Array[Control] = []


static func open(host: Node, is_first_time: bool) -> LookScreen:
	var screen := LookScreen.new()
	screen.first_time = is_first_time
	host.add_child(screen)
	return screen


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("look_screen")
	_opening_look = PlayerManager.appearance.duplicate()
	get_tree().paused = true
	input_layer = UiInputRouter.push_layer(&"look", self)
	_build()
	choose_category("hair")
	_refresh_preview()
	PlayerManager.appearance_changed.connect(_on_look_changed)
	get_viewport().size_changed.connect(_layout)
	_layout()
	print("✅ LookScreen: open (first_time=%s)" % first_time)


func _exit_tree() -> void:
	if PlayerManager.appearance_changed.is_connected(_on_look_changed):
		PlayerManager.appearance_changed.disconnect(_on_look_changed)
	UiInputRouter.pop_layer(input_layer)
	input_layer = 0


func _process(delta: float) -> void:
	# A level load may unpause under us; the game stays frozen while we're up.
	if _closing:
		return
	if not get_tree().paused:
		get_tree().paused = true
	_anim_t += delta
	if _anim_t >= FRAME_SEC:
		_anim_t = 0.0
		_anim_i += 1
		_show_preview_frame()


# ------------------------------------------------------------- public (tests)
func group_buttons() -> Array:
	return _group_box.get_children().filter(func(c): return c is Button)


func option_buttons() -> Array:
	return _grid.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())


func page_count() -> int:
	return maxi(1, ceili(float(_entries().size()) / PAGE_SIZE))


func choose_category(cat: String) -> void:
	for g in GROUPS:
		if (GROUPS[g] as Array).has(cat):
			_group = g
	category = cat
	page = _page_of_current()
	_rebuild_group_chips()
	_rebuild_sub_chips()
	_rebuild_grid()


func show_page(i: int) -> void:
	page = clampi(i, 0, page_count() - 1)
	_rebuild_grid()


## The Girl / Boy buttons while "Who is your hero?" is showing, else {}.
func hero_type_buttons() -> Dictionary:
	return _hero_buttons if hero_type_open() else {}


## The "Girl / Boy" button under the preview (opens the hero page).
func hero_switch_button() -> Button:
	return _hero_switch


## Back on the hero page (hidden on first play: a choice is needed there).
func hero_back_button() -> Button:
	return _hero_back if hero_type_open() else null


## The "Show all" chip (lists the other body's items too).
func show_all_button() -> Button:
	return _show_all_btn


func set_show_all(on: bool) -> void:
	_show_all = on
	page = 0
	_rebuild_sub_chips()
	_rebuild_grid()


## The card is inside the visible view (nothing cut off).
func fits_view() -> bool:
	if _card == null:
		return false
	var view := get_viewport().get_visible_rect()
	return view.grow(1.0).encloses(_card.get_global_rect())


func _hero_body() -> String:
	return "girl" if LookCatalog.is_girl(PlayerManager.appearance) else "boy"


func open_hero_type() -> void:
	if _hero_page == null or _closing:
		return
	_saving = false
	_hero_page.visible = true
	_hero_back.visible = not first_time
	for r in _editor_rows:
		r.visible = false
	Sfx.play(&"click")
	_layout()


func _close_hero_type() -> void:
	_hero_page.visible = false
	for r in _editor_rows:
		r.visible = true
	_layout()


func hero_type_open() -> bool:
	return _hero_page != null and _hero_page.visible


func preview_material() -> ShaderMaterial:
	return _preview_sprite.material as ShaderMaterial if _preview_sprite else null


func press_random() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Random keeps Girl / Boy and only picks that body's items and neutral ones.
	PlayerManager.wear(LookCatalog.random_look(rng, _hero_body()))
	Sfx.play(&"accept")


func press_undo() -> void:
	PlayerManager.wear(_opening_look)
	Sfx.play(&"click")


func save_to_slot(slot: int) -> void:
	PlayerManager.save_outfit(slot)
	_saving = false
	_rebuild_slots()
	Sfx.play(&"purchase")


func wear_slot(slot: int) -> void:
	var saved: Dictionary = PlayerManager.saved_outfits[slot]
	if saved.is_empty():
		Sfx.play(&"error")
		return
	PlayerManager.wear(saved)
	Sfx.play(&"accept")


func press_done() -> void:
	if _closing:
		return
	_closing = true
	PlayerManager.commit_look(not first_time and not on_title)
	if on_title:
		SaveManager.patch_saved_look(PlayerManager.bonfire_look_dict())
	Sfx.play(&"accept")
	get_tree().paused = false
	print("✅ LookScreen: done")
	closed.emit()
	queue_free()


# ------------------------------------------------------------------ building
func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", DialogSystem.parchment_style(3, 8, 10))
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_card.add_child(col)

	_title = _label("Make your hero!" if first_time else "Change your look", 20)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)

	var body := BoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 10)
	col.add_child(body)
	_body = body

	# Preview: the hero, walking, with turn buttons.
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 4)
	body.add_child(left)
	var stage := Panel.new()
	stage.name = "Stage"
	stage.custom_minimum_size = Vector2(132, 150)
	stage.clip_contents = true
	stage.add_theme_stylebox_override("panel", DialogSystem.parchment_style(2, 6, 4, Color(0.42, 0.5, 0.36, 1)))
	left.add_child(stage)
	_preview_sprite = Sprite2D.new()
	_preview_sprite.texture = SHEET
	_preview_sprite.hframes = 16
	_preview_sprite.vframes = 3
	_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_sprite.scale = Vector2(2.5, 2.5)
	_preview_sprite.position = Vector2(66, 72)
	stage.add_child(_preview_sprite)
	_preview_look = PlayerLook.new()
	_preview_look.name = "Look"
	_preview_sprite.add_child(_preview_look)
	var turn := HBoxContainer.new()
	turn.alignment = BoxContainer.ALIGNMENT_CENTER
	turn.add_theme_constant_override("separation", 8)
	left.add_child(turn)
	turn.add_child(_fixed_button("turn_left", "<", _turn.bind(-1), Vector2(44, 32)))
	turn.add_child(_fixed_button("turn_right", ">", _turn.bind(1), Vector2(44, 32)))
	# Girl / Boy can always be changed.
	_hero_switch = _fixed_button("hero_type", "Girl / Boy", open_hero_type, Vector2(132, 30))
	left.add_child(_hero_switch)

	# Choices.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 5)
	body.add_child(right)
	_group_box = HBoxContainer.new()
	_group_box.add_theme_constant_override("separation", 4)
	right.add_child(_group_box)
	for g in GROUPS:
		var b := _chip(g, _choose_group.bind(g))
		b.set_meta("group", g)
		_group_box.add_child(b)
	_sub_box = HFlowContainer.new()
	# Same height for every group, so the card doesn't jump around.
	_sub_box.custom_minimum_size = Vector2(0, 30)
	_sub_box.add_theme_constant_override("h_separation", 4)
	_sub_box.add_theme_constant_override("v_separation", 4)
	right.add_child(_sub_box)
	_choice_label = _label("", 15)
	right.add_child(_choice_label)
	_grid = GridContainer.new()
	_grid.custom_minimum_size = Vector2(0, 2 * 48 + 6)
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	right.add_child(_grid)
	var pager := HBoxContainer.new()
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	pager.add_theme_constant_override("separation", 8)
	right.add_child(pager)
	pager.add_child(_fixed_button("page_prev", "<", func() -> void: _flip_page(-1), Vector2(40, 30)))
	_page_label = _label("1/1", 14)
	pager.add_child(_page_label)
	pager.add_child(_fixed_button("page_next", ">", func() -> void: _flip_page(1), Vector2(40, 30)))

	# Saved looks + Random / Undo / Done.
	_slot_box = HBoxContainer.new()
	_slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_slot_box.add_theme_constant_override("separation", 6)
	col.add_child(_slot_box)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 10)
	col.add_child(bottom)
	bottom.add_child(_fixed_button("random", "Random", press_random, Vector2(92, 36)))
	bottom.add_child(_fixed_button("undo", "Undo", press_undo, Vector2(80, 36)))
	var done := _fixed_button("done", "Done", press_done, Vector2(92, 36))
	done.add_theme_stylebox_override("normal", _box(GOLD, 3))
	bottom.add_child(done)
	_rebuild_slots()
	_editor_rows = [body, _slot_box, bottom]
	_build_hero_page(col)
	if first_time:
		open_hero_type()
	else:
		_hero_page.visible = false


## "Who is your hero?": two big buttons showing the whole hero as a girl and
## as a boy. Picking one dresses the hero and opens the normal editor. First
## play opens on it; later the "Girl / Boy" button brings it back (with Back).
func _build_hero_page(col: VBoxContainer) -> void:
	_hero_page = VBoxContainer.new()
	_hero_page.name = "HeroType"
	_hero_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_hero_page.add_theme_constant_override("separation", 10)
	col.add_child(_hero_page)
	var ask := _label("Who is your hero?", 18)
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_page.add_child(ask)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	_hero_page.add_child(row)
	for id in ["girl", "boy"]:
		var o := LookCatalog.get_option("body", id)
		var b := Button.new()
		b.text = o.display_name if o else id.capitalize()
		b.icon = o.icon if o else null
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(120, 170)
		b.add_theme_font_override("font", BODY_FONT)
		b.add_theme_font_size_override("font_size", 18)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, INK)
		var box := _box(GOLD, 3)
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(state, box)
		UiInputRouter.bind_button(b, _pick_hero_type.bind(id), input_layer)
		row.add_child(b)
		_hero_buttons[id] = b
	_hero_back = _fixed_button("hero_back", "Back", func() -> void:
		Sfx.play(&"click")
		_close_hero_type(), Vector2(92, 34))
	_hero_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hero_page.add_child(_hero_back)


func _pick_hero_type(id: String) -> void:
	if first_time:
		PlayerManager.wear(GIRL_STARTER if id == "girl" else BOY_STARTER)
	else:
		_switch_body(id)
	Sfx.play(&"accept")
	_close_hero_type()


func _layout() -> void:
	if _card == null:
		return
	var view := get_viewport().get_visible_rect().size
	var portrait := view.y > view.x
	_body.vertical = portrait
	_grid.columns = 4
	var w := minf(view.x - 16.0, 620.0)
	_card.custom_minimum_size = Vector2(w, 0)
	_card.reset_size()
	var size := _card.get_combined_minimum_size()
	size.x = maxf(size.x, w)
	_card.size = size
	_card.position = ((view - size) * 0.5).max(Vector2(8, 8))


# ------------------------------------------------------------------- chips
func _choose_group(g: String) -> void:
	_group = g
	_saving = false
	var cats: Array = GROUPS[g]
	choose_category(str(cats[0]))
	Sfx.play(&"click")


func _rebuild_group_chips() -> void:
	for b in group_buttons():
		var on: bool = b.get_meta("group") == _group
		_style_chip(b, on)


func _rebuild_sub_chips() -> void:
	_clear(_sub_box)
	var cats: Array = GROUPS[_group]
	if cats.size() >= 2:
		for cat in cats:
			var b := _chip(CATEGORY_LABEL[cat], _pick_category.bind(cat))
			b.set_meta("category", cat)
			_style_chip(b, cat == category)
			_sub_box.add_child(b)
	# Girl / boy items: "Show all" lists the other body's too (cross-wear).
	_show_all_btn = _chip("Just mine" if _show_all else "Show all", func() -> void:
		Sfx.play(&"click")
		set_show_all(not _show_all))
	_style_chip(_show_all_btn, _show_all)
	_sub_box.add_child(_show_all_btn)


func _pick_category(cat: String) -> void:
	choose_category(cat)
	Sfx.play(&"click")


# -------------------------------------------------------------------- grid
## [{id, name, look (outfits) or option}] for the current category.
func _entries() -> Array:
	var out := []
	if category == OUTFITS:
		for o in LookCatalog.outfits_for(_hero_body(), _show_all):
			out.append({"id": o.id, "name": o.display_name, "outfit": o})
	else:
		var ids := LookCatalog.ids_for(category, _hero_body(), _show_all)
		# A cross-worn item stays listed (and selected) while it's worn.
		var worn: String = PlayerManager.appearance.get(category, "")
		for id in LookCatalog.ids(category):
			if ids.has(id) or id == worn:
				var o := LookCatalog.get_option(category, id)
				out.append({"id": id, "name": o.display_name, "option": o})
	return out


func _page_of_current() -> int:
	if category == OUTFITS:
		return 0
	var worn: String = PlayerManager.appearance.get(category, "")
	var i := _entries().map(func(e: Dictionary) -> String: return str(e["id"])).find(worn)
	return maxi(i, 0) / PAGE_SIZE


func _rebuild_grid() -> void:
	_clear(_grid)
	var entries := _entries()
	page = clampi(page, 0, page_count() - 1)
	for i in range(page * PAGE_SIZE, mini((page + 1) * PAGE_SIZE, entries.size())):
		_grid.add_child(_option_button(entries[i]))
	_page_label.text = "%d/%d" % [page + 1, page_count()]
	_buttons["page_prev"].disabled = page == 0
	_buttons["page_next"].disabled = page >= page_count() - 1
	_update_choice_label()


func _option_button(entry: Dictionary) -> Button:
	var b := Button.new()
	var id: String = entry["id"]
	b.set_meta("look_id", id)
	b.tooltip_text = entry["name"]
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(52, 48)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = true
	b.add_theme_font_override("font", BODY_FONT)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("icon_normal_color", Color.WHITE)
	b.add_theme_color_override("icon_hover_color", Color.WHITE)
	b.add_theme_color_override("icon_pressed_color", Color.WHITE)
	var selected := false
	if entry.has("option"):
		var o: LookOption = entry["option"]
		if not o.colors.is_empty():
			b.icon = _swatch(o.colors)
		elif o.icon:
			b.icon = o.icon
		else:
			b.text = o.display_name
		selected = PlayerManager.appearance.get(category, "") == id
		UiInputRouter.bind_button(b, _pick_option.bind(category, id), input_layer)
	else:
		var outfit: LookOutfit = entry["outfit"]
		if outfit.icon:
			b.icon = outfit.icon
		else:
			b.text = outfit.display_name
		b.custom_minimum_size = Vector2(64, 48)
		UiInputRouter.bind_button(b, _pick_outfit.bind(outfit), input_layer)
	var box := _box(GOLD if selected else Color(INK, 0.35), 3 if selected else 1)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, box)
	return b


func _pick_option(cat: String, id: String) -> void:
	if cat == "body":
		if id != _hero_body():
			_switch_body(id)
			Sfx.play(&"click")
		return
	if PlayerManager.set_look(cat, id):
		Sfx.play(&"click")


## Girl <-> Boy: the other body's items swap for this body's counterparts;
## neutral items stay (LookCatalog.swap_for_body).
func _switch_body(id: String) -> void:
	PlayerManager.wear(LookCatalog.swap_for_body(PlayerManager.appearance, id))


func _pick_outfit(outfit: LookOutfit) -> void:
	PlayerManager.wear(outfit.look)
	Sfx.play(&"accept")


func _flip_page(step: int) -> void:
	show_page(page + step)
	Sfx.play(&"click")


func _update_choice_label() -> void:
	if category == OUTFITS:
		_choice_label.text = "Pick a whole outfit"
		return
	var o := LookCatalog.get_option(category, PlayerManager.appearance.get(category, ""))
	_choice_label.text = "%s: %s" % [CATEGORY_LABEL[category], o.display_name if o else ""]


## A little ramp picture: the colours side by side with an outline.
func _swatch(colors: PackedColorArray) -> ImageTexture:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color8(0x15, 0x09, 0x18))
	var n := colors.size()
	var picks: Array = []
	if n >= 4:
		picks = [colors[n - 4], colors[n - 3], colors[n - 2]] if n > 4 else [colors[1], colors[2], colors[3]]
	else:
		picks = Array(colors)
	for x in range(1, 11):
		for y in range(1, 11):
			var c: Color = picks[mini((x - 1) * picks.size() / 10, picks.size() - 1)] if picks.size() > 1 else picks[0]
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------------- slots
func _rebuild_slots() -> void:
	_clear(_slot_box)
	_save_btn = _chip("Save" if not _saving else "Pick a slot", _toggle_save)
	_style_chip(_save_btn, _saving)
	_slot_box.add_child(_save_btn)
	for i in PlayerManager.OUTFIT_SLOTS:
		var empty: bool = (PlayerManager.saved_outfits[i] as Dictionary).is_empty()
		var b := _chip("Empty" if empty else "Look %d" % (i + 1), _slot_pressed.bind(i))
		b.set_meta("slot", i)
		_style_chip(b, false)
		_slot_box.add_child(b)


func _toggle_save() -> void:
	_saving = not _saving
	_rebuild_slots()
	Sfx.play(&"click")


func _slot_pressed(i: int) -> void:
	if _saving:
		save_to_slot(i)
	else:
		wear_slot(i)


# ----------------------------------------------------------------- preview
func _on_look_changed() -> void:
	_refresh_preview()
	_rebuild_grid()
	if category != OUTFITS:
		_rebuild_sub_chips()


func _refresh_preview() -> void:
	if _preview_look:
		_preview_look.apply(PlayerManager.appearance)
	if _hero_switch:
		_hero_switch.text = ("Girl" if LookCatalog.is_girl(PlayerManager.appearance) else "Boy") + " - change"
	_show_preview_frame()


func _turn(step: int) -> void:
	_facing = posmod(_facing + step, FACINGS.size())
	_show_preview_frame()
	Sfx.play(&"click")


func _show_preview_frame() -> void:
	if _preview_sprite == null:
		return
	var facing: String = FACINGS[_facing]
	var frames: Array = WALK[facing]
	_preview_sprite.frame = frames[_anim_i % frames.size()]
	_preview_sprite.scale.x = -absf(_preview_sprite.scale.y) if facing == "left" else absf(_preview_sprite.scale.y)


# ----------------------------------------------------------------- widgets
func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", BODY_FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	return l


func _box(border: Color, width: int, bg: Color = PAPER) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(4)
	return box


func _chip(text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_override("font", BODY_FONT)
	b.add_theme_font_size_override("font_size", 14)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, INK)
	UiInputRouter.bind_button(b, handler, input_layer)
	return b


func _style_chip(b: Button, on: bool) -> void:
	var box := _box(GOLD if on else Color(INK, 0.5), 3 if on else 1, Color(1, 0.93, 0.7, 1) if on else PAPER)
	box.set_content_margin(SIDE_LEFT, 8)
	box.set_content_margin(SIDE_RIGHT, 8)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(state, box)


func _fixed_button(key: String, text: String, handler: Callable, min_size: Vector2) -> Button:
	var b := _chip(text, handler)
	b.custom_minimum_size = min_size
	_style_chip(b, false)
	_buttons[key] = b
	return b


func _clear(box: Node) -> void:
	for c in box.get_children():
		if c is CanvasItem:
			UiInputRouter.unbind(c)
		box.remove_child(c)
		c.queue_free()
