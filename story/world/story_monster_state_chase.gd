## Follows the hero while near, but never strays far from home: monsters
## guard their spot, so the road can be walked around them.
class_name StoryMonsterStateChase
extends StoryMonsterState

const LEASH := 2.2


func physics(_delta: float) -> StoryMonsterState:
	if not monster.can_chase():
		return state_machine.get_state("Idle")
	var to := monster.player_pos() - monster.global_position
	if to.length() > monster.chase_radius * 1.4 \
			or monster.global_position.distance_to(monster.home) > monster.chase_radius * LEASH:
		return state_machine.get_state("Wander")
	monster.velocity = to.normalized() * monster.speed
	return null
