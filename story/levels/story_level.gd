## Base for every story-mode level. Its root name must never be "EndlessHorde"
## or "Training" (name-keyed horde / tutorial logic stays off).
## Adds the level's StoryConversation (unless the scene has one) and the
## StoryHud, and runs `enter_script` (StoryLines) once per arrival if set.
class_name StoryLevel
extends Level

## Opens "Make your hero!" first when the player never picked a look.
@export var offer_look_screen: bool = false
@export var level_music: StringName = &"meadow"
## A StoryLines script run on arrival (it decides itself whether to say
## anything, with "if" beats on flags).
@export var enter_script := ""
## Shown as the HUD title when no quest is active.
@export var region_name := ""
## The picture behind talks here (story/panels/bg_<id>.png) and the battle
## backdrop (story/panels/battle_<id>.png); both set by the map builder.
@export var default_panel := ""
@export var battle_backdrop := ""

var conversation: StoryConversation
var hud: StoryHud
## [node, parent] for children shown only while a story condition holds
## (metadata story_if = flag, story_ifnot = flag; set by the map builder).
var _conditionals: Array = []


func _ready() -> void:
	super()
	StorySession.on_level_ready(self)
	conversation = _find_conversation()
	if conversation == null:
		conversation = StoryConversation.new()
		conversation.name = "StoryConversation"
		add_child(conversation)
	hud = StoryHud.new()
	hud.name = "StoryHud"
	add_child(hud)
	if region_name != "":
		StoryState.flags["region"] = region_name
	add_to_group("story_level")
	_collect_conditionals()
	apply_conditionals()
	_arrive.call_deferred()


func _arrive() -> void:
	if offer_look_screen and not PlayerManager.look_chosen:
		await LookScreen.open(self, true).closed
	if enter_script != "" and is_inside_tree():
		# Wait for the fade-in to finish.
		while LevelManager.is_loading:
			await get_tree().process_frame
		if StoryLines.has_script(enter_script) and not conversation.is_active():
			conversation.run_script(enter_script)


func _collect_conditionals() -> void:
	for c in get_children():
		if c.has_meta("story_if") or c.has_meta("story_ifnot"):
			_conditionals.append([c, self])


## Shows / hides conditional children (NPCs who arrive later, the flood boss).
## A hidden node is taken out of the tree, so it can't be talked to or touched.
func apply_conditionals() -> void:
	for pair in _conditionals:
		var node: Node = pair[0]
		if not is_instance_valid(node):
			continue
		var want := true
		if node.has_meta("story_if"):
			want = bool(StoryState.flags.get(str(node.get_meta("story_if")), false))
		if node.has_meta("story_ifnot") and bool(StoryState.flags.get(str(node.get_meta("story_ifnot")), false)):
			want = false
		if want and node.get_parent() == null:
			pair[1].add_child(node)
		elif not want and node.get_parent() != null:
			node.get_parent().remove_child(node)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for pair in _conditionals:
			var node = pair[0]
			if is_instance_valid(node) and node.get_parent() == null:
				node.free()


func _find_conversation() -> StoryConversation:
	for n in get_tree().get_nodes_in_group("camp_conversation"):
		if n is StoryConversation and is_ancestor_of(n):
			return n
	return null


func _exit_tree() -> void:
	StorySession.on_level_exit(self)


func music_track() -> StringName:
	var music := get_node_or_null("/root/MusicManager")
	if music and music.get("TRACKS") is Dictionary and not (music.TRACKS as Dictionary).has(level_music):
		return &"meadow"
	return level_music
