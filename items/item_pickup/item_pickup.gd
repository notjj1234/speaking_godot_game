@tool

class_name ItemPickup extends CharacterBody2D


@export var item_data: ItemData: set = _set_item_data

@onready var area_2d: Area2D = $Area2D
@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var audio_stream_player_2d: AudioStreamPlayer2D = $AudioStreamPlayer2D

func _ready() -> void:
	_update_texture()
	if Engine.is_editor_hint():
		return
	area_2d.body_entered.connect(_on_body_entered)
	if item_data and item_data.weapon_id != "":
		WeaponDrops.lying[item_data.weapon_id] = true


func _exit_tree() -> void:
	if not Engine.is_editor_hint() and item_data and item_data.weapon_id != "":
		WeaponDrops.lying.erase(item_data.weapon_id)

func _physics_process(delta: float) -> void:
	var collision_info = move_and_collide(velocity * delta)
	if collision_info:
		velocity = velocity.bounce(collision_info.get_normal())
	velocity -= velocity * delta * 4
		
	
	pass



func _on_body_entered( b ) -> void:
	if b is Player:
		if item_data and item_data.weapon_id != "":
			_pick_up_weapon(item_data.weapon_id)
		elif item_data:
			if PlayerManager.INVENTORY_DATA.add_item(item_data) == true:
				item_picked_up()


## A dropped weapon goes straight into the hero's hand (a new toy should feel
## immediate); the Smith and the pause menu swap back. `cue` lets the horde's
## auto-collect use a smaller sound than the boss's victory fanfare.
func _pick_up_weapon(id: String, cue: StringName = &"victory") -> void:
	if not area_2d.body_entered.is_connected(_on_body_entered):
		return
	PlayerManager.unlock_weapon(id)
	PlayerManager.equip_weapon(id)
	Sfx.play(cue)
	var w := WeaponCatalog.get_weapon(id)
	PlayerHud.show_notice("You found a %s! Swap weapons at the Smith." % w.display_name)
	print("✅ ItemPickup: found weapon %s" % id)
	item_picked_up()

func item_picked_up() -> void:
	# Two bodies (or a re-entry) in the same frame must not pick it up twice.
	if not area_2d.body_entered.is_connected(_on_body_entered):
		return
	area_2d.body_entered.disconnect(_on_body_entered)
	audio_stream_player_2d.play()
	visible= false
	await audio_stream_player_2d.finished
	queue_free()
	pass


func _set_item_data(value: ItemData) -> void:
	item_data = value
	_update_texture()
	pass

func _update_texture() -> void:
	if item_data and sprite_2d:
		sprite_2d.texture = item_data.texture
