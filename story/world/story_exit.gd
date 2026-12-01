## A region edge: walking into it travels to another story level, arriving at
## the Marker2D (group "story_spawn") named `marker` there. A `gate_flag`
## keeps it shut (with a hint line) until the story sets that flag.
class_name StoryExit
extends Area2D

@export_file("*.tscn") var target := ""
@export var marker := ""
@export var size := Vector2(32, 64)
@export var gate_flag := ""
@export var gate_hint := "Not yet."

var _armed := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	add_child(cs)
	body_entered.connect(_on_body)
	# Arriving on top of an exit must not bounce you straight back.
	await get_tree().create_timer(0.6).timeout
	_armed = true


func _on_body(body: Node) -> void:
	if not _armed or body != PlayerManager.player or target == "" or LevelManager.is_loading:
		return
	if gate_flag != "" and not bool(StoryState.flags.get(gate_flag, false)):
		PlayerHud.show_notice(gate_hint)
		var p := PlayerManager.player
		p.global_position += (p.global_position - global_position).normalized() * 12.0
		return
	StorySession.travel(target, marker)
