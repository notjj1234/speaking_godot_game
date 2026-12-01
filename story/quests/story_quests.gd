## Story quests: data + progress (StoryState.quests[id] = step index, or
## DONE). Each step has the quest log text, a short goal for the HUD pill and
## an optional target (a node name in the level) for the guide arrow.
class_name StoryQuests
extends RefCounted

const DONE := -1

const QUESTS := {
	# --- Prologue -------------------------------------------------------------
	"p_dream": {"title": "Nothing but a Dream", "icon": "crown", "chapter": 0, "main": true, "steps": [
		{"text": "Your family has no water and no seed. Talk to Mother Hesk at home.", "goal": "Talk to Hesk", "target": "Hesk"},
		{"text": "A traveller is at the dry well. Go and see.", "goal": "Go to the well", "target": "Lyra"},
		{"text": "Lyra will teach you the Common Word. Say your first words.", "goal": "Learn with Lyra", "target": "Lyra"},
		{"text": "Sell your baskets to the caravan trader, Tobin.", "goal": "Talk to Tobin", "target": "Tobin"},
		{"text": "Bring the seeds home to Hesk.", "goal": "Back to Hesk", "target": "Hesk"},
		{"text": "Rest by the fire. Tomorrow you take the road to market.", "goal": "Rest at the fire", "target": "RestFire"},
	]},
	"p_slimes": {"title": "Slimes in the Reeds", "icon": "slime", "chapter": 0, "steps": [
		{"text": "Old Fenn says slimes eat the river reeds. Clear them from the reed bed.", "goal": "Clear the slimes", "target": ""},
		{"text": "Tell Fenn the reeds are safe.", "goal": "Talk to Fenn", "target": "Fenn"},
	]},
	"p_goat": {"title": "The Lost Goat", "icon": "goat", "chapter": 0, "steps": [
		{"text": "Little Pell lost the goat. Find it and call it home.", "goal": "Find the goat", "target": "Goat"},
		{"text": "Tell Pell the goat is home.", "goal": "Talk to Pell", "target": "Pell"},
	]},
	# --- Chapter 1 ------------------------------------------------------------
	"c1_market": {"title": "The Road to Market", "icon": "cart", "chapter": 1, "main": true, "steps": [
		{"text": "Walk the Reedway to Cobbleford, the market town.", "goal": "Go to Cobbleford", "target": "ExitEast"},
		{"text": "Sell your baskets at the market. Ask for a fair price.", "goal": "Sell baskets", "target": "Marla"},
		{"text": "Buy a cart from the cartwright, Bram.", "goal": "Buy a cart", "target": "Bram"},
		{"text": "Ask the town clerk about land you could own.", "goal": "Ask the clerk", "target": "Clerk"},
		{"text": "On the road home, goblins stole your purse! Find their hideout on the Reedway.", "goal": "Find the goblins", "target": "Tollmaster"},
		{"text": "Bring the purse back to the clerk and buy the land deed.", "goal": "Buy the deed", "target": "Clerk"},
	]},
	"c1_bread": {"title": "Bread for the Road", "icon": "bread", "chapter": 1, "steps": [
		{"text": "The baker needs three eggs. Ask the farmer for eggs.", "goal": "Get eggs", "target": "Ada"},
		{"text": "Bring the eggs to the baker.", "goal": "Back to the baker", "target": "Baker"},
	]},
	"c1_colors": {"title": "The Dyer's Colours", "icon": "red_c", "chapter": 1, "steps": [
		{"text": "The dyer lost her colour names. Help her name four colours.", "goal": "Help the dyer", "target": "Dyer"},
	]},
	# --- Chapter 2-6 main lines (content: story_lines_later.gd) ---------------
	"c2_scout": {"title": "The Scout's Debt", "icon": "forest", "chapter": 2, "main": true, "steps": [
		{"text": "Escort the caravan into Whisperwood. Find Wren the scout at the forest gate.", "goal": "Meet Wren", "target": "Wren"},
		{"text": "The caravan is lost. Ask the forest folk for directions.", "goal": "Ask for directions", "target": "Hermit"},
		{"text": "Guide the caravan to the river with clear directions.", "goal": "Guide the caravan", "target": "Caravan"},
		{"text": "The Old Rootkeeper blocks the river road.", "goal": "Face the Rootkeeper", "target": "Rootkeeper"},
	]},
	"c3_plot": {"title": "A Plot of Mud", "icon": "farm", "chapter": 3, "main": true, "steps": [
		{"text": "Your land is waiting. Invite settlers to join you.", "goal": "Find settlers", "target": "Oda"},
		{"text": "Build the first houses. Tell the builders what you need.", "goal": "Build houses", "target": "Builder"},
		{"text": "The flood is coming! Stop the Flood Crown.", "goal": "Stop the flood", "target": "Floodcrown"},
		{"text": "Rebuild on higher ground with everyone.", "goal": "Rebuild", "target": "Oda"},
	]},
	"c4_neighbours": {"title": "Neighbours", "icon": "deal", "chapter": 4, "main": true, "steps": [
		{"text": "Ashvale says the river is theirs. Go to the hearing.", "goal": "Go to the hearing", "target": "Judge"},
		{"text": "You lost the first hearing. Find witnesses who saw what happened.", "goal": "Find witnesses", "target": "Witness"},
		{"text": "Win the second hearing. Tell the judge what happened.", "goal": "Win the hearing", "target": "Judge"},
		{"text": "Corrin's champion challenges you.", "goal": "Face the champion", "target": "Champion"},
	]},
	"c5_council": {"title": "The Council", "icon": "vote", "chapter": 5, "main": true, "steps": [
		{"text": "Your town needs a council. Ask each leader politely to join.", "goal": "Form the council", "target": "Elder"},
		{"text": "Sable sold the treaty to Varl! Talk to the valley leaders again.", "goal": "Renegotiate", "target": "Envoy"},
		{"text": "Stop Sable at the old bridge.", "goal": "Stop Sable", "target": "Sable"},
	]},
	"c6_crown": {"title": "Crown of Words", "icon": "crown", "chapter": 6, "main": true, "steps": [
		{"text": "Varl's soldiers hold the pass. Speak to them, win them over.", "goal": "Win the soldiers", "target": "Soldier"},
		{"text": "Face Marshal Varl Ironmouth.", "goal": "Face Varl", "target": "Varl"},
		{"text": "Give your speech before every valley.", "goal": "Your speech", "target": "Podium"},
	]},
}


