class_name Camp
extends Level
## Where an Endless Horde death (or a boss victory) lands you: a walkable camp
## with talking NPCs who sell upgrades and food, and a fire that sends you back
## to the fight.

signal _tour_talked

const HORDE_PATH := "res://levels/endless_horde/endless_horde.tscn"
const TITLE_PATH := "res://levels/title_screen/title_screen.tscn"

var _navigating := false
## Gems granted on arrival for a beaten boss; 0 means this visit is a death's.
var victory_gems: int = 0
const BOSS_CHEST := preload("res://interactables/treasure_chest/treasure_chest.tscn")
## Beside the fire, in front of where the hero arrives.
const BOSS_CHEST_POS := Vector2(344, 228)
## Guided Training's camp tour (TrainingState.tour_mode); null on normal visits.
var tour_coach: TrainingCoach
var tour_banner: CoachBanner
var tour_pointer: GuidePointer
var _tour_dialog_open := Callable()
var _tour_dialog_closed := Callable()
## The guided walk on the first camp visit (players didn't know what the camp
## NPCs do): the Trainer introduces each helper while the arrow points at it.
## Once ever (tip id INTRO_TIP in settings.cfg), never during the tour.
const INTRO_TIP := "camp_intro"
var intro_coach: TrainingCoach
var intro_banner: CoachBanner
var intro_pointer: GuidePointer
var _revealed: Array[JobBadge] = []

@onready var conversation: CampConversation = $CampConversation


func _ready() -> void:
	_prepare_ground()
	super()
	PlayerManager.revive_for_horde()
	_place_boss_chest()
	PlayerManager.convert_gems_to_points()
	# The boss reward stays pending (saved) until its chest is opened.
	SaveManager.save_game()
	conversation.action_chosen.connect(_on_fire_action)
	if TrainingState.tour_mode:
		_start_tour()
	elif not _start_intro():
		_show_tip()
	print("✅ Camp: rested, %d gems to spend" % PlayerManager.bonfire_points)


## At most one reminder per visit: the death tip first, the shop tip later.
func _show_tip() -> void:
	if not is_victory() and CoachTips.show_once(self, "camp_after_death", CoachTips.CAMP_AFTER_DEATH):
		return
	if PlayerManager.bonfire_points >= PlayerManager.upgrade_cost("might"):
		CoachTips.show_once(self, "shop_ready", CoachTips.SHOP_READY)


## The first camp visit outside the tour: a tap-through walk around camp.
## Returns false when it was already seen. Skip, talking to anyone or the fire
## ends it early.
func _start_intro() -> bool:
	if TrainingState.tip_seen(INTRO_TIP):
		return false
	TrainingState.mark_tip_seen(INTRO_TIP)
	# It says what the death tip would have said.
	TrainingState.mark_tip_seen("camp_after_death")
	var welcome := "Welcome to camp! Let me show you around."
	if not is_victory():
		welcome = "Welcome to camp! You kept your coins. Let me show you around."
	intro_banner = CoachBanner.new()
	add_child(intro_banner)
	intro_coach = TrainingCoach.new()
	add_child(intro_coach)
	intro_pointer = GuidePointer.new()
	add_child(intro_pointer)
	intro_coach.pointer = intro_pointer
	intro_coach.lessons = [
		{"id": &"welcome", "tap": true, "text": welcome},
		_intro_step(&"smith", ["Smith"], "The Smith sells weapons and makes you hit harder."),
		_intro_step(&"trainer", ["Trainer"], "The Trainer gives you more hearts and faster feet."),
		_intro_step(&"cook", ["Cook"], "The Cook sells apples and potions. They heal you."),
		_intro_step(&"pip", ["Collector"], "Pip sews bigger bags, so you can carry more heals."),
		_intro_step(&"mira", ["Tailor", "Mirror"], "Mira gives you a new look. So does the mirror."),
		_intro_step(&"tips", ["Scout", "Bard"], "Wren and Lyra share tips. Talk to them any time."),
		_intro_step(&"fire", ["CampFire"], "Ready? Go to the fire and choose Continue."),
	]
	intro_banner.set_skip(end_intro)
	intro_coach.finished.connect(end_intro)
	DialogSystem.opened.connect(end_intro)
	intro_coach.start(intro_banner)
	print("✅ Camp: guided walk started")
	return true


