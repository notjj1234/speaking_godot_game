class_name Player extends CharacterBody2D

var player_hud: PlayerHudUI = null  # Explicitly set the type to PlayerHudUI

signal direction_changed(new_direction: Vector2)
signal player_damaged(hurt_box: HurtBox)

const DIR_4 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

var cardinal_direction: Vector2 = Vector2.DOWN
var direction: Vector2 = Vector2.ZERO

var invulnerable: bool = false
var _invuln_token: int = 0
var hp: int = 6
var max_hp: int = 6

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var effect_animation_player: AnimationPlayer = $EffectAnimationPlayer
@onready var sprite: Sprite2D = $Sprite2D
@onready var state_machine: PlayerStateMachine = $StateMachine
@onready var hit_box: HitBox = $HitBox
@onready var weapon_rig: PlayerWeapon = $Sprite2D/WeaponRig

func _ready() -> void:
	PlayerManager.player = self
	state_machine.Initialize(self)
	hit_box.damaged.connect(_take_damage)
	PlayerManager.weapon_changed.connect(func(_id: String) -> void: refresh_weapon())
	refresh_weapon()
	PlayerManager.appearance_changed.connect(refresh_look)
	refresh_look()
	update_hp(99)  # Initialize HUD with current HP


## Dress him in PlayerManager.appearance (hair, clothes, hat...).
func refresh_look() -> void:
	var look := sprite.get_node_or_null("Look") as PlayerLook
	if look:
		look.apply(PlayerManager.appearance)

func _process(_delta: float) -> void:
	if PlayerManager.dialog_open:
		direction = Vector2.ZERO
		return
	if PlayerManager.voice_only:
		# Continuous voice move owns facing/anim. Never zero direction while
		# moving or Walk→Idle every frame and the walk animation never plays.
		direction = _continuous_move_direction
		return
	direction = Vector2(
		Input.get_axis("left", "right"),
		Input.get_axis("up", "down"),
	)
	# Optional mic + keyboard: WASD/arrows cancel voice continuous walk.
	if direction != Vector2.ZERO and _continuous_move_direction != Vector2.ZERO:
		stop_continuous_move()
		direction = Vector2(
			Input.get_axis("left", "right"),
			Input.get_axis("up", "down"),
		)

func set_direction(force_update: bool = false) -> bool:
	if direction == Vector2.ZERO and not force_update:
		refresh_weapon()
		return false

	var new_dir = cardinal_direction
	if direction != Vector2.ZERO:
		var input_dir = direction.normalized()

		if abs(input_dir.x) > abs(input_dir.y):
			new_dir = Vector2.LEFT if input_dir.x < 0 else Vector2.RIGHT
		else:
			new_dir = Vector2.UP if input_dir.y < 0 else Vector2.DOWN

	if new_dir == cardinal_direction and not force_update:
		refresh_weapon()
		return false

	cardinal_direction = new_dir
	direction_changed.emit(new_dir)
	sprite.scale.x = -1 if cardinal_direction == Vector2.LEFT else 1
	refresh_weapon()
	return true

func update_animation(state: String) -> void:
	if animation_player.current_animation != (state + "_" + anim_direction()):
		animation_player.play(state + "_" + anim_direction())

func anim_direction() -> String:
	if cardinal_direction == Vector2.DOWN:
		return "down"
	elif cardinal_direction == Vector2.UP:
		return "up"
	else:
		return "side"

## The hero shouts on about this share of her swings (the voice also has its
## own cooldown in Sfx), so it punctuates a fight without tiring.
const ATTACK_VOICE_CHANCE := 0.6
## A horde death: her cry plays, then the camp after this long.
const DEFEAT_CRY_SEC := 0.8

## Tests replace the defeat (normally GameOver.show_defeat) to time it.
var on_defeat: Callable = Callable()
var _defeat_token := 0


func attack_voice() -> void:
	if randf() < ATTACK_VOICE_CHANCE:
		Sfx.play_voice("attack")


func _take_damage(hurt_box: HurtBox) -> void:
	if invulnerable:
		return
	update_hp(-hurt_box.damage)

	if hp > 0:
		Sfx.play_voice("hurt")
		player_damaged.emit(hurt_box)
		return

	var scene := get_tree().current_scene
	if scene != null and scene.name == "EndlessHorde":
		# Skip player_damaged/stun: its make_invulnerable await would re-enable
		# the hitbox after bonfire revive and apply the killing blow again.
		cancel_invulnerability()
		invulnerable = true
		if hit_box:
			hit_box.monitoring = false
		var word_tracker := get_node_or_null("/root/WordTracker")
		if word_tracker:
			word_tracker.speech_challenge_active = false
		var stage := 1
		var stage_val = scene.get("_stage")
		if stage_val != null:
			stage = maxi(int(stage_val), 1)
		var tracker := get_node_or_null("/root/ProgressTracker")
		if tracker and tracker.has_method("record_horde_death"):
			tracker.record_horde_death(stage)
		# Her death cry first; the camp a beat later (only if still in this run).
		Sfx.play_voice("death")
		_defeat_token += 1
		var token := _defeat_token
		await get_tree().create_timer(DEFEAT_CRY_SEC, true, false, true).timeout
		if token != _defeat_token or not is_inside_tree() or get_tree().current_scene != scene:
			return
		if on_defeat.is_valid():
			on_defeat.call()
			return
		var game_over := get_node_or_null("/root/GameOver")
		if game_over and game_over.has_method("show_defeat"):
			game_over.show_defeat()
	else:
		# Practice: no death here, so a hurt cry (the HP refills).
		Sfx.play_voice("hurt")
		player_damaged.emit(hurt_box)
		update_hp(99)
		# Non-horde levels are practice: the full heal is a design rule, so
		# surface it instead of letting the HP bar silently refill.
		if player_hud != null and player_hud.has_method("show_practice_notice"):
			player_hud.show_practice_notice()

