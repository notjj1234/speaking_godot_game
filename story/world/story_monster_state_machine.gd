## StoryMonster's state machine, EnemyStateMachine-style: child states,
## DISABLED until initialize(), each state returns the next one or null.
class_name StoryMonsterStateMachine
extends Node

var states: Array[StoryMonsterState] = []
var current: StoryMonsterState


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED


func initialize(monster: StoryMonster) -> void:
	for c in get_children():
		if c is StoryMonsterState:
			c.monster = monster
			c.state_machine = self
			c.init()
			states.append(c)
	process_mode = Node.PROCESS_MODE_INHERIT
	if not states.is_empty():
		change_state(states[0])


func _process(delta: float) -> void:
	if current:
		change_state(current.process(delta))


func _physics_process(delta: float) -> void:
	if current:
		change_state(current.physics(delta))


func change_state(next: StoryMonsterState) -> void:
	if next == null or next == current:
		return
	if current:
		current.exit()
	current = next
	current.enter()


func get_state(state_name: String) -> StoryMonsterState:
	for s in states:
		if s.name == state_name:
			return s
	return null