## One tap-through step: points at the first node's badge and shows the job
## word of every named node while it lasts.
func _intro_step(id: StringName, nodes: Array, text: String) -> Dictionary:
	return {"id": id, "tap": true, "text": text,
		"point": func(): return intro_point(get_node_or_null(nodes[0])),
		"begin": func(): _reveal(nodes)}


## The arrow sits above the job badge, so it never covers the word under it.
static func intro_point(node: Node2D):
	if node == null:
		return null
	var badge = node.get("job_badge")
	if badge is JobBadge:
		return badge.global_position + Vector2(0, -JobBadge.DISC_RADIUS)
	return node


func _reveal(nodes: Array) -> void:
	for badge in _revealed:
		if is_instance_valid(badge):
			badge.reveal(false)
	_revealed.clear()
	for node_name in nodes:
		var node := get_node_or_null(str(node_name))
		var badge = node.get("job_badge") if node else null
		if badge is JobBadge:
			badge.reveal(true)
			_revealed.append(badge)


func intro_running() -> bool:
	return intro_coach != null


func end_intro() -> void:
	if intro_coach == null:
		return
	_reveal([])
	if DialogSystem.opened.is_connected(end_intro):
		DialogSystem.opened.disconnect(end_intro)
	intro_pointer.clear()
	intro_banner.clear()
	for node in [intro_coach, intro_banner, intro_pointer]:
		node.queue_free()
	intro_coach = null
	intro_banner = null
	intro_pointer = null
	print("✅ Camp: guided walk ended")


## The end of Guided Training: talk to someone, buy something, then Fight.
func _start_tour() -> void:
	# First time only, and top-up only: replaying Training can't farm points.
	if not TrainingState.is_completed():
		var gift := PlayerManager.upgrade_cost("might") - PlayerManager.bonfire_points
		if gift > 0:
			PlayerManager.bonfire_points += gift
			Sfx.play(&"purchase")
			PlayerHud.show_notice("A gift: +%d coins to spend!" % gift)
	tour_banner = CoachBanner.new()
	add_child(tour_banner)
	tour_coach = TrainingCoach.new()
	add_child(tour_coach)
	tour_pointer = GuidePointer.new()
	add_child(tour_pointer)
	tour_coach.pointer = tour_pointer
	tour_coach.lessons = [
		{"id": &"talk", "goal": "Talk to someone", "begin": _tour_talk, "point": _nearest_npc,
			"text": "This is camp. Walk up to someone and talk to them. I've put a few coins in your pocket.",
			"touch_text": "This is camp. Walk up to someone and tap Talk. I've put a few coins in your pocket."},
		{"id": &"buy", "goal": "Buy something", "begin": func(): return conversation.purchase_made,
			"point": _point_buy,
			"text": "Buy something! You seal each deal by saying a phrase - more speaking practice."},
		{"id": &"fire", "goal": "Go to the fire", "point": func(): return get_node_or_null("CampFire"), "text": "When you're ready, go to the fire and choose Continue. Good luck out there!"},
	]
	tour_coach.start(tour_banner)
	# A conversation owns the screen: the coach steps aside until it closes.
	_tour_dialog_open = _on_tour_dialog.bind(true)
	_tour_dialog_closed = _on_tour_dialog.bind(false)
	DialogSystem.opened.connect(_tour_dialog_open)
	DialogSystem.closed.connect(_tour_dialog_closed)
	print("✅ Camp: guided tour started")


const TOUR_NPCS: Array[String] = ["Smith", "Trainer", "Cook"]


func _nearest_npc() -> Node2D:
	var player := PlayerManager.player
	var best: Node2D = null
	for npc_name in TOUR_NPCS:
		var npc := get_node_or_null(npc_name) as Node2D
		if npc == null:
			continue
		if best == null or (player and npc.global_position.distance_to(player.global_position)
				< best.global_position.distance_to(player.global_position)):
			best = npc
	return best


## While talking: a ring on the first choice chip; otherwise the nearest NPC.
func _point_buy():
	if DialogSystem.is_open and DialogSystem.choice_row and DialogSystem.choice_row.visible:
		for chip in DialogSystem.choice_row.get_children():
			if chip is Button and chip != DialogSystem.leave_button and chip.is_visible_in_tree():
				return chip
		return null
	if DialogSystem.is_open:
		return null
	return _nearest_npc()


