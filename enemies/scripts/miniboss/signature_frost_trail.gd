class_name SignatureFrostTrail
extends MinibossSignature

## Frost Scout: every dart-in (the Frost Bandit's lunge) leaves a line of
## still frost spikes that linger, so the path it took stays dangerous for a
## moment. Spikes are BossProjectiles with no speed (1 damage, freed on touch).

const SPACING := 14.0
const SPIKE_DAMAGE := 1
const LIFE := 1.8
const LIFE_PHASE2 := 2.6

var spike_life := LIFE
var _last_drop := Vector2.INF
## Spikes dropped so far (tests read it).
var dropped := 0


func uses_windup() -> bool:
	return false


func on_phase(phase: int) -> void:
	super.on_phase(phase)
	spike_life = LIFE_PHASE2 if phase > 0 else LIFE


func _physics_process(_delta: float) -> void:
	if enemy == null or enemy.dying:
		return
	var c := chase() as EnemyStateChaseBandit
	if c == null or not c.is_darting():
		_last_drop = Vector2.INF
		return
	var feet := enemy.global_position
	if _last_drop != Vector2.INF and feet.distance_to(_last_drop) < SPACING:
		return
	_last_drop = feet
	var spike := BossProjectile.new()
	spike.setup(&"shard", Vector2.ZERO, SPIKE_DAMAGE, spike_life)
	spike.rotation = -PI / 2.0
	throw(spike, feet + Vector2(0.0, -6.0))
	dropped += 1
