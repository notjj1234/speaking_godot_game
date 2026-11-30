@tool
class_name TreasureChest extends Node2D
## Walk up and press F (interact) / tap Open. Gives `item_data` x `quantity` (into the
## bag), `gems` (straight to the purse) and/or a rare `sticker_id` for the
## title screen. Placed chests remember being opened (`IsOpen`); spawned ones
## (boss chest, horde bonus chests, Training) set `persistent = false`.

signal opened

const GEM_ITEM := preload("res://items/gem.tres")

@export var item_data: ItemData: set = _set_item_data
@export var quantity: int = 1 : set = _set_quantity
## Added to PlayerManager.bonfire_points (the camp purse) on open.
@export var gems: int = 0 : set = _set_gems
## A rare title-screen sticker unlocked on open (StickerCatalog).
@export var sticker_id: String = ""
## false: never read or written to the save (spawned chests).
@export var persistent: bool = true
## The boss chest: bigger and gold.
@export var big: bool = false : set = _set_big

var is_open: bool = false

@onready var sprite: Sprite2D = $ItemSprite
@onready var label: Label = $ItemSprite/Label
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var interact_area: Area2D = $Area2D
@onready var is_open_data: PersistentDataHandler = $IsOpen


func _ready() -> void:
	_update_texture()
	_update_label()
	_apply_big()
	if Engine.is_editor_hint():
		return
	interact_area.area_entered.connect(_on_area_enter)
	interact_area.area_exited.connect(_on_area_exit)
	if persistent:
		is_open_data.data_loaded.connect(set_chest_state)
		set_chest_state()
	else:
		animation_player.play("closed")


func set_chest_state() -> void:
	is_open = persistent and is_open_data.value
	if is_open:
		animation_player.play("opened")
	else:
		animation_player.play("closed")


func player_interact() -> void:
	if is_open == true:
		return
	is_open = true
	_set_open_prompt(false)
	if persistent:
		is_open_data.set_value()
	animation_player.play("open_chest")
	var gave := false
	if item_data and quantity > 0:
		PlayerManager.INVENTORY_DATA.add_item(item_data, quantity)
		gave = true
	if gems > 0:
		PlayerManager.bonfire_points += gems
		gave = true
	if sticker_id != "":
		var title := StickerCatalog.unlock(sticker_id)
		if title != "":
			PlayerHud.show_notice("New sticker: %s!" % title)
		gave = true
	if gave:
		Sfx.play(&"purchase")
	else:
		printerr("No Items in Chest")
		push_error("No Items in Chest")
	opened.emit()


func _on_area_enter(_a :Area2D) -> void:
	if not PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.connect(player_interact)
	_set_open_prompt(not is_open)

func _on_area_exit(_a: Area2D) -> void:
	if PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.disconnect(player_interact)
	_set_open_prompt(false)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	if PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.disconnect(player_interact)
	_set_open_prompt(false)


## Touch: the Interact button reads "Open" while a closed chest is in reach.
var _prompting := false

func _set_open_prompt(on: bool) -> void:
	if on == _prompting or not is_inside_tree():
		return
	_prompting = on
	for node in get_tree().get_nodes_in_group("touch_controls"):
		if node.has_method("set_talk_prompt"):
			node.set_talk_prompt(on, "Open")

func _set_item_data(value: ItemData) -> void:
	item_data = value
	_update_texture()

func _set_quantity(value: int) -> void:
	quantity = value
	_update_label()


func _set_gems(value: int) -> void:
	gems = value
	_update_texture()
	_update_label()


func _set_big(value: bool) -> void:
	big = value
	_apply_big()


func _apply_big() -> void:
	if not is_inside_tree():
		return
	var body := get_node_or_null("Sprite2D") as Sprite2D
	if body:
		body.scale = Vector2(1.5, 1.5) if big else Vector2.ONE
		body.modulate = Color(1.0, 0.86, 0.45) if big else Color.WHITE


func _update_texture() -> void:
	if sprite == null:
		return
	if item_data:
		sprite.texture = item_data.texture
	elif gems > 0:
		sprite.texture = GEM_ITEM.texture

func _update_label() -> void:
	if label:
		var n := quantity if item_data else gems
		if n < 1:
			label.text = ""
		else:
			label.text = "x" + str(n)
