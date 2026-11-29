class_name PlayerWeapon
extends Node2D
## The hero's weapon, drawn as its own sprite (the sword is no longer baked
## into his sheet). Between attacks it rides on his back; an attack swings it
## from his hand: a sweep (slash), a big overhead arc (chop) or a straight
## poke (thrust); a staff points and casts (see State_Attack). Lives under the player's Sprite2D, so facing left is just
## the sprite's flip. Angles: 0 = the weapon points up, positive = clockwise.

## Where the hand is (Sprite2D-local) for each facing while swinging, used for
## any body frame missing from HAND_BY_FRAME.
const HAND := {"down": Vector2(0, 4), "up": Vector2(0, -2), "side": Vector2(4, 2)}
## The glove's centre in each attack frame of PlayerSprite03.png, so the grip
## stays in his fist as the body frames move it. Up frames hide the hands
## behind the cape: those are an over-the-shoulder estimate.
const HAND_BY_FRAME := {
	21: Vector2(7.5, 1.5), 22: Vector2(-6.5, 7), 23: Vector2(-14.5, 4.5),
	24: Vector2(6, -1), 25: Vector2(0, -3), 26: Vector2(-6, -1),
	27: Vector2(8.5, 1.5), 28: Vector2(5.5, 5.5), 29: Vector2(0.5, 6.5),
}
## Swing arcs in degrees [start, end] per style and facing.
const ARCS := {
	WeaponData.Style.SLASH: {"down": [70.0, 230.0], "up": [70.0, -70.0], "side": [-20.0, 125.0]},
	WeaponData.Style.CHOP: {"down": [-10.0, 200.0], "up": [100.0, -100.0], "side": [-60.0, 140.0]},
}
## A thrust points straight at the target and pokes out this far.
const THRUST_ANGLE := {"down": 180.0, "up": 0.0, "side": 90.0}
const THRUST_DISTANCE := 10.0
## A cast points the same way with a short jab.
const CAST_DISTANCE := 4.0
## On his back: grip position and tilt per facing (head over the shoulder).
const CARRY := {"down": [Vector2(3, 3), 38.0], "up": [Vector2(2, 6), 26.0], "side": [Vector2(-4, 5), -24.0]}

var pivot: Node2D
var held: Sprite2D
var sparkles: CPUParticles2D
var weapon: WeaponData

var _swing_time := 0.0
var _swing_len := 0.0
var _dir := "down"


func _ready() -> void:
	pivot = Node2D.new()
	pivot.name = "Pivot"
	add_child(pivot)
	held = Sprite2D.new()
	held.name = "HeldWeapon"
	held.centered = false
	held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pivot.add_child(held)
	sparkles = CPUParticles2D.new()
	sparkles.name = "Sparkles"
	sparkles.emitting = false
	sparkles.amount = 14
	sparkles.lifetime = 0.45
	sparkles.local_coords = false
	sparkles.direction = Vector2(0, -1)
	sparkles.spread = 180.0
	sparkles.initial_velocity_min = 10.0
	sparkles.initial_velocity_max = 28.0
	sparkles.gravity = Vector2.ZERO
	sparkles.scale_amount_min = 1.0
	sparkles.scale_amount_max = 2.0
	sparkles.color = Color(0.9, 0.7, 1.0, 1.0)
	pivot.add_child(sparkles)
	set_process(false)


func apply(w: WeaponData) -> void:
	weapon = w
	if held == null or w == null:
		return
	held.texture = w.texture
	# Grip on the pivot (the hand); the head points "up".
	held.position = -w.grip
	sparkles.position = Vector2(0, -w.grip.y + 4.0)
	sparkles.color = w.trail_color if w.trail_color.a > 0.0 else Color(1, 1, 1, 1)


func is_swinging() -> bool:
	return _swing_len > 0.0


## Riding on his back between attacks.
func carry(dir: String) -> void:
	_dir = dir
	if is_swinging() or pivot == null:
		return
	var pose: Array = CARRY.get(dir, CARRY["down"])
	pivot.position = pose[0]
	pivot.rotation = deg_to_rad(pose[1])
	held.position = -weapon.grip if weapon else held.position
	# Seen from behind (facing up) the back is towards us.
	show_behind_parent = dir != "up"
	sparkles.emitting = false


func swing(dir: String, w: WeaponData, duration: float) -> void:
	if w != weapon:
		apply(w)
	_dir = dir
	_swing_time = 0.0
	_swing_len = maxf(duration, 0.05)
	if weapon:
		held.position = -weapon.grip
	# Swinging up means swinging away from us, behind his body.
	show_behind_parent = dir == "up"
	sparkles.emitting = w != null and w.sparkles
	_pose_at(0.0)
	set_process(true)


func _process(delta: float) -> void:
	if not is_swinging():
		set_process(false)
		return
	_swing_time += delta
	var t := clampf(_swing_time / _swing_len, 0.0, 1.0)
	_pose_at(t)
	if t >= 1.0:
		_swing_len = 0.0
		set_process(false)
		carry(_dir)


func _pose_at(t: float) -> void:
	if weapon == null:
		return
	var hand := hand_position()
	pivot.rotation = swing_angle_at(weapon, _dir, t)
	var push := thrust_offset_at(weapon, t)
	pivot.position = hand + Vector2(0, -push).rotated(pivot.rotation)


## Where his fist is now: read from the body frame being drawn.
func hand_position() -> Vector2:
	var body := get_parent() as Sprite2D
	var hand: Vector2 = HAND_BY_FRAME[body.frame] if body and HAND_BY_FRAME.has(body.frame) else HAND.get(_dir, HAND["down"])
	# The girl's body is narrower: her fist sits closer to the middle.
	if body and LookCatalog.is_girl(PlayerManager.appearance):
		hand.x += LookCatalog.girl_shift_x(body.frame, 32.0 + hand.x)
	return hand


## The weapon's head (top of its sprite) in global space; a cast fires from here.
func tip_global_position() -> Vector2:
	if weapon == null or pivot == null:
		return global_position
	return pivot.to_global(Vector2(0, -weapon.grip.y))


## The pivot angle (radians) at swing progress t (0..1). Eased out: fast
## start, soft finish.
func swing_angle_at(w: WeaponData, dir: String, t: float) -> float:
	if w.style == WeaponData.Style.THRUST or w.style == WeaponData.Style.CAST:
		return deg_to_rad(THRUST_ANGLE.get(dir, 180.0))
	var arc: Array = ARCS[w.style].get(dir, ARCS[w.style]["down"])
	var e := 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 2.0)
	return deg_to_rad(lerpf(arc[0], arc[1], e))


## How far (px) a thrust or cast has poked out at progress t: out and back.
func thrust_offset_at(w: WeaponData, t: float) -> float:
	var distance := 0.0
	if w.style == WeaponData.Style.THRUST:
		distance = THRUST_DISTANCE
	elif w.style == WeaponData.Style.CAST:
		distance = CAST_DISTANCE
	return sin(clampf(t, 0.0, 1.0) * PI) * distance
