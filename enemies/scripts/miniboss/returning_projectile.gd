class_name ReturningProjectile
extends BossProjectile

## A Bone Drummer's bone: flies out, then after turn_after seconds turns round
## and homes back to its thrower (so it can hit on the way back too). Freed on
## reaching the thrower, on a wall, on the player, or at its lifetime.

const SPIN := 14.0
const CATCH_DISTANCE := 12.0

var thrower: Node2D
var turn_after: float = 0.9
var return_speed: float = 160.0
## Turned round yet (tests read it).
var has_turned := false
var _out_time := 0.0


func _physics_process(delta: float) -> void:
	_out_time += delta
	if not has_turned and _out_time >= turn_after:
		has_turned = true
	if has_turned:
		if not is_instance_valid(thrower):
			queue_free()
			return
		var home := thrower.global_position + Vector2(0.0, -12.0)
		if global_position.distance_to(home) <= CATCH_DISTANCE:
			queue_free()
			return
		velocity = global_position.direction_to(home) * return_speed
	rotation += SPIN * delta
	queue_redraw()
	super._physics_process(delta)
