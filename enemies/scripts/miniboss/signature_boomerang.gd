class_name SignatureBoomerang
extends MinibossSignature

## Bone Drummer: a drum-beat wind-up, then a bone thrown at the player that
## flies out and comes back (the Bone Captain's bone throw, but you dodge it
## twice). Phase 2 throws two, fanned.

const SPEED := 150.0
const TURN_AFTER := 0.9
const LIFE := 3.0
const FAN_DEG := 20.0

var bones := 1


func setup() -> void:
	cooldown = 3.6
	windup = 0.6
	min_range = 40.0
	max_range = 220.0


func on_phase(phase: int) -> void:
	super.on_phase(phase)
	bones = 1 + phase


func perform(at: Vector2) -> void:
	var chest := enemy.global_position + Vector2(0.0, -12.0)
	var aim := chest.direction_to(at + Vector2(0.0, -11.0))
	var dmg := body_damage()
	for i in bones:
		var off := 0.0 if bones == 1 else lerpf(-FAN_DEG, FAN_DEG, float(i) / float(bones - 1))
		var dir := aim.rotated(deg_to_rad(off))
		var bone := ReturningProjectile.new()
		bone.setup(&"bone", dir * SPEED, dmg, LIFE)
		bone.thrower = enemy
		bone.turn_after = TURN_AFTER
		throw(bone, chest + dir * 18.0)
	print("✅ %s: bone boomerang x%d" % [enemy.boss_name, bones])


func bones_in_flight() -> Array[ReturningProjectile]:
	var out: Array[ReturningProjectile] = []
	if enemy:
		for c in enemy.get_children():
			if c is ReturningProjectile and not c.is_queued_for_deletion():
				out.append(c)
	return out
