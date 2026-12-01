## Base battle state. Async work (speech, animations) runs from enter() and
## sets `next`; process() hands it to the machine once ready.
class_name BattleState
extends Node

var battle: BattleScreen
var state_machine: BattleStateMachine
var next: BattleState


func init() -> void:
	pass


func enter() -> void:
	pass


func exit() -> void:
	next = null


func process(_delta: float) -> BattleState:
	var n := next
	if n != null:
		next = null
	return n


func handle_input(_event: InputEvent) -> BattleState:
	return null


func go(state_name: String) -> void:
	next = state_machine.get_state(state_name)
