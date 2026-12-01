## Story quests: data + progress (StoryState.quests[id] = step index, or
## DONE). Each step has the quest log text, a short goal for the HUD pill and
## an optional target (a node name in the level) for the guide arrow.
class_name StoryQuests
extends RefCounted

const DONE := -1

const QUESTS := {
	# --- Prologue -------------------------------------------------------------
	"p_dream": {"title": "Nothing but a Dream", "icon": "crown", "chapter": 0, "main": true, "steps": [
		{"text": "No rain for a year, and the seed jar is empty. Grandma Hesk is calling you.", "goal": "Talk to Grandma Hesk", "target": "Hesk"},
		{"text": "Hesk gave you her reed baskets. Trade them for seed at the caravan on the east road.", "goal": "Trade at the caravan", "target": "Tobin"},
		{"text": "Tobin laughed: no words, no deal. A bard at the caravan fire was watching.", "goal": "Talk to the bard", "target": "Lyra"},
		{"text": "Lyra will teach you, but words need practice. Old Fenn has trouble at the reed bed.", "goal": "Help Old Fenn", "target": "Fenn"},
		{"text": "Slimes are eating the reeds the baskets are made from. Clear the reed bed.", "goal": "Clear the reed slimes", "target": "ReedBed"},
		{"text": "The reed bed is safe. Tell Fenn.", "goal": "Tell Fenn", "target": "Fenn"},
		{"text": "Now you have words. Trade your baskets with Tobin and buy seed.", "goal": "Trade with Tobin", "target": "Tobin"},
		{"text": "Bring the seed home to Grandma Hesk.", "goal": "Bring the seed home", "target": "Hesk"},
		{"text": "Rest by the village fire. At dawn, the road to market.", "goal": "Rest at the fire", "target": "RestFire"},
	]},
	"p_slimes": {"title": "Slimes in the Reeds", "icon": "slime", "chapter": 0, "steps": [
		{"text": "Slimes eat the river reeds. Clear them from the reed bed.", "goal": "Clear the slimes", "target": "ReedBed"},
		{"text": "Tell Fenn the reeds are safe.", "goal": "Talk to Fenn", "target": "Fenn"},
	]},
	"p_goat": {"title": "The Lost Goat", "icon": "goat", "chapter": 0, "steps": [
		{"text": "Little Pell lost the goat. Find it and call it home.", "goal": "Find the goat", "target": "Goat"},
		{"text": "Tell Pell the goat is home.", "goal": "Talk to Pell", "target": "Pell"},
	]},
	# --- Chapter 1 ------------------------------------------------------------
	"c1_market": {"title": "The Road to Market", "icon": "cart", "chapter": 1, "main": true, "steps": [
		{"text": "Dunmire gave you all its baskets. Walk the Reedway east to Cobbleford, the market town.", "goal": "Go to Cobbleford", "target": "ExitEast"},
		{"text": "Sell the village baskets to Marla at the market. Ask a fair price.", "goal": "Sell the baskets", "target": "Marla"},
		{"text": "A cart carries seed and tools home. Buy one from Bram the cartwright.", "goal": "Buy a cart", "target": "Bram"},
		{"text": "Buy a deed for land of your own from the town clerk. It costs twenty coins.", "goal": "Buy the land deed", "target": "Clerk"},
		{"text": "Goblins took your deed and your purse! Their hideout is in the reeds, south of the Reedway road.", "goal": "Get the deed back", "target": "ExitHideout|Tollmaster"},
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
		{"text": "Your land lies past Whisperwood. Sol's tool caravan went in, and so did you. Now everyone is lost. Find Wren, the scout who owes Lyra.", "goal": "Find Wren", "target": "Wren|ExitEast|ExitOut"},
		{"text": "Ask the forest hermit the way to the river.", "goal": "Ask for directions", "target": "Hermit"},
		{"text": "Give the caravan clear directions.", "goal": "Guide the caravan", "target": "Caravan"},
		{"text": "The Old Rootkeeper blocks the river road.", "goal": "Face the Rootkeeper", "target": "Rootkeeper"},
	]},
	"c3_plot": {"title": "A Plot of Mud", "icon": "farm", "chapter": 3, "main": true, "steps": [
		{"text": "Your land at last. Tam the builder stayed from Sol's caravan. Tell him what you need.", "goal": "Talk to Tam", "target": "Builder"},
		{"text": "Build a well and the first houses at the Kingdom board.", "goal": "Build houses", "target": "KingdomBoard"},
		{"text": "The Ashvale dam burst upstream! Stop the Flood Crown.", "goal": "Stop the flood", "target": "Floodcrown"},
		{"text": "People are coming up the road from Dunmire. Meet them.", "goal": "Meet Oda", "target": "Oda"},
	]},
	"c4_neighbours": {"title": "Neighbours", "icon": "deal", "chapter": 4, "main": true, "steps": [
		{"text": "Ashvale is rebuilding its dam and says the river is theirs. Go to the hearing in Ashvale.", "goal": "Go to the hearing", "target": "Judge|ExitNorth"},
		{"text": "You lost the first hearing. Find a witness who saw them close the river.", "goal": "Find a witness", "target": "Witness"},
		{"text": "Win the second hearing. Tell the judge what happened.", "goal": "Win the hearing", "target": "Judge"},
		{"text": "Corrin's champion, a gift from Varl, challenges you.", "goal": "Face the champion", "target": "Champion"},
	]},
	"c5_council": {"title": "The Council", "icon": "vote", "chapter": 5, "main": true, "steps": [
		{"text": "Your town needs a council. Ask Elder Brenna and Envoy Rask politely to join.", "goal": "Form the council", "target": "Elder|ExitSouth"},
		{"text": "Sable stole the treaty for Varl, and Varl cut the river. Win the valleys back.", "goal": "Talk to Envoy Rask", "target": "Envoy"},
		{"text": "Stop Sable at the old bridge, south of town.", "goal": "Stop Sable", "target": "Sable|ExitSouth"},
	]},
	"c6_crown": {"title": "Crown of Words", "icon": "crown", "chapter": 6, "main": true, "steps": [
		{"text": "Varl's soldiers hold the east pass. Speak to them, win them over.", "goal": "Win the soldiers", "target": "Soldier|ExitEast|ExitNorth"},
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