func _process(_delta: float) -> void:
	if tour_banner and is_instance_valid(tour_banner) and tour_pointer:
		tour_banner.set_avoid(tour_pointer.world_target_rect())
	if intro_banner and intro_pointer:
		intro_banner.set_avoid(intro_pointer.world_target_rect())


func _on_tour_dialog(open: bool) -> void:
	if tour_banner and is_instance_valid(tour_banner):
		tour_banner.set_suppressed(open)


func _tour_talk() -> Signal:
	conversation.started.connect(_on_tour_conversation)
	return _tour_talked


func _on_tour_conversation(npc_id: String) -> void:
	if npc_id == "fire":
		return
	conversation.started.disconnect(_on_tour_conversation)
	_tour_talked.emit()


func music_track() -> StringName:
	return &"camp"


func is_victory() -> bool:
	return victory_gems > 0


## After a boss: a big gold chest holds the reward (gems + a rare sticker).
## The reward stays pending in ProgressTracker until it is opened, so leaving
## the camp (or reloading) keeps the chest for the next visit.
func _place_boss_chest() -> void:
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker == null or not tracker.has_method("boss_reward_pending"):
		return
	var stage := int(tracker.boss_reward_pending())
	if stage <= 0:
		return
	victory_gems = HordeCurve.boss_reward_gems(stage)
	var chest := BOSS_CHEST.instantiate() as TreasureChest
	chest.name = "BossChest"
	chest.persistent = false
	chest.big = true
	chest.gems = victory_gems
	chest.sticker_id = StickerCatalog.random_locked()
	chest.position = BOSS_CHEST_POS
	add_child(chest)
	chest.opened.connect(_on_boss_chest_opened.bind(stage), CONNECT_ONE_SHOT)
	Sfx.play(&"victory")
	PlayerHud.show_notice("Boss beaten! Open the big chest")
	print("✅ Camp: boss on stage %d beaten, chest of %d gems waiting" % [stage, victory_gems])


func _on_boss_chest_opened(stage: int) -> void:
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker and tracker.has_method("claim_boss_reward"):
		tracker.claim_boss_reward()
	PlayerHud.show_notice("Boss reward! +%d coins" % victory_gems)
	SaveManager.save_game()
	print("✅ Camp: boss chest for stage %d opened, +%d gems" % [stage, victory_gems])


## The camp reuses the Ashen Camp arena as its ground. Its props sort with the
## player, and its decorative fire gives way to the interactive CampFire.
func _prepare_ground() -> void:
	var decor := get_node_or_null("CampGround/Decor") as Node2D
	if decor == null:
		return
	decor.y_sort_enabled = true
	for child in decor.get_children():
		if String(child.name).begins_with("campfire"):
			child.visible = false


func _on_fire_action(action_id: String) -> void:
	match action_id:
		"fight":
			if TrainingState.tour_mode:
				TrainingState.mark_completed()
				TrainingState.tour_mode = false
				TrainingState.direct_start = true
			_leave(HORDE_PATH)
		"title":
			TrainingState.tour_mode = false
			_leave(TITLE_PATH)
		"journal":
			var tracker := get_node_or_null("/root/ProgressTracker")
			if tracker and tracker.has_method("show_journal"):
				tracker.show_journal()
		"look":
			# Mira the Tailor: the same screen as the mirror.
			LookScreen.open(self, false)


## Leaving the tour camp any way at all (fire, pause -> Main Menu, Load) ends
## the tour. Only the camp that ran it may clear the flag.
func _free_level() -> void:
	if tour_coach != null:
		TrainingState.tour_mode = false
		if _tour_dialog_open.is_valid() and DialogSystem.opened.is_connected(_tour_dialog_open):
			DialogSystem.opened.disconnect(_tour_dialog_open)
		if _tour_dialog_closed.is_valid() and DialogSystem.closed.is_connected(_tour_dialog_closed):
			DialogSystem.closed.disconnect(_tour_dialog_closed)
		if tour_pointer:
			tour_pointer.clear()
	end_intro()
	super()


func _leave(level_path: String) -> void:
	if _navigating:
		return
	_navigating = true
	PlayerManager.player_spawned = false
	LevelManager.load_new_level(level_path, "", Vector2.ZERO)
