extends Node
## Midpoint minibosses (HordeCurve.MINIBOSSES): the curve, the stage-10 fight
## end to end (no camp trip, the big chest, no boss weapon drop), and each
## signature move. Run headless on a scratch copy only (it writes user://):
##   Godot --headless --path <copy> res://tools/tests/test_miniboss.tscn

const HORDE := "res://levels/endless_horde/endless_horde.tscn"
const ORC := preload("res://enemies/orc/orc.tscn")
const FakeStt := preload("res://tools/tests/fake_stt_provider.gd")

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _await_scene(scene_name: String, limit: float) -> bool:
	var timer := get_tree().create_timer(limit, true, false, true)
	while timer.time_left > 0.0:
		var scene := get_tree().current_scene
		if scene and String(scene.name) == scene_name and not LevelManager.is_loading:
			return true
		await get_tree().process_frame
	return false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _run() -> void:
	_test_curve()
	await _test_returning_projectile()
	get_tree().current_scene = null
	var saved_provider: SttProvider = STTManager.provider
	var fake = FakeStt.new()
	STTManager.provider = fake
	var saved_progress: Dictionary = ProgressTracker.snapshot()
	ProgressTracker.load_from_save({})
	PlayerManager.player_spawned = false
	LevelManager.load_new_level(HORDE, "", Vector2.ZERO)
	_check("horde loaded", await _await_scene("EndlessHorde", 6.0))
	for i in 3:
		await get_tree().process_frame
	var horde := get_tree().current_scene
	await _test_stage_10(horde)
	await _test_bone_drummer(horde)
	await _test_standard_bearer(horde)
	await _test_frost_scout(horde)
	get_tree().paused = false
	ProgressTracker.load_from_save(saved_progress)
	STTManager.provider = saved_provider
	fake.free()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _test_curve() -> void:
	for s in [10, 30, 50, 70, 90, 110]:
		_check("stage %d is a miniboss stage" % s, HordeCurve.is_miniboss_stage(s))
		_check("stage %d is not a boss stage" % s, not HordeCurve.is_boss_stage(s))
		_check("stage %d quota is 1" % s, HordeCurve.retry_quota(s, false) == 1 and HordeCurve.retry_quota(s, true) == 1)
	for s in [0, 1, 9, 11, 20, 40, 29, 31]:
		_check("stage %d is no miniboss stage" % s, not HordeCurve.is_miniboss_stage(s))
		_check("stage %d has no miniboss" % s, HordeCurve.miniboss_for_stage(s).is_empty())
	var expect := {10: ["Slime Herald", "slime"], 30: ["Bone Drummer", "skeleton"],
			50: ["Standard-Bearer", "orc"], 70: ["Frost Scout", "bandit"], 90: ["Slime Herald", "slime"]}
	for s in expect:
		var mb := HordeCurve.miniboss_for_stage(s)
		_check("stage %d miniboss is %s" % [s, expect[s][0]], str(mb.get("name", "")) == expect[s][0], str(mb.get("name")))
		_check("stage %d kind is %s" % [s, expect[s][1]], HordeCurve.kind_for(s, 0) == expect[s][1], HordeCurve.kind_for(s, 0))
		# The miniboss wears its own arena boss's kind: it foreshadows that fight.
		var boss := HordeCurve.boss_for_stage(s + 10)
		_check("stage %d miniboss matches its boss's kind" % s, str(boss.get("kind")) == str(mb.get("kind")))
	for mb in HordeCurve.MINIBOSSES:
		var ascii := true
		for key in ["name", "notice"]:
			var t := str(mb.get(key, ""))
			ascii = ascii and t != ""
			for i in t.length():
				ascii = ascii and t.unicode_at(i) < 128
		_check("%s has ASCII name + notice" % mb.get("name"), ascii)
		_check("%s has two phases" % mb.get("name"), int(mb.get("phases", 0)) == 2)
		_check("%s builds a signature" % mb.get("name"),
				MinibossSignatures.make(StringName(mb.get("signature", &""))) != null)
		_check("%s sheet exists" % mb.get("name"), ResourceLoader.exists(str(mb.get("sheet", ""))), str(mb.get("sheet")))
	_check("stage 10 keeps its chest", HordeCurve.is_bonus_chest_stage(10))
	_check("stage 10 chest pays more than stage 5's",
			HordeCurve.bonus_chest_gems(10) == HordeCurve.bonus_chest_gems(5) + 1 + HordeCurve.MINIBOSS_CHEST_BONUS,
			str(HordeCurve.bonus_chest_gems(10)))
	_check("stage 15 chest has no bonus", HordeCurve.bonus_chest_gems(15) == 4)
	_check("unknown signature builds nothing", MinibossSignatures.make(&"nope") == null)


