class_name CampMirror
extends Node2D
## The camp's standing mirror: walk up and press the interact key (F) / Look to change the hero's
## hair, clothes and gear (LookScreen). Same interaction pattern as CampFire.

## Loaded on first use, so the camp doesn't compile the whole look screen.
const LOOK_SCREEN_PATH := "res://gui/look_screen/look_screen.gd"

const BADGE_ICON := preload("res://npc/sprites/job_icons/shirt.png")
const BADGE_HEIGHT := -74.0

var _player_in_range := false
var _screen: CanvasLayer = null
var job_badge: JobBadge

@onready var interact_area: Area2D = $InteractArea
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	interact_area.area_entered.connect(_on_area_enter)
	interact_area.area_exited.connect(_on_area_exit)
	prompt_label.visible = false
	prompt_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_label.text = CampFire.prompt_text("Look")
	job_badge = JobBadge.make(BADGE_ICON, "New look", BADGE_HEIGHT)
	add_child(job_badge)


func _exit_tree() -> void:
	if PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.disconnect(player_interact)


func player_interact() -> void:
	if PlayerManager.dialog_open or is_instance_valid(_screen):
		return
	_set_prompt(false)
	var script := load(LOOK_SCREEN_PATH) as GDScript
	_screen = script.open(get_tree().current_scene if get_tree().current_scene else self, false)
	_screen.closed.connect(func() -> void: _set_prompt(_player_in_range))


func _on_area_enter(_a: Area2D) -> void:
	_player_in_range = true
	if not PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.connect(player_interact)
	_set_prompt(true)


func _on_area_exit(_a: Area2D) -> void:
	_player_in_range = false
	if PlayerManager.interact_pressed.is_connected(player_interact):
		PlayerManager.interact_pressed.disconnect(player_interact)
	_set_prompt(false)


func _set_prompt(active: bool) -> void:
	if not is_inside_tree():
		return
	prompt_label.visible = active and not PlayerManager.dialog_open
	for node in get_tree().get_nodes_in_group("touch_controls"):
		if node.has_method("set_talk_prompt"):
			node.set_talk_prompt(active, "Look")