func update_hp(delta: int) -> void:
	hp = clampi(hp + delta, 0, max_hp)
	if player_hud != null:
		player_hud.update_hp(hp, max_hp)

func cancel_invulnerability() -> void:
	_invuln_token += 1
	invulnerable = false
	if hit_box:
		hit_box.monitoring = true

func make_invulnerable(_duration: float = 1.0) -> void:
	_invuln_token += 1
	var token := _invuln_token
	invulnerable = true
	if hit_box:
		hit_box.monitoring = false
	await get_tree().create_timer(_duration).timeout
	if token != _invuln_token:
		return
	invulnerable = false
	if hit_box:
		hit_box.monitoring = true

const VOICE_STEP_DISTANCE := 128.0
const VOICE_STEP_MAX_SEC := 2.0

## One voice "move" step. Rides the continuous move so it collides with walls
## (and stops at them) and freezes with the paused tree, then stops after
## VOICE_STEP_DISTANCE. The time cap ends a step held up by a wall or a pause.
func move_with_animation(direction_vector: Vector2) -> void:
	if PlayerManager.dialog_open:
		return
	var step_dir := direction_vector.normalized()
	start_continuous_move(step_dir)
	var start := global_position
	var elapsed := 0.0
	# is_inside_tree: the player is briefly orphaned while levels swap.
	while is_inside_tree() and _continuous_move_direction == step_dir \
			and global_position.distance_to(start) < VOICE_STEP_DISTANCE \
			and elapsed < VOICE_STEP_MAX_SEC:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	# Only end the step this call started; a newer command owns the move now.
	if _continuous_move_direction == step_dir:
		stop_continuous_move()


# Continuous movement for voice-only mode
var _continuous_move_direction: Vector2 = Vector2.ZERO
var _continuous_move_speed: float = 120.0

func start_continuous_move(direction_vector: Vector2) -> void:
	if PlayerManager.dialog_open:
		return
	_continuous_move_direction = direction_vector.normalized()
	direction = _continuous_move_direction
	set_direction(true)

	var walk_state = state_machine.get_node("Walk")
	if walk_state:
		state_machine.change_state(walk_state)
	update_animation("walk")


func stop_continuous_move() -> void:
	_continuous_move_direction = Vector2.ZERO
	direction = Vector2.ZERO
	var idle_state = state_machine.get_node("Idle")
	if idle_state:
		state_machine.change_state(idle_state)
	update_animation("idle")


func _physics_process(_delta: float) -> void:
	# Voice-driven movement owns velocity while it is active. Keyboard velocity
	# comes from the Walk state (see states/state_walk.gd), so never zero it
	# here or every physics tick would cancel keyboard movement.
	if PlayerManager.dialog_open:
		_continuous_move_direction = Vector2.ZERO
		velocity = Vector2.ZERO
	elif _continuous_move_direction != Vector2.ZERO:
		velocity = _continuous_move_direction * _continuous_move_speed
		# Keep walk anim alive even if the state machine briefly hiccups.
		if animation_player and not String(animation_player.current_animation).begins_with("walk"):
			update_animation("walk")
	move_and_slide()
	# Voice continuous move: stop when a wall blocks the intended direction
	# (avoids sliding forever against a wall until the player says "stop please").
	if _continuous_move_direction != Vector2.ZERO:
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			if col and col.get_normal().dot(_continuous_move_direction) < -0.5:
				stop_continuous_move()
				break

func attack_with_animation() -> void:
	if PlayerManager.dialog_open:
		return
	var attack_state = state_machine.get_node("Attack")
	if attack_state:
		state_machine.change_state(attack_state)
	else:
		print("Error: State machine missing 'Attack' state.")

func cardinal_to_relative(direction: Vector2) -> Vector2:
	match cardinal_direction:
		Vector2.UP:
			return Vector2.LEFT if direction == Vector2.LEFT else Vector2.RIGHT
		Vector2.DOWN:
			return Vector2.RIGHT if direction == Vector2.LEFT else Vector2.LEFT
		Vector2.RIGHT:
			return Vector2.UP if direction == Vector2.LEFT else Vector2.DOWN
		Vector2.LEFT:
			return Vector2.DOWN if direction == Vector2.LEFT else Vector2.UP
	return Vector2.ZERO


## Shows the held weapon: on his back between attacks, hidden while stunned.
## The swing itself is started by the Attack state (PlayerWeapon.swing).
func refresh_weapon() -> void:
	if weapon_rig == null:
		return
	var w := PlayerManager.current_weapon()
	if weapon_rig.weapon != w:
		weapon_rig.apply(w)
	var stunned := state_machine != null and state_machine.current_state is State_Stun
	weapon_rig.visible = not stunned
	weapon_rig.carry(anim_direction())


