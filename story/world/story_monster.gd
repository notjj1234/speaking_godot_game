## A monster roaming the overworld (visible, avoidable). Touching it starts
## its turn-based battle (BattleScreen); hitting it first with your weapon is
## a first strike. Not an Enemy: none of the horde's challenge or death code
## runs. States follow the EnemyStateMachine pattern (instance vars).
##
## persist_id: once beaten it never comes back (saved as beat_<id>); empty =
## it respawns when the region is entered again.
class_name StoryMonster
extends CharacterBody2D

@export var encounter := "slime_one"
@export var persist_id := ""
@export var wander_radius := 48.0
@export var chase_radius := 70.0
@export var speed := 26.0
## Only appears once this story flag is set ("" = always).
@export var requires_flag := ""
## A StoryLines script run after it is beaten (bosses).
@export var after_script := ""

var home := Vector2.ZERO
var sprite: Sprite2D
var machine: StoryMonsterStateMachine
var _busy := false
var _cooldown := 0.0
## Waiting (hidden, harmless) for requires_flag to be set during this visit.
var _dormant := false


func _ready() -> void:
	add_to_group("story_monster")
	if persist_id != "" and bool(StoryState.flags.get("beat_" + persist_id, false)):
		queue_free()
		return
	if requires_flag != "" and not bool(StoryState.flags.get(requires_flag, false)):
		_dormant = true
		visible = false
	home = global_position
	collision_layer = 0
	collision_mask = 16
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	shape.shape = circle
	add_child(shape)
	var lead: String = StoryMonsters.encounter(encounter).pack[0]
	var data := StoryMonsters.get_monster(lead)
	var art: Dictionary = data.art
	var shadow := Sprite2D.new()
	shadow.texture = load("res://player/Sprites/Shadow.png")
	shadow.modulate = Color(0, 0, 0, 0.5)
	add_child(shadow)
	sprite = Sprite2D.new()
	sprite.texture = load(str(art.sheet))
	sprite.hframes = int(art.hframes)
	sprite.vframes = int(art.vframes)
	sprite.frame = 0
	sprite.modulate = data.get("tint", Color.WHITE)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var cell := float(art.cell)
	sprite.scale = Vector2.ONE * (1.0 if cell == 64 else 0.6)
	sprite.position = Vector2(0, -cell * sprite.scale.y * 0.3)
	add_child(sprite)
	# Touch: the player's body (layer 1).
	var touch := Area2D.new()
	touch.collision_layer = 0
	touch.collision_mask = 1
	var ts := CollisionShape2D.new()
	var tc := CircleShape2D.new()
	tc.radius = 12.0
	ts.shape = tc
	touch.add_child(ts)
	add_child(touch)
	touch.body_entered.connect(_on_touch)
	# First strike: the hero's weapon (HurtBox, layer 256) hits this HitBox.
	var hb: HitBox = load("res://general_nodes/hit_box/hit_box.tscn").instantiate()
	var hs := CollisionShape2D.new()
	var hc := CircleShape2D.new()
	hc.radius = 14.0
	hs.shape = hc
	hs.position = Vector2(0, -8)
	hb.add_child(hs)
	add_child(hb)
	hb.damaged.connect(func(_h): _engage(true))
	machine = StoryMonsterStateMachine.new()
	for pair in [["Idle", StoryMonsterStateIdle], ["Wander", StoryMonsterStateWander], ["Chase", StoryMonsterStateChase]]:
		var st: StoryMonsterState = pair[1].new()
		st.name = pair[0]
		machine.add_child(st)
	add_child(machine)
	machine.initialize(self)
	if bool(StoryMonsters.encounter(encounter).get("boss", false)):
		sprite.scale *= 1.3


func _physics_process(delta: float) -> void:
	if _dormant:
		if bool(StoryState.flags.get(requires_flag, false)):
			_dormant = false
			visible = true
			_cooldown = 1.0
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	if not _busy:
		move_and_slide()
		if absf(velocity.x) > 1.0:
			sprite.flip_h = velocity.x < 0.0


func player_pos() -> Vector2:
	return PlayerManager.player.global_position if PlayerManager.player else global_position


func is_dormant() -> bool:
	return _dormant


func can_chase() -> bool:
	return not _dormant and not _busy and _cooldown <= 0.0 and not PlayerManager.dialog_open


func _on_touch(body: Node) -> void:
	if body == PlayerManager.player:
		_engage(false)


func _engage(first_strike: bool) -> void:
	if _dormant or _busy or _cooldown > 0.0 or PlayerManager.dialog_open or LevelManager.is_loading:
		return
	if not get_tree().get_nodes_in_group("story_battle").is_empty():
		return
	_busy = true
	velocity = Vector2.ZERO
	var battle := BattleScreen.start(self, encounter, {"first_strike": first_strike})
	var outcome: String = await battle.finished
	StoryWorld.after_battle(encounter, outcome)
	if persist_id != "" and (outcome == "won" or outcome == "peace"):
		StoryState.flags["beat_" + persist_id] = true
	StoryHud.refresh_all(get_tree())
	match outcome:
		"won", "peace":
			if after_script != "":
				var conv := get_tree().get_first_node_in_group("camp_conversation")
				if conv and conv.has_method("run_script"):
					conv.run_script(after_script)
			queue_free()
		"lost":
			StorySession.respawn_at_rest()
		_:
			# Ran away: it can't catch you for a moment.
			_cooldown = 3.0
			_busy = false
			modulate.a = 0.5
			await get_tree().create_timer(3.0).timeout
			if is_instance_valid(self):
				modulate.a = 1.0