func _test_returning_projectile() -> void:
	var holder := Node2D.new()
	add_child(holder)
	var thrower := Node2D.new()
	holder.add_child(thrower)
	thrower.global_position = Vector2(-500, -500)
	var bone := ReturningProjectile.new()
	bone.setup(&"bone", Vector2(150, 0), 1, 3.0)
	bone.thrower = thrower
	bone.turn_after = 0.3
	holder.add_child(bone)
	bone.global_position = thrower.global_position + Vector2(0, -12)
	var far := 0.0
	var timer := get_tree().create_timer(2.5, true, false, true)
	while timer.time_left > 0.0 and is_instance_valid(bone):
		far = maxf(far, bone.global_position.x - thrower.global_position.x)
		await get_tree().physics_frame
	_check("boomerang flew out", far > 30.0, str(far))
	_check("boomerang came back to its thrower", not is_instance_valid(bone))
	holder.queue_free()


func _miniboss(horde: Node) -> Enemy:
	for c in horde.get_node("HordeEnemies").get_children():
		if c is Enemy and (c as Enemy).is_boss():
			return c
	return null


func _jump(horde: Node, stage: int) -> Enemy:
	get_tree().paused = false
	horde.call("_jump_to_stage", stage)
	var mb: Enemy = null
	var timer := get_tree().create_timer(4.0, true, false, true)
	while timer.time_left > 0.0 and mb == null:
		await get_tree().physics_frame
		mb = _miniboss(horde)
	for i in 5:
		await get_tree().physics_frame
	PlayerManager.set_health(999, 999)
	return mb


