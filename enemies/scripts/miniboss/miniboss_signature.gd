class_name MinibossSignature
extends Node

## A miniboss's signature move (HordeCurve.MINIBOSSES "signature"). Lives at
## EnemyStateMachine/Signature so the profile's tune ("Signature/cooldown": f)
## reaches it; the state machine ignores it (not an EnemyState). Built by
## MinibossSignatures.make. Same rhythm as BossRangedAttack: the cooldown runs
## while the player is in range, the wind-up waits for the chase's neutral
## phase and holds the body still (attack_hold) while it flashes, then
## perform() runs. Getting hit cancels a wind-up. Timers use delta, so a paused
## tree (speech challenge) freezes them and every refresh rate plays alike.
## Moves that are not "wind up, then act" (Double Charge, Frost Trail) return
## false from uses_windup() and do their own thing.

const FLASH := Color(1.7, 1.15, 1.05)

@export var cooldown: float = 4.0
@export var windup: float = 0.6
@export var min_range: float = 40.0
@export var max_range: float = 240.0

var enemy: Enemy
## Times perform() ran (tests read it).
var fired_count: int = 0
var _cooldown_left: float = 0.0
var _winding: bool = false
var _windup_left: float = 0.0
var _windup_target: Vector2 = Vector2.ZERO
var _holding: bool = false
var _flash: Tween


func _ready() -> void:
	enemy = get_parent().get_parent() as Enemy
	_cooldown_left = cooldown
	if enemy:
		enemy.enemy_damaged.connect(func(_hb: HurtBox): cancel())
	setup()


## Subclass hooks.
func setup() -> void:
	pass


func uses_windup() -> bool:
	return true


## True while a move is still playing out (a hop in the air): no new wind-up.
func busy() -> bool:
	return false


func on_windup_start(_at: Vector2) -> void:
	pass


func perform(_at: Vector2) -> void:
	pass


## Called by Enemy._advance_boss_phase with the new 0-based phase.
func on_phase(_phase: int) -> void:
	cancel()
	_cooldown_left = cooldown


func _on_cancel() -> void:
	pass


func chase() -> EnemyStateChase:
	if enemy == null or enemy.state_machine == null:
		return null
	return enemy.state_machine.current_state as EnemyStateChase


func _physics_process(delta: float) -> void:
	if enemy == null or enemy.dying:
		cancel()
		return
	if not uses_windup() or busy():
		return
	var c := chase()
	var target := PlayerManager.player
	if c == null or target == null:
		cancel()
		return
	if _winding:
		if not c.can_start_ranged():
			cancel()
			return
		_windup_left -= delta
		if enemy.set_direction(enemy.global_position.direction_to(target.global_position)):
			enemy.update_animation(c.anim_name)
		if _windup_left <= 0.0:
			_winding = false
			_end_flash()
			fired_count += 1
			perform(_windup_target)
			if not busy():
				hold(false)
			_cooldown_left = cooldown * randf_range(0.8, 1.2)
		return
	var dist := enemy.global_position.distance_to(target.global_position)
	if dist > max_range:
		return
	_cooldown_left -= delta
	if _cooldown_left <= 0.0 and dist >= min_range and c.can_start_ranged() and not enemy.attack_hold:
		_start_windup(target.global_position)


func _start_windup(at: Vector2) -> void:
	_winding = true
	_windup_left = windup
	_windup_target = at
	hold(true)
	if enemy.sprite:
		_flash = enemy.sprite.create_tween()
		_flash.set_loops()
		_flash.tween_property(enemy.sprite, "modulate", FLASH, 0.1)
		_flash.tween_property(enemy.sprite, "modulate", Color.WHITE, 0.1)
	on_windup_start(at)


## Interrupted (hit, phase change, chase left its neutral phase, death).
func cancel() -> void:
	if _winding:
		_winding = false
		_end_flash()
	if not busy():
		hold(false)
	_on_cancel()


func _end_flash() -> void:
	if _flash and _flash.is_valid():
		_flash.kill()
	_flash = null
	if enemy and enemy.sprite:
		enemy.sprite.modulate = Color.WHITE


## Only releases attack_hold this node set, never BossRangedAttack's or the entrance's.
func hold(on: bool) -> void:
	if enemy == null or on == _holding:
		return
	_holding = on
	enemy.attack_hold = on


func is_winding() -> bool:
	return _winding


## The body hurt box's damage (already capped at BOSS_MAX_HIT by the horde).
func body_damage() -> int:
	if enemy == null:
		return 1
	var hurt := enemy.get_node_or_null("HurtBox") as HurtBox
	return hurt.damage if hurt else 1


## A thrown shot parented to the boss (top_level), like BossRangedAttack's.
func throw(shot: BossProjectile, from: Vector2) -> void:
	enemy.add_child(shot)
	shot.global_position = from
	shot.reset_physics_interpolation()


func _exit_tree() -> void:
	cancel()
