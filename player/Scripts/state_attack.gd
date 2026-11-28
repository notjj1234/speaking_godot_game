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


func enter() -> void:
	var weapon := PlayerManager.current_weapon()
	var dir := player.anim_direction()
	# Body frames (and the swoosh) run at the weapon's speed: 0.3 s is the
	# animations' own length.
	var speed := 0.3 / maxf(weapon.swing_time, 0.05)
	animation_player.play("attack_" + dir, -1, speed)
	player.refresh_weapon()
	player.weapon_rig.swing(dir, weapon, weapon.swing_time)
	attack_anim.play("attack_" + dir, -1, speed)
	attack_anim.get_parent().modulate = weapon.trail_color
	_place_hurt_box(dir, weapon)
	animation_player.animation_finished.connect(end_attack)
	
	audio.stream = attack_sound
	audio.pitch_scale = randf_range(0.9, 1.1)
	audio.play()
	
	attacking = true
	
	await get_tree().create_timer(0.075).timeout
	if attacking:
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
