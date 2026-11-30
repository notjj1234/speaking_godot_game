class_name QuickHealSlot
extends Button
## One quick-use heal on screen (apple or potion): the item's picture, how many
## are in the bag and, on desktop, the key that uses it. A tap, click or key
## uses one through PlayerManager.use_consumable; a refusal ("Already at full
## health", "No apples - buy them at camp") shows as a HUD notice. Dimmed at 0
## rather than hidden, so players learn where their heals live.
## Touch: two of these sit in TouchControls' RightCluster. Desktop: PlayerHud's
## bottom-left QuickHealBar. Both only in the horde (elsewhere a death refills HP).

const APPLE := "res://items/apple.tres"
const POTION := "res://items/potion.tres"
const SLOT_SIZE := Vector2(44, 44)
const EMPTY_ALPHA := 0.45

var item_path := ""
var action: StringName = &""

var _count := -1
var _count_label: Label


static func make(path: String, action_name: StringName, show_key: bool) -> QuickHealSlot:
	var slot := QuickHealSlot.new()
	slot.item_path = path
	slot.action = action_name
	slot.name = "QuickHeal_" + path.get_file().get_basename()
	slot._build(show_key)
	return slot


## Use one heal of `path`, telling the player why not when it can't.
static func use(path: String) -> bool:
	var why := PlayerManager.use_consumable(path)
	if why != "":
		PlayerHud.show_notice(why)
	return why == ""


## The key bound to `action_name` ("Q"), or "" when it has none.
static func key_text(action_name: StringName) -> String:
	if not InputMap.has_action(action_name):
		return ""
	for event in InputMap.action_get_events(action_name):
		var key := event as InputEventKey
		if key:
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code)
	return ""


func _build(show_key: bool) -> void:
	custom_minimum_size = SLOT_SIZE
	size = SLOT_SIZE
	focus_mode = Control.FOCUS_NONE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.09, 0.85)
	style.border_color = Color(0.92, 0.92, 0.88, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, style)

	var item := load(item_path) as ItemData
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = item.texture if item else null
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)

	_count_label = _corner_label("Count", HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_BOTTOM, 14)
	if show_key:
		var key_label := _corner_label("Key", HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, 12)
		key_label.text = key_text(action)


func _corner_label(label_name: String, h: HorizontalAlignment, v: VerticalAlignment, font_size: int) -> Label:
	var label := Label.new()
	label.name = label_name
	label.horizontal_alignment = h
	label.vertical_alignment = v
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 3
	label.offset_right = -3
	label.offset_bottom = 1
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92, 1))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02, 1))
	label.add_theme_constant_override("outline_size", 3)
	add_child(label)
	return label


func _ready() -> void:
	UiInputRouter.bind(self, use_one)
	refresh()


## Counts are read from the bag each frame while shown: pickups, purchases,
## loads and the bag itself all change them, and the bag only signals when a
## stack runs out.
func _process(_delta: float) -> void:
	if is_visible_in_tree():
		refresh()


func refresh() -> void:
	var count := PlayerManager.item_count(item_path)
	if count == _count:
		return
	_count = count
	_count_label.text = str(count)
	modulate.a = 1.0 if count > 0 else EMPTY_ALPHA


func shown_count() -> int:
	return _count


func use_one() -> void:
	QuickHealSlot.use(item_path)