static func start(id: String) -> void:
	if not QUESTS.has(id) or StoryState.quests.has(id):
		return
	StoryState.quests[id] = 0
	print("✅ Quest started: %s" % title(id))


static func set_step(id: String, step: int) -> void:
	if not QUESTS.has(id):
		return
	if is_done(id):
		return
	StoryState.quests[id] = clampi(step, 0, (QUESTS[id].steps as Array).size() - 1)


static func advance(id: String) -> void:
	if StoryState.quests.has(id) and not is_done(id):
		var next := int(StoryState.quests[id]) + 1
		if next >= (QUESTS[id].steps as Array).size():
			complete(id)
		else:
			StoryState.quests[id] = next


## True when it was not done before.
static func complete(id: String) -> bool:
	if not QUESTS.has(id) or is_done(id):
		return false
	StoryState.quests[id] = DONE
	print("✅ Quest done: %s" % title(id))
	return true


static func is_done(id: String) -> bool:
	return StoryState.quests.has(id) and int(StoryState.quests[id]) == DONE


static func is_active(id: String) -> bool:
	return StoryState.quests.has(id) and int(StoryState.quests[id]) >= 0


static func step(id: String) -> int:
	return int(StoryState.quests.get(id, -2))


static func title(id: String) -> String:
	return str(QUESTS.get(id, {}).get("title", id))


static func current_step_data(id: String) -> Dictionary:
	if not is_active(id):
		return {}
	var steps: Array = QUESTS[id].steps
	return steps[clampi(step(id), 0, steps.size() - 1)]


## Active quests, the main story first.
static func active_ids() -> Array:
	var out: Array = []
	for id in QUESTS:
		if is_active(id):
			out.append(id)
	out.sort_custom(func(a, b): return int(bool(QUESTS[a].get("main", false))) > int(bool(QUESTS[b].get("main", false))))
	return out


static func done_ids() -> Array:
	return QUESTS.keys().filter(func(id): return is_done(id))


## The pill: the main quest's goal (else the first active one's).
static func current_goal() -> String:
	var ids := active_ids()
	return str(current_step_data(ids[0]).get("goal", "")) if not ids.is_empty() else ""


static func current_target() -> String:
	var ids := active_ids()
	return str(current_step_data(ids[0]).get("target", "")) if not ids.is_empty() else ""
