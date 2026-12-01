class_name SignatureHopSlam
extends MinibossSignature

## Slime Herald: marks the player's spot with a growing shadow ring, hops there
## in an arc and lands in a ring of globs (the Slime King's shots, thrown all
## round instead of aimed). Dodge: step out of the ring before it lands.

const HOP_SEC := 0.45
const HOP_HEIGHT := 22.0
const GLOB_SPEED := 70.0
const GLOB_LIFE := 1.4
const RING_RADIUS := 26.0
const RING_COLOR := Color(0.1, 0.0, 0.15, 0.5)
const RING_EDGE := Color(0.72, 0.28, 0.9, 0.9)

var globs: int = 6
var _hopping := false
var _hop_t := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _sprite_rest := Vector2.ZERO
var _ring: Node2D
## Landings so far (tests read it).
var landings := 0


func setup() -> void:
	cooldown = 4.5
	windup = 0.7
	min_range = 48.0
	max_range = 200.0


func busy() -> bool:
	return _hopping


func on_phase(phase: int) -> void:
	super.on_phase(phase)
	globs = 6 + 2 * phase


func on_windup_start(at: Vector2) -> void:
	var arena := enemy.horde_arena()
	_to = arena.nearest_open(at) if arena else at
	_free_ring()
	var ring := RingMarker.new()
	ring.top_level = true
	ring.z_index = 1
	ring.grow_sec = windup + HOP_SEC
	enemy.add_child(ring)
	ring.global_position = _to
	_ring = ring


func perform(_at: Vector2) -> void:
	_hopping = true
	_hop_t = 0.0
	_from = enemy.global_position
	if enemy.sprite:
		_sprite_rest = enemy.sprite.position
	hold(true)


func _physics_process(delta: float) -> void:
	if _hopping:
		if enemy == null or enemy.dying:
			_land(false)
			return
		_hop_t = minf(_hop_t + delta / HOP_SEC, 1.0)
		enemy.global_position = _from.lerp(_to, _hop_t)
		if enemy.sprite:
			enemy.sprite.position = _sprite_rest + Vector2(0.0, -sin(PI * _hop_t) * HOP_HEIGHT)
		if _hop_t >= 1.0:
			_land(true)
		return
	super._physics_process(delta)


func _land(slam: bool) -> void:
	_hopping = false
	if enemy and enemy.sprite:
		enemy.sprite.position = _sprite_rest
	_free_ring()
	hold(false)
	if not slam or enemy == null:
		return
	landings += 1
	var dmg := body_damage()
	for i in globs:
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / float(globs))
		var shot := BossProjectile.new()
		shot.setup(&"glob", dir * GLOB_SPEED, dmg, GLOB_LIFE)
		throw(shot, enemy.global_position + Vector2(0.0, -10.0) + dir * 14.0)
	print("✅ %s: hop slam, %d globs" % [enemy.boss_name, globs])


func _on_cancel() -> void:
	if not _hopping:
		_free_ring()


func _free_ring() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


func _exit_tree() -> void:
	_hopping = false
	super._exit_tree()
	_free_ring()


## The landing spot: a dark disc that grows to full size as the hop lands.
class RingMarker extends Node2D:
	var grow_sec := 1.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t = minf(_t + delta / maxf(grow_sec, 0.01), 1.0)
		queue_redraw()

	func _draw() -> void:
		var r := lerpf(6.0, SignatureHopSlam.RING_RADIUS, _t)
		draw_circle(Vector2.ZERO, r, SignatureHopSlam.RING_COLOR)
		draw_arc(Vector2.ZERO, SignatureHopSlam.RING_RADIUS, 0.0, TAU, 32, SignatureHopSlam.RING_EDGE, 1.0)
