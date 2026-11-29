class_name PlayerBolt
extends BossProjectile

## The Magic staff's shot. Reuses BossProjectile's flight, wall sweep, lifetime
## and hit-then-free, but hits enemy HitBoxes (layer 9) instead of the player.
## Built in code by State_Attack and parented to the level, never to
## HordeEnemies (that container's child count gates the stage clear).

const BOLT_GROUP := &"player_bolt"
const BOLT_RADIUS := 5.0

var color: Color = Color(0.78, 0.5, 1.0)
var _spent := false


func setup_bolt(dir: Vector2, speed: float, bolt_damage: int, crit: bool, bolt_lifetime: float, bolt_color: Color) -> void:
	velocity = dir.normalized() * speed
	damage = bolt_damage
	was_crit = crit
	lifetime = bolt_lifetime
	color = bolt_color
	top_level = true
	z_index = 5
	collision_layer = 0
	collision_mask = 256  # Enemy HitBoxes, as the melee AttackHurtBox uses
	monitorable = false
	rotation = velocity.angle()
	_circle = CircleShape2D.new()
	_circle.radius = BOLT_RADIUS
	var shape := CollisionShape2D.new()
	shape.shape = _circle
	add_child(shape)
	add_to_group(BOLT_GROUP)


## One enemy per bolt, even when two HitBoxes overlap it in the same frame.
func _area_entered(a: Area2D) -> void:
	if _spent or not (a is HitBox):
		return
	_spent = true
	super(a)


func _draw() -> void:
	draw_set_transform(Vector2(0.0, SHADOW_DROP).rotated(-rotation), -rotation, Vector2.ONE)
	draw_rect(Rect2(-3, -1, 6, 2), SHADOW)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(-5, -3, 10, 6), OUTLINE)
	draw_rect(Rect2(-4, -4, 8, 8), OUTLINE)
	draw_rect(Rect2(-4, -2, 8, 4), color)
	draw_rect(Rect2(-3, -3, 6, 6), color)
	draw_rect(Rect2(-8, -1, 4, 2), color.darkened(0.3))
	draw_rect(Rect2(0, -2, 2, 2), Color.WHITE)