func _test_stage_10(horde: Node) -> void:
	var weapons_before: int = PlayerManager.owned_weapons.size()
	var mb := await _jump(horde, 10)
	var label := horde.get("_label") as Label
	_check("stage 10 label names the miniboss", label.text == "Stage 10 - Slime Herald", label.text)
	_check("one miniboss spawned", mb != null and mb.is_miniboss())
	if mb == null:
		return
	var enemies := horde.get_node("HordeEnemies").get_children().filter(func(c): return c is Enemy)
	_check("only the miniboss on stage 10", enemies.size() == 1, str(enemies.size()))
	_check("miniboss has 2 phases", mb.boss_phases == 2, str(mb.boss_phases))
	_check("miniboss is boss-sized", mb.scale == Vector2.ONE * HordeCurve.BOSS_SCALE)
	_check("miniboss wears its sheet", mb.get_node_or_null("Sprite2D/BossSprite") != null)
	var sig := mb.get_node_or_null("EnemyStateMachine/Signature")
	_check("Slime Herald has the Hop Slam", sig is SignatureHopSlam)
	_check("miniboss phase 1 band is 2", mb._phase_band() == 2)
	_check("miniboss stages play the miniboss track", horde.call("_music_for", 10) == &"miniboss"
			and horde.call("_music_for", 70) == &"miniboss" and horde.call("_music_for", 9) == &"meadow")
	_check("miniboss track is registered", MusicManager.TRACKS.has(&"miniboss"))
	if sig is SignatureHopSlam:
		var hop := sig as SignatureHopSlam
		var start := mb.global_position
		hop.perform(start + Vector2(30, 0))
		var globs := 0
		var timer := get_tree().create_timer(2.0, true, false, true)
		while timer.time_left > 0.0 and hop.landings == 0:
			await get_tree().physics_frame
		for c in mb.get_children():
			if c is BossProjectile and (c as BossProjectile).kind == &"glob":
				globs += 1
		_check("hop slam lands", hop.landings == 1)
		_check("hop slam moved the herald", mb.global_position.distance_to(start) > 10.0)
		_check("hop slam throws a ring of globs", globs >= 4, str(globs))
		_check("hop slam releases the hold", not mb.attack_hold)
		var phase_globs := []
		mb.boss_phase_changed.connect(func(_p, _n): phase_globs.append(hop.globs))
		# Drop this stage's coin drops so only the chest is checked.
		var killer := HurtBox.new()
		killer.damage = 99
		add_child(killer)
		_check("miniboss defeated by speaking", await _defeat_all(horde, killer))
		_check("phase 2 throws more globs", phase_globs == [8], str(phase_globs))
		killer.queue_free()
	# The destroy animation runs before the stage clears.
	var t0 := get_tree().create_timer(4.0, true, false, true)
	while t0.time_left > 0.0 and horde.get_node_or_null("BonusChest") == null:
		await get_tree().physics_frame
	_check("miniboss win: label cheers", label.text == "Slime Herald defeated!", label.text)
	var chest := horde.get_node_or_null("BonusChest") as TreasureChest
	_check("miniboss win: the big chest drops", chest != null and chest.big)
	_check("miniboss win: chest has the bonus", chest != null and chest.quantity == HordeCurve.bonus_chest_gems(10))
	var stage := -1
	var timer2 := get_tree().create_timer(4.0, true, false, true)
	while timer2.time_left > 0.0:
		await get_tree().physics_frame
		stage = int(horde.get("_stage"))
		if stage == 11:
			break
	_check("miniboss win: the run goes on to stage 11", stage == 11, str(stage))
	_check("miniboss win: no camp trip", String(get_tree().current_scene.name) == "EndlessHorde"
			and not bool(horde.get("_boss_exit")))
	_check("miniboss win: no boss recorded", ProgressTracker.boss_cleared_stage() == 0
			and ProgressTracker.boss_reward_pending() == 0)
	_check("miniboss win: no boss weapon drop", PlayerManager.owned_weapons.size() == weapons_before
			and WeaponDrops.lying.is_empty(), str(PlayerManager.owned_weapons))


func _defeat_all(horde: Node, killer: HurtBox) -> bool:
	var holder := horde.get_node("HordeEnemies")
	var timer := get_tree().create_timer(30.0, true, false, true)
	while timer.time_left > 0.0:
		PlayerManager.set_health(999, 999)
		var targets := holder.get_children().filter(
				func(c): return c is Enemy and not c.is_queued_for_deletion() and not c.dying)
		if targets.is_empty():
			return true
		var enemy := targets[0] as Enemy
		if enemy.invulnerable or get_tree().paused or WordTracker.speech_challenge_active:
			await get_tree().process_frame
			continue
		var destroy := enemy.get_node_or_null("EnemyStateMachine/Destroy")
		if destroy:
			var no_drops: Array[DropData] = []
			destroy.set("drops", no_drops)
		enemy._take_damage(killer)
		if WordTracker.speech_challenge_active:
			STTManager.listening_completed.emit(PlayerHud.target_sentence)
			await _wait(0.7)
		else:
			await get_tree().process_frame
	return false


func _test_bone_drummer(horde: Node) -> void:
	var mb := await _jump(horde, 30)
	_check("stage 30 spawns the Bone Drummer", mb != null and mb.boss_name == "Bone Drummer")
	if mb == null:
		return
	var sig := mb.get_node_or_null("EnemyStateMachine/Signature") as SignatureBoomerang
	_check("Bone Drummer has the Boomerang", sig != null)
	if sig == null:
		return
	sig.perform(mb.global_position + Vector2(0, 80))
	_check("boomerang thrown", sig.bones_in_flight().size() == 1, str(sig.bones_in_flight().size()))
	sig.on_phase(1)
	_check("phase 2 throws two bones", sig.bones == 2)


