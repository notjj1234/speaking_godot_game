## The kingdom the hero founds (docs/story_mode/PLAN.md §3, from chapter 3).
## StoryState.kingdom = {founded, name, settlers[], buildings{id: level}}.
## Each building is raised by a speaking task at the Kingdom board
## (KingdomScreen): say its order phrase, pay its coins and materials.
class_name StoryKingdom
extends RefCounted

## word = what you say to order it; needs = settlers needed; perk = what it does.
const BUILDINGS := {
	"well": {"name": "Well", "icon": "well", "word": "k_build_well", "cost": 15, "needs": 1,
		"perk": "Clean water. Resting heals everyone fully, anywhere in the hamlet."},
	"houses": {"name": "Houses", "icon": "home", "word": "k_build_houses", "cost": 25, "needs": 2,
		"perk": "Room for more settlers."},
	"farm": {"name": "Farm", "icon": "farm", "word": "k_build_farm", "cost": 30, "needs": 3,
		"perk": "Food: 2 apples every time you rest."},
	"market": {"name": "Market", "icon": "shop", "word": "k_build_market", "cost": 40, "needs": 4,
		"perk": "Your own store, with cheaper potions."},
	"school": {"name": "School", "icon": "school", "word": "k_build_school", "cost": 50, "needs": 5,
		"perk": "Lessons: +25% XP from every battle."},
	"wall": {"name": "Wall", "icon": "wall", "word": "k_build_wall", "cost": 60, "needs": 6,
		"perk": "Safety: monsters near the hamlet are weaker."},
	"hall": {"name": "Council Hall", "icon": "castle", "word": "k_build_hall", "cost": 80, "needs": 7,
		"perk": "A place for the council (chapter 5)."},
}
const ORDER := ["well", "houses", "farm", "market", "school", "wall", "hall"]


static func founded() -> bool:
	return bool(StoryState.kingdom.get("founded", false))


static func settlers() -> Array:
	return StoryState.kingdom.get("settlers", [])


static func has_building(id: String) -> bool:
	return (StoryState.kingdom.get("buildings", {}) as Dictionary).has(id)


static func built() -> Array:
	return ORDER.filter(func(id): return has_building(id))


## "" when it can be built, else why not.
static func refusal(id: String) -> String:
	if not founded():
		return "There is no kingdom yet."
	if has_building(id):
		return "Already built."
	var b: Dictionary = BUILDINGS[id]
	if settlers().size() < int(b.needs):
		return "You need %d settlers (you have %d)." % [int(b.needs), settlers().size()]
	if PlayerManager.bonfire_points < int(b.cost):
		return "You need %d coins (you have %d)." % [int(b.cost), PlayerManager.bonfire_points]
	return ""


static func build(id: String) -> bool:
	if refusal(id) != "":
		return false
	PlayerManager.bonfire_points -= int(BUILDINGS[id].cost)
	var b: Dictionary = StoryState.kingdom.get("buildings", {})
	b[id] = 1
	StoryState.kingdom["buildings"] = b
	print("✅ Kingdom: built the %s" % BUILDINGS[id].name)
	return true


## A conversation beat: {"kingdom": "found", "name": n} / "settler" + "id" / "build" + "id".
static func apply(beat: Dictionary) -> void:
	match str(beat.kingdom):
		"found":
			StoryState.kingdom["founded"] = true
			StoryState.kingdom["name"] = str(beat.get("name", "New Dunmire"))
			if not StoryState.kingdom.has("settlers"):
				StoryState.kingdom["settlers"] = []
		"settler":
			var s: Array = StoryState.kingdom.get("settlers", [])
			if not s.has(str(beat.id)):
				s.append(str(beat.id))
			StoryState.kingdom["settlers"] = s
		"build":
			build(str(beat.id))


## Building perks used elsewhere.
static func xp_bonus() -> float:
	return 1.25 if has_building("school") else 1.0


static func rest_gift() -> int:
	return 2 if has_building("farm") else 0


static func monster_weaken() -> float:
	return 0.85 if has_building("wall") else 1.0


static func summary() -> String:
	if not founded():
		return "No kingdom yet."
	return "%s - %d settlers, %d/%d buildings" % [StoryState.kingdom.get("name", "Hamlet"),
		settlers().size(), built().size(), ORDER.size()]
