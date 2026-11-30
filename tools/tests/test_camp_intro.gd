extends Node2D
## The camp's job badges and the one-time guided walk (players didn't know what
## the camp NPCs do). Run headless on a scratch copy only (the camp saves).

const STEPS := [[&"smith", "Smith"], [&"trainer", "Trainer"], [&"cook", "Cook"], [&"pip", "Collector"],
	[&"mira", "Tailor"], [&"tips", "Scout"], [&"fire", "CampFire"]]
const HELPERS := ["Smith", "Trainer", "Cook", "Tailor", "Collector", "Scout", "Bard", "CampFire", "Mirror"]

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _frames(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _visit_camp() -> Camp:
	PlayerManager.player_spawned = false
	LevelManager.load_new_level(TrainingState.CAMP_PATH, "", Vector2.ZERO)
	var timer := get_tree().create_timer(8.0, true, false, true)
	while timer.time_left > 0.0:
		var scene := get_tree().current_scene
		if scene is Camp and not LevelManager.is_loading:
			break
		await get_tree().process_frame
	await _frames(3)
	return get_tree().current_scene as Camp


func _run() -> void:
	get_tree().current_scene = null
	SettingsManager.tutorial_tips_seen = {}
	TrainingState.tour_mode = false
	var camp := await _visit_camp()
	_check("camp loaded", camp != null)
	if camp == null:
		_finish()
		return
	await _test_walk(camp)
	await _test_badges(camp)

	camp = await _visit_camp()
	_check("second visit: no walk", not camp.intro_running())

	SettingsManager.tutorial_tips_seen = {}
	camp = await _visit_camp()
	_check("skip: the walk shows a Skip chip", camp.intro_running() and camp.intro_banner.skip_button().visible)
	camp.intro_banner._on_skip_pressed()
	await _frames()
	_check("skip: ends the walk", not camp.intro_running())

	SettingsManager.tutorial_tips_seen = {}
	camp = await _visit_camp()
	DialogSystem.show_dialog("Wren", null, PackedStringArray(["Hi"]))
	await _frames()
	_check("talking to anyone ends the walk", not camp.intro_running())
	DialogSystem.close()
	await _frames()

	SettingsManager.tutorial_tips_seen = {}
	TrainingState.tour_mode = true
	camp = await _visit_camp()
	_check("tour visit: no walk", not camp.intro_running() and not TrainingState.tip_seen(Camp.INTRO_TIP))
	TrainingState.tour_mode = false
	_finish()


func _finish() -> void:
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _test_walk(camp: Camp) -> void:
	_check("walk: starts on the first visit", camp.intro_running())
	if not camp.intro_running():
		return
	_check("walk: marks itself and the death tip seen",
		TrainingState.tip_seen(Camp.INTRO_TIP) and TrainingState.tip_seen("camp_after_death"))
	_check("walk: opens with a welcome", camp.intro_coach.current_id() == &"welcome"
		and camp.intro_banner.current_text().begins_with("Welcome to camp!"), camp.intro_banner.current_text())
	PlayerManager.player.global_position = Vector2(304, 224)
	for step in STEPS:
		camp.intro_banner._on_tap()
		await _frames()
		var node := camp.get_node_or_null(step[1])
		_check("walk %s: in order" % step[0], camp.intro_coach.current_id() == step[0], str(camp.intro_coach.current_id()))
		var target = camp.intro_coach.current_point_target()
		_check("walk %s: the arrow points at %s's badge" % [step[0], step[1]], node != null and target is Vector2
			and absf(target.x - node.job_badge.global_position.x) < 1.0 and target.y < node.global_position.y,
			str(target))
		_check("walk %s: its job word shows" % step[0], node != null and node.job_badge.word_visible())
	var tailor := camp.get_node("Tailor")
	_check("walk: the last step hides earlier words", not tailor.job_badge.word_visible())
	camp.intro_banner._on_tap()
	await _frames(3)
	_check("walk: ends after the fire", not camp.intro_running())


func _test_badges(camp: Camp) -> void:
	var all_badged := true
	var missing := ""
	for helper in HELPERS:
		var node := camp.get_node_or_null(helper)
		var badge = node.get("job_badge") if node else null
		if not (badge is JobBadge) or badge.icon == null or badge.word == "":
			all_badged = false
			missing += helper + " "
	_check("badges: every helper has a job icon and word", all_badged, missing)
	var tailor := camp.get_node("Tailor")
	PlayerManager.player.global_position = Vector2(304, 224)
	await _frames()
	_check("badges: the icon always shows", tailor.job_badge.visible)
	_check("badges: the word hides when far", not tailor.job_badge.word_visible())
	PlayerManager.player.global_position = tailor.global_position + Vector2(0, 40)
	await _frames()
	_check("badges: the word shows when near", tailor.job_badge.word_visible())
	DialogSystem.show_dialog("Mira", null, PackedStringArray(["Hi"]))
	await _frames()
	_check("badges: hidden while a dialog is open", not tailor.job_badge.visible)
	DialogSystem.close()
	await _frames()
	_check("badges: back after it", tailor.job_badge.visible)
	PlayerManager.player.global_position = Vector2(304, 224)
	var fire := camp.get_node("CampFire")
	var mirror := camp.get_node("Mirror")
	var key := QuickHealSlot.key_text(&"interact")
	_check("prompts: the fire names the interact key", fire.prompt_label.text == "Rest [%s]" % key, fire.prompt_label.text)
	_check("prompts: the mirror too", mirror.prompt_label.text == "Look [%s]" % key, mirror.prompt_label.text)
