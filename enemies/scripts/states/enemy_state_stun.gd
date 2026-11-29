# enemy_state_stun
class_name EnemyStateStun extends EnemyState

@export var anim_name: String = "stun"
@export var knockback_speed: float = 200.0
@export var decelerate_speed: float = 10.0

@export_category("AI")

@export var next_state: EnemyState

const STUN_MAX_SEC := 0.45

var _damage_position: Vector2
var _direction: Vector2
var _animation_finished: bool = false
var _stun_elapsed: float = 0.0

func init() -> void:
	enemy.enemy_damaged.connect(_on_enemy_damaged)
	pass

func enter() -> void:
	enemy.invulnerable = true
	_animation_finished = false
	_stun_elapsed = 0.0
	
	# Enemy will follow the player based on its global position
	_direction = enemy.global_position.direction_to(_damage_position)
	
	enemy.set_direction(_direction)
	enemy.velocity = _direction * -knockback_speed
	
	enemy.update_animation(anim_name)
	if not enemy.animation_player.animation_finished.is_connected(_on_animation_finished):
		enemy.animation_player.animation_finished.connect(_on_animation_finished)
	
	pass

func exit() -> void:
	# A boss phase / split-spawn grace may still be running: it ends that itself.
	if not enemy.in_grace():
		enemy.invulnerable = false
	if enemy.animation_player.animation_finished.is_connected(_on_animation_finished):
		enemy.animation_player.animation_finished.disconnect(_on_animation_finished)
	pass

func process(_delta: float) -> EnemyState:
	_stun_elapsed += _delta
	# Hard cap so a missed animation_finished cannot leave the enemy unhittable.
	if _animation_finished or _stun_elapsed >= STUN_MAX_SEC:
		return next_state
	# Decrease velocity of enemy
	enemy.velocity *= State.decay_factor(decelerate_speed, _delta)
	return null

func physics(_delta: float) -> EnemyState:
	return null
	

func _on_animation_finished(_a: String) -> void:
	_animation_finished = true
	pass

func _on_enemy_damaged(hurt_box: HurtBox) -> void:
	_damage_position = hurt_box.global_position
	state_machine.change_state(self)
	pass
