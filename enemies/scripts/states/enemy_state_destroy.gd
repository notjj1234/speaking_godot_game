# enemy_state_destroy
class_name EnemyStateDestroy extends EnemyState

const PICKUP = preload("res://items/item_pickup/item_pickup.tscn")

@export var anim_name: String = "destroy"
@export var knockback_speed: float = 200.0
@export var decelerate_speed: float = 10.0

@export_category("AI")
@export_category("Item Drops")
@export var drops: Array[DropData]

var _damage_position: Vector2
var _direction: Vector2

func init() -> void:
	enemy.enemy_destroyed.connect(_on_enemy_destroyed)
	pass

func enter() -> void:
	enemy.invulnerable = true
	enemy.dying = true
	enemy.animation_player.process_mode = Node.PROCESS_MODE_ALWAYS
	
	#_direction = enemy.DIR_4[rand]
	
	# Enemy will follow the player based on its global position instead of dir4 rand
	_direction = enemy.global_position.direction_to(_damage_position)
	
	enemy.set_direction(_direction)
	enemy.velocity = _direction * -knockback_speed
	
	enemy.update_animation(anim_name)
	enemy.animation_player.animation_finished.connect(_on_animation_finished)
	Sfx.play_combat(StringName("enemy_%s_die" % enemy.sound_kind()), enemy.is_boss())
	# No "0/3" bar hanging over the death animation.
	if enemy.health_bar:
		enemy.health_bar.hide_bar()
	disable_hurt_box()
	if enemy.has_method("spawn_split_children"):
		enemy.spawn_split_children()
	drop_items()
	
	pass

func exit() -> void:
	
	pass

func process(_delta: float) -> EnemyState:
	# Decrease velocity of enemy
	enemy.velocity *= State.decay_factor(decelerate_speed, _delta)
	return null

func physics(_delta: float) -> EnemyState:
	return null
	
func _on_enemy_destroyed(hurt_box: HurtBox) -> void:
	_damage_position = hurt_box.global_position if is_instance_valid(hurt_box) else enemy.challenge_hit_position
	state_machine.change_state(self)
	

func _on_animation_finished(_a: String) -> void:
	enemy.queue_free()
	
	
func disable_hurt_box() -> void:
	var hurt_box: HurtBox = enemy.get_node_or_null("HurtBox")
	if hurt_box:
		hurt_box.monitoring = false

func drop_items() -> void:
	_drop_weapon()
	if drops.size() == 0:
		return
	
	for i in drops.size():
		if drops[i] == null or drops[i].item == null:
			continue
		var drop_count: int = drops[i].get_drop_count()
		for j in drop_count:
			var drop: ItemPickup = PICKUP.instantiate() as ItemPickup
			drop.item_data = drops[i].item
			enemy.get_parent().call_deferred("add_child", drop)
			drop.global_position = enemy.global_position
			# Queued after the deferred add_child, so it runs once the drop is in the tree.
			drop.call_deferred("reset_physics_interpolation")
			drop.velocity = enemy.velocity.rotated(randf_range(-1.5, 1.5)) * randf_range(0.9, 1.5)
	
	pass


## Rare weapon drop (always from a boss while any are left): horde only.
## Minibosses roll like normal enemies, so weapon income keeps its pacing.
func _drop_weapon() -> void:
	var id := WeaponDrops.roll(enemy.is_boss() and not enemy.is_miniboss(), WeaponDrops.rng, WeaponDrops.in_horde(get_tree()),
		WordTracker.horde_stage)
	if id == "":
		return
	var drop: ItemPickup = PICKUP.instantiate() as ItemPickup
	drop.item_data = WeaponCatalog.item_for(id)
	enemy.get_parent().call_deferred("add_child", drop)
	drop.global_position = enemy.global_position
	drop.call_deferred("reset_physics_interpolation")
	WeaponDrops.lying[id] = true
	print("✅ Enemy dropped weapon %s" % id)
