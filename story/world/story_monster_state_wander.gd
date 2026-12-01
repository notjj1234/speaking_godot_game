class_name StoryMonsterStateWander
extends StoryMonsterState

var _goal := Vector2.ZERO
var _t := 0.0


func enter() -> void:
	_goal = monster.home + Vector2.from_angle(randf() * TAU) * randf_range(8.0, monster.wander_radius)
	_t = 2.5


func physics(delta: float) -> StoryMonsterState:
	if near_player():
		return state_machine.get_state("Chase")
	_t -= delta
	var to := _goal - monster.global_position
	if to.length() < 4.0 or _t <= 0.0:
		return state_machine.get_state("Idle")
	monster.velocity = to.normalized() * monster.speed * 0.6
	return null
