class_name StoryMonsterStateIdle
extends StoryMonsterState

var _t := 0.0


func enter() -> void:
	monster.velocity = Vector2.ZERO
	_t = randf_range(0.8, 2.0)


func process(delta: float) -> StoryMonsterState:
	if near_player():
		return state_machine.get_state("Chase")
	_t -= delta
	return state_machine.get_state("Wander") if _t <= 0.0 else null