func _test_standard_bearer(horde: Node) -> void:
	var mb := await _jump(horde, 50)
	_check("stage 50 spawns the Standard-Bearer", mb != null and mb.boss_name == "Standard-Bearer")
	if mb == null:
		return
	_check("Standard-Bearer has the Double Charge",
			mb.get_node_or_null("EnemyStateMachine/Signature") is SignatureDoubleCharge)
	var chase := mb.get_node_or_null("EnemyStateMachine/Chase") as EnemyStateChaseOrc
	_check("bearer charges twice", chase != null and chase.follow_up_charges == 1)
	if chase == null:
		return
	get_tree().paused = true
	var P := EnemyStateChaseOrc.Phase
	chase.set("_phase", P.CHARGE)
	chase.set("_phase_timer", 0.0)
	chase.set("_charges_left", 1)
	var before := chase.charge_count
	chase.process(0.016)
	_check("first charge ends in a re-telegraph", chase.get("_phase") == P.TELEGRAPH
			and is_equal_approx(float(chase.get("_phase_timer")), chase.follow_up_telegraph))
	chase.set("_phase_timer", 0.0)
	chase.process(0.016)
	_check("second charge starts", chase.get("_phase") == P.CHARGE and chase.charge_count == before + 1)
	chase.set("_phase_timer", 0.0)
	chase.process(0.016)
	_check("then the long stagger", chase.get("_phase") == P.STAGGER
			and is_equal_approx(float(chase.get("_phase_timer")), SignatureDoubleCharge.FINAL_STAGGER))
	# A plain orc keeps one charge and its own stagger.
	var orc := ORC.instantiate() as Enemy
	horde.add_child(orc)
	await get_tree().process_frame
	var oc := orc.get_node_or_null("EnemyStateMachine/Chase") as EnemyStateChaseOrc
	_check("plain orc has no follow-up", oc != null and oc.follow_up_charges == 0)
	if oc:
		oc.relentless = true   # it never saw the player; don't let it give up mid-test
		oc.set("_phase", P.CHARGE)
		oc.set("_phase_timer", 0.0)
		oc.process(0.016)
		_check("plain orc staggers after one charge", oc.get("_phase") == P.STAGGER
				and is_equal_approx(float(oc.get("_phase_timer")), oc.stagger_duration))
	orc.queue_free()
	get_tree().paused = false


func _is_spike(c: Node) -> bool:
	return c is BossProjectile and (c as BossProjectile).kind == &"shard" \
		and (c as BossProjectile).velocity == Vector2.ZERO


func _test_frost_scout(horde: Node) -> void:
	var mb := await _jump(horde, 70)
	_check("stage 70 spawns the Frost Scout", mb != null and mb.boss_name == "Frost Scout")
	if mb == null:
		return
	var sig := mb.get_node_or_null("EnemyStateMachine/Signature") as SignatureFrostTrail
	var chase := mb.get_node_or_null("EnemyStateMachine/Chase") as EnemyStateChaseBandit
	_check("Frost Scout has the Frost Trail", sig != null and chase != null)
	_check("Frost Scout throws shards", mb.get_node_or_null("EnemyStateMachine/Ranged") is BossRangedAttack)
	if sig == null or chase == null:
		return
	get_tree().paused = true
	chase.set("_phase", EnemyStateChaseBandit.Phase.ORBIT)
	sig._physics_process(0.016)
	_check("no spikes while orbiting", sig.dropped == 0)
	if mb.state_machine.current_state == chase:
		chase.set("_phase", EnemyStateChaseBandit.Phase.DART_IN)
		_check("bandit reports the dart", chase.is_darting())
		sig._physics_process(0.016)
		mb.global_position += Vector2(20, 0)
		sig._physics_process(0.016)
		sig._physics_process(0.016)   # same spot: no extra spike
		_check("a dart drops a spike every step", sig.dropped == 2, str(sig.dropped))
		var spikes := mb.get_children().filter(_is_spike)
		_check("spikes stand still", spikes.size() == 2, str(spikes.size()))
		_check("spikes linger then go", spikes.size() > 0
				and is_equal_approx((spikes[0] as BossProjectile).lifetime, SignatureFrostTrail.LIFE))
	else:
		_check("scout is chasing", false, str(mb.state_machine.current_state))
	sig.on_phase(1)
	_check("phase 2 spikes last longer", sig.spike_life == SignatureFrostTrail.LIFE_PHASE2)
	get_tree().paused = false
