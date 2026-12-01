## Story levels' HUD (docs/story_mode/PLAN.md §3): a Quests button (opens
## QuestLogScreen), the main quest's goal and the story purse, in one row
## under the hearts; a GuidePointer arrow follows the goal's target node.
## Hidden while a dialog, a battle or a speech card is up. Fits 360 px.
class_name StoryHud
extends CanvasLayer

const TOP := 50.0
const MAX_W := 460.0

var _row: HBoxContainer
var _book: Button
var _goal: Label
var _coins: Label
var pointer: GuidePointer
var _goal_text := ""


static func refresh_all(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group("story_hud"):
		n.refresh()
	for n in tree.get_nodes_in_group("story_building"):
		n.refresh()
	for n in tree.get_nodes_in_group("story_level"):
		n.apply_conditionals()


func _init() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_to_group("story_hud")
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", DialogSystemNode.parchment_style(2, 10, 4))
	add_child(panel)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	panel.add_child(_row)
	_book = Button.new()
	_book.text = "Quests"
	_book.icon = StoryWords.icon("book")
	_book.custom_minimum_size = Vector2(88, 44)
	_book.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_book.add_theme_constant_override("icon_max_width", 24)
	_book.add_theme_font_size_override("font_size", 14)
	_book.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	_book.add_theme_stylebox_override("normal", DialogSystemNode.parchment_style(2, 6, 4))
	_book.add_theme_stylebox_override("hover", DialogSystemNode.parchment_style(2, 6, 4))
	_book.add_theme_stylebox_override("pressed", DialogSystemNode.parchment_style(3, 6, 4, Color(0.9, 0.95, 0.85)))
	_row.add_child(_book)
	_goal = Label.new()
	_goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# One line, trimmed: a wrapping label in a row has no width to wrap to.
	_goal.autowrap_mode = TextServer.AUTOWRAP_OFF
	_goal.clip_text = true
	_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_goal.custom_minimum_size = Vector2(60, 0)
	_goal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_goal.add_theme_font_size_override("font_size", 14)
	_goal.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	_row.add_child(_goal)
	_coins = Label.new()
	_coins.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coins.add_theme_font_size_override("font_size", 14)
	_coins.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	_row.add_child(_coins)
	UiInputRouter.bind_button(_book, _open_log)
	pointer = GuidePointer.new()
	add_child(pointer)
	pointer.follow(_target)
	get_viewport().size_changed.connect(_fit)
	refresh()
	_fit()


func _exit_tree() -> void:
	UiInputRouter.unbind(_book)


func refresh() -> void:
	if _goal == null:
		return
	_goal_text = StoryQuests.current_goal()
	_goal.text = _goal_text if _goal_text != "" else StoryChapters.title(StoryState.chapter)
	_coins.text = "%d coins" % PlayerManager.bonfire_points


func _process(_delta: float) -> void:
	var busy: bool = DialogSystem.is_open or not get_tree().get_nodes_in_group("story_battle").is_empty() \
		or bool(WordTracker.speech_challenge_active) or QuestLogScreen.is_open(get_tree())
	visible = not busy
	_coins.text = "%d coins" % PlayerManager.bonfire_points
	if StoryQuests.current_goal() != _goal_text:
		refresh()


## The guide arrow's target: the goal's node in this level, if any. A target
## can list several names ("ExitHideout|Tollmaster"): the first one found in
## this level wins, so a goal in the next level points at the way there.
func _target():
	if not visible:
		return null
	var names := StoryQuests.current_target()
	if names == "":
		return null
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for name_ in names.split("|", false):
		var n := scene.find_child(name_, true, false)
		if n is Node2D:
			return n
	return null


func _open_log() -> void:
	if not visible or DialogSystem.is_open:
		return
	QuestLogScreen.open(get_tree())


func row_rect() -> Rect2:
	return (_row.get_parent() as Control).get_global_rect() if _row else Rect2()


func _fit() -> void:
	var panel := _row.get_parent() as PanelContainer
	var view := get_viewport().get_visible_rect().size
	var w := minf(view.x - 24.0, MAX_W)
	# Clear of the hearts (top-left) and the mic plate (top-right).
	panel.custom_minimum_size = Vector2(w, 0)
	panel.size = Vector2(w, 0)
	panel.reset_size()
	panel.size = Vector2(w, panel.get_combined_minimum_size().y)
	panel.position = Vector2((view.x - w) * 0.5, TOP + (8.0 if view.x < MobileSafeLayout.NARROW_WIDTH else 0.0))
