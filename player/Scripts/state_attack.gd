class_name State_Attack extends State

var attacking: bool = false

@export var attack_sound: AudioStream
@export_range(1, 20, 0.5) var decelerate_speed: float = 5.0

@onready var animation_player: AnimationPlayer = $"../../AnimationPlayer"
@onready var attack_anim: AnimationPlayer = $"../../Sprite2D/AttackEffectSprite/AnimationPlayer"

@onready var walk: State = $"../Walk"
@onready var idle: State = $"../Idle"
@onready var audio: AudioStreamPlayer2D = $"../../Audio/AudioStreamPlayer2D"

@onready var hurt_box: HurtBox = %AttackHurtBox

## Distance from the body to the hit circle with no weapon reach.
const BASE_REACH := 17.0
## A cast bends towards the nearest enemy within this angle of his facing.
const AIM_ASSIST_DEG := 45.0


func enter() -> void:
	var weapon := PlayerManager.current_weapon()
	var dir := player.anim_direction()
	# Body frames (and the swoosh) run at the weapon's speed: 0.3 s is the
	# animations' own length.
	var speed := 0.3 / maxf(weapon.swing_time, 0.05)
	animation_player.play("attack_" + dir, -1, speed)
	player.refresh_weapon()
	player.weapon_rig.swing(dir, weapon, weapon.swing_time)
	var casting := weapon.style == WeaponData.Style.CAST
	if not casting:
		attack_anim.play("attack_" + dir, -1, speed)
		attack_anim.get_parent().modulate = weapon.trail_color
		_place_hurt_box(dir, weapon)
	animation_player.animation_finished.connect(end_attack)

	# The weapon's own swing (the staff: its cast) and, on some swings, a shout.
	hurt_box.weapon_id = weapon.id
	Sfx.play_combat(StringName("weapon_%s_swing" % weapon.id))
	player.attack_voice()
	
	attacking = true
	
	await get_tree().create_timer(0.075).timeout
	if attacking and casting:
		_cast_bolt(weapon)
	elif attacking:
		hurt_box.damage = PlayerManager.roll_attack_damage()
		hurt_box.was_crit = PlayerManager.last_attack_was_crit
		hurt_box.monitoring = true

## The hit circle sits in front of him at the weapon's reach and size.
## (Under the flipped Sprite2D, "side" is always +x.)
func _place_hurt_box(dir: String, weapon: WeaponData) -> void:
	var reach := BASE_REACH + weapon.reach_bonus
	match dir:
		"down":
			hurt_box.position = Vector2(0, reach)
		"up":
			hurt_box.position = Vector2(0, -reach)
		_:
			hurt_box.position = Vector2(reach, 0)
	var shape := hurt_box.get_child(0) as CollisionShape2D
	if shape and shape.shape is CircleShape2D:
		(shape.shape as CircleShape2D).radius = weapon.hit_radius


## The staff's ranged shot: one bolt from the staff's head, aimed by
## _aim_direction. Lives in the level so it keeps flying after the swing.
func _cast_bolt(weapon: WeaponData) -> void:
	var level := player.get_parent()
	if level == null or weapon.projectile_speed <= 0.0:
		return
	var from := player.weapon_rig.tip_global_position()
	var dir := _aim_direction(from, player.cardinal_direction, weapon.projectile_range)
	var bolt := PlayerBolt.new()
	bolt.weapon_id = weapon.id
	bolt.setup_bolt(dir, weapon.projectile_speed, PlayerManager.roll_attack_damage(),
		PlayerManager.last_attack_was_crit, weapon.projectile_range / weapon.projectile_speed, weapon.trail_color)
	level.add_child(bolt)
	bolt.global_position = from
	# Physics interpolation would otherwise draw it sliding in from the origin.
	bolt.reset_physics_interpolation()


## Straight along `facing`, unless a live enemy is within `max_range` and
## AIM_ASSIST_DEG of it: then from `from` at the nearest such enemy's HitBox.
## Range and cone are judged from his body, not the staff's head, which
## already sits well forward of him.
func _aim_direction(from: Vector2, facing: Vector2, max_range: float) -> Vector2:
	var body := player.sprite.global_position
	var best_dir := facing.normalized()
	var best_dist := max_range
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.hp <= 0:
			continue
		var target := enemy.global_position
		if enemy.hit_box:
			target = enemy.hit_box.global_position
		var to := target - body
		var dist := to.length()
		if dist <= 0.0 or dist > best_dist:
			continue
		if rad_to_deg(absf(facing.angle_to(to))) > AIM_ASSIST_DEG:
			continue
		best_dist = dist
		best_dir = (target - from).normalized()
	return best_dir


func exit() -> void:
	animation_player.animation_finished.disconnect(end_attack)
	attacking = false
	hurt_box.monitoring = false

func process(_delta: float) -> State:
	player.velocity *= State.decay_factor(decelerate_speed, _delta)
	
	if attacking == false:
		if player.direction == Vector2.ZERO:
			return idle
		else:
			return walk
	
	return null

func physics(_delta: float) -> State:
	return null
	
func handle_input(_event: InputEvent) -> State:
	return null
	
func end_attack(_newAnimName: String) -> void:
	attacking = false
