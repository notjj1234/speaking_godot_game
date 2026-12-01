class_name SignatureDoubleCharge
extends MinibossSignature

## Standard-Bearer: every telegraphed charge (the Orc Warlord's move) is
## followed by a second one after a short re-telegraph, then a long stagger:
## the opening to hit back. Works through EnemyStateChaseOrc's follow-up
## exports, which stay 0 for every other orc.

const FOLLOW_UPS := 1
const RETELEGRAPH := 0.35
const RETELEGRAPH_PHASE2 := 0.25
const FINAL_STAGGER := 1.4


func setup() -> void:
	_configure(RETELEGRAPH)


func uses_windup() -> bool:
	return false


func on_phase(phase: int) -> void:
	super.on_phase(phase)
	_configure(RETELEGRAPH_PHASE2 if phase > 0 else RETELEGRAPH)


func orc_chase() -> EnemyStateChaseOrc:
	if enemy == null:
		return null
	return enemy.get_node_or_null("EnemyStateMachine/Chase") as EnemyStateChaseOrc


func _configure(retelegraph: float) -> void:
	var c := orc_chase()
	if c == null:
		return
	c.follow_up_charges = FOLLOW_UPS
	c.follow_up_telegraph = retelegraph
	c.final_stagger = FINAL_STAGGER
