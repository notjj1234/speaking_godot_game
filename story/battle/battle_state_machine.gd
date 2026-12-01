## The battle's state machine, in the player's pattern (child-node states,
## DISABLED until initialize(); each state returns the next one or null).
## BattleState uses instance vars (battle, state_machine) like EnemyState,
## not the player's shared static vars.
class_name BattleStateMachine
extends Node

var states: Array[BattleState] = []
var current: BattleState
var prev: BattleState


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED


func initialize(battle: BattleScreen) -> void:
	states.clear()
	for c in get_children():
		if c is BattleState:
			states.append(c)
	for s in states:
		s.battle = battle
		s.state_machine = self
		s.init()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not states.is_empty():
		change_state(states[0])


func _process(delta: float) -> void:
	if current:
		change_state(current.process(delta))


func _unhandled_input(event: InputEvent) -> void:
	if current:
		change_state(current.handle_input(event))


func change_state(next: BattleState) -> void:
	# The same state again re-enters it (the next party member's turn).
	if next == null:
		return
	if current:
		current.exit()
	prev = current
	current = next
	current.enter()


func get_state(state_name: String) -> BattleState:
	for s in states:
		if s.name == state_name:
			return s
	return null
