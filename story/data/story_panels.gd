## The pictures of story mode (story overhaul D.2): which background and which
## characters a scene panel shows. Story beats name a panel ({"panel": id});
## any other talk gets an automatic one: the level's picture with the speaker
## and the hero (StoryLevel.default_panel).
##
## PANELS[id] = {"bg": picture id (story/panels/bg_<bg>.png),
##               "actors": [{"who", "x", "y", "face"?, "scale"?}]}
## who: "hero" (the player's own look), an NPC conversation id (its
## story/npcs/<id>.tres sheet), or "m:<monster id>" (StoryMonsters).
## x / y: feet on the 256x144 picture; face: down / up / left / right.
class_name StoryPanels
extends RefCounted

const DIR := "res://story/panels/"

const PANELS := {
	# --- Prologue: Dunmire --------------------------------------------------------
	"p_dawn": {"bg": "dunmire_dawn", "actors": [
		{"who": "hesk", "x": 92, "y": 128, "face": "right"}, {"who": "hero", "x": 150, "y": 130, "face": "left"}]},
	"p_hesk": {"bg": "hesk_field", "actors": [
		{"who": "hesk", "x": 104, "y": 128, "face": "right"}, {"who": "hero", "x": 156, "y": 130, "face": "left"}]},
	"p_caravan": {"bg": "caravan_road", "actors": [
		{"who": "tobin", "x": 160, "y": 126, "face": "left"}, {"who": "hero", "x": 96, "y": 130, "face": "right"}]},
	"p_laugh": {"bg": "tobin_laughs", "actors": [
		{"who": "tobin", "x": 150, "y": 124, "face": "down"}, {"who": "hero", "x": 92, "y": 132, "face": "up"}]},
	"p_bard": {"bg": "lyra_fire", "actors": [
		{"who": "lyra", "x": 92, "y": 124, "face": "right"}, {"who": "hero", "x": 168, "y": 128, "face": "left"}]},
	"p_lesson": {"bg": "lyra_fire", "actors": [
		{"who": "lyra", "x": 104, "y": 124, "face": "right"}, {"who": "hero", "x": 150, "y": 126, "face": "left"}]},
	"p_reeds": {"bg": "fenn_reeds", "actors": [
		{"who": "fenn", "x": 112, "y": 120, "face": "right"}, {"who": "hero", "x": 160, "y": 126, "face": "left"},
		{"who": "lyra", "x": 196, "y": 122, "face": "left"}, {"who": "m:mud_slime", "x": 40, "y": 118}]},
	"p_reeds_safe": {"bg": "fenn_reeds", "actors": [
		{"who": "fenn", "x": 100, "y": 122, "face": "down"}, {"who": "hero", "x": 150, "y": 126, "face": "left"},
		{"who": "lyra", "x": 190, "y": 122, "face": "left"}]},
	"p_trade": {"bg": "caravan_road", "actors": [
		{"who": "tobin", "x": 164, "y": 126, "face": "left"}, {"who": "hero", "x": 112, "y": 130, "face": "right"},
		{"who": "lyra", "x": 72, "y": 126, "face": "right"}]},
	"p_dry": {"bg": "hesk_field_dry", "actors": [
		{"who": "hesk", "x": 104, "y": 126, "face": "right"}, {"who": "hero", "x": 150, "y": 128, "face": "left"},
		{"who": "lyra", "x": 192, "y": 124, "face": "left"}]},
	"p_night": {"bg": "village_night", "actors": [
		{"who": "hesk", "x": 92, "y": 120, "face": "right"}, {"who": "fenn", "x": 166, "y": 120, "face": "left"},
		{"who": "pell", "x": 128, "y": 100, "face": "down"}, {"who": "hero", "x": 96, "y": 138, "face": "up"},
		{"who": "lyra", "x": 162, "y": 138, "face": "up"}]},
	"p_well": {"bg": "dunmire_well", "actors": [{"who": "hero", "x": 92, "y": 130, "face": "right"}]},
	"p_sign": {"bg": "dunmire_sign", "actors": [{"who": "hero", "x": 110, "y": 130, "face": "right"}]},
	"p_goat": {"bg": "dunmire", "actors": [
		{"who": "hero", "x": 100, "y": 128, "face": "right"}, {"who": "pell", "x": 60, "y": 126, "face": "right"}]},
	"p_rest": {"bg": "village_night", "actors": [{"who": "hero", "x": 108, "y": 132, "face": "up"}]},
	# --- Chapter 1 ------------------------------------------------------------
	"c1_road": {"bg": "reedway", "actors": [
		{"who": "lyra", "x": 104, "y": 128, "face": "right"}, {"who": "hero", "x": 150, "y": 130, "face": "left"}]},
	"c1_ambush": {"bg": "reedway_ambush", "actors": [
		{"who": "hero", "x": 120, "y": 130, "face": "right"}, {"who": "lyra", "x": 86, "y": 128, "face": "right"},
		{"who": "m:goblin_cutpurse", "x": 190, "y": 126}, {"who": "m:goblin_cutpurse", "x": 226, "y": 118}]},
	"c1_town": {"bg": "cobbleford", "actors": [
		{"who": "lyra", "x": 100, "y": 128, "face": "right"}, {"who": "hero", "x": 146, "y": 130, "face": "left"}]},
	"c1_market": {"bg": "cobble_market", "actors": [
		{"who": "marla", "x": 128, "y": 112, "face": "down"}, {"who": "hero", "x": 110, "y": 136, "face": "up"},
		{"who": "lyra", "x": 150, "y": 136, "face": "up"}]},
	"c1_clerk": {"bg": "town_hall", "actors": [
		{"who": "clerk", "x": 128, "y": 116, "face": "down"}, {"who": "hero", "x": 112, "y": 138, "face": "up"},
		{"who": "lyra", "x": 150, "y": 138, "face": "up"}]},
	"c1_hideout": {"bg": "hideout", "actors": [
		{"who": "m:tollmaster", "x": 128, "y": 112}, {"who": "hero", "x": 96, "y": 138, "face": "up"},
		{"who": "lyra", "x": 160, "y": 138, "face": "up"}]},
	"c1_won": {"bg": "hideout", "actors": [
		{"who": "hero", "x": 112, "y": 130, "face": "down"}, {"who": "lyra", "x": 148, "y": 128, "face": "left"}]},
	# --- Chapter 2 ------------------------------------------------------------
	"c2_lost": {"bg": "forest_lost", "actors": [
		{"who": "caravan", "x": 170, "y": 126, "face": "left"}, {"who": "hero", "x": 110, "y": 130, "face": "right"},
		{"who": "lyra", "x": 76, "y": 128, "face": "right"}]},
	"c2_wren": {"bg": "whisperwood", "actors": [
		{"who": "wren", "x": 164, "y": 126, "face": "left"}, {"who": "lyra", "x": 80, "y": 128, "face": "right"},
		{"who": "hero", "x": 118, "y": 130, "face": "right"}]},
	"c2_road": {"bg": "river_road", "actors": [
		{"who": "caravan", "x": 168, "y": 128, "face": "left"}, {"who": "hero", "x": 112, "y": 130, "face": "right"},
		{"who": "wren", "x": 76, "y": 128, "face": "right"}]},
	# --- Chapter 3 ------------------------------------------------------------
	"c3_plot": {"bg": "hamlet", "actors": [
		{"who": "hero", "x": 112, "y": 130, "face": "right"}, {"who": "lyra", "x": 150, "y": 128, "face": "left"}]},
	"c3_flood": {"bg": "hamlet_flood", "actors": [
		{"who": "hero", "x": 112, "y": 128, "face": "up"}, {"who": "builder", "x": 150, "y": 126, "face": "up"}]},
	"c3_people": {"bg": "hamlet", "actors": [
		{"who": "oda", "x": 168, "y": 126, "face": "left"}, {"who": "hero", "x": 112, "y": 130, "face": "right"},
		{"who": "hesk", "x": 206, "y": 120, "face": "left"}, {"who": "fenn", "x": 230, "y": 128, "face": "left"}]},
	"c3_rebuild": {"bg": "hamlet_rebuild", "actors": [
		{"who": "oda", "x": 160, "y": 126, "face": "left"}, {"who": "hero", "x": 108, "y": 130, "face": "right"}]},
	# --- Chapter 4 ------------------------------------------------------------
	"c4_dam": {"bg": "the_dam", "actors": [
		{"who": "wren", "x": 92, "y": 132, "face": "up"}, {"who": "hero", "x": 128, "y": 134, "face": "up"}]},
	"c4_corrin": {"bg": "ashvale", "actors": [
		{"who": "corrin", "x": 168, "y": 126, "face": "left"}, {"who": "hero", "x": 108, "y": 130, "face": "right"},
		{"who": "lyra", "x": 72, "y": 128, "face": "right"}]},
	"c4_hearing": {"bg": "hearing", "actors": [
		{"who": "judge", "x": 128, "y": 112, "face": "down"}, {"who": "hero", "x": 100, "y": 138, "face": "up"},
		{"who": "corrin", "x": 168, "y": 136, "face": "up"}]},
	"c4_won": {"bg": "ashvale", "actors": [
		{"who": "corrin", "x": 160, "y": 126, "face": "left"}, {"who": "hero", "x": 108, "y": 130, "face": "right"}]},
	# --- Chapter 5 ------------------------------------------------------------
	"c5_council": {"bg": "council", "actors": [
		{"who": "elder", "x": 92, "y": 126, "face": "right"}, {"who": "envoy", "x": 168, "y": 126, "face": "left"},
		{"who": "hero", "x": 128, "y": 136, "face": "up"}]},
	"c5_treaty": {"bg": "treaty", "actors": [
		{"who": "elder", "x": 80, "y": 124, "face": "right"}, {"who": "envoy", "x": 176, "y": 124, "face": "left"},
		{"who": "hero", "x": 128, "y": 132, "face": "up"}, {"who": "sable", "x": 214, "y": 120, "face": "left"}]},
	"c5_betrayal": {"bg": "betrayal", "actors": [
		{"who": "hero", "x": 112, "y": 130, "face": "up"}, {"who": "wren", "x": 152, "y": 128, "face": "left"}]},
	"c5_bridge": {"bg": "old_bridge", "actors": [
		{"who": "m:traitor_knight", "x": 128, "y": 104}, {"who": "hero", "x": 112, "y": 138, "face": "up"}]},
	"c5_forgive": {"bg": "old_bridge", "actors": [
		{"who": "sable", "x": 160, "y": 126, "face": "left"}, {"who": "hero", "x": 108, "y": 130, "face": "right"}]},
	# --- Chapter 6 ------------------------------------------------------------
	"c6_pass": {"bg": "varl_pass", "actors": [
		{"who": "hero", "x": 100, "y": 132, "face": "right"}, {"who": "corrin", "x": 64, "y": 130, "face": "right"},
		{"who": "m:varl_soldier", "x": 180, "y": 126}, {"who": "m:varl_soldier", "x": 220, "y": 122}]},
	"c6_capture": {"bg": "capture", "actors": [
		{"who": "hero", "x": 96, "y": 130, "face": "down"}, {"who": "soldier", "x": 150, "y": 126, "face": "left"}]},
	"c6_varl": {"bg": "varl_pass", "actors": [
		{"who": "m:varl", "x": 160, "y": 112}, {"who": "hero", "x": 96, "y": 136, "face": "right"}]},
	"c6_speech": {"bg": "coronation", "actors": [
		{"who": "hero", "x": 128, "y": 100, "face": "down"}, {"who": "lyra", "x": 70, "y": 128, "face": "up"},
		{"who": "elder", "x": 104, "y": 136, "face": "up"}, {"who": "oda", "x": 152, "y": 136, "face": "up"},
		{"who": "corrin", "x": 188, "y": 130, "face": "up"}]},
}


static func has_panel(id: String) -> bool:
	return PANELS.has(id)


static func get_panel(id: String) -> Dictionary:
	return PANELS.get(id, {})


static func bg_path(bg: String) -> String:
	return DIR + "bg_%s.png" % bg


static func battle_path(biome: String) -> String:
	return DIR + "battle_%s.png" % biome


## A talk with no named picture: the level's picture, the speaker on the
## left, the hero on the right.
static func auto(bg: String, speaker: String) -> Dictionary:
	var actors: Array = []
	if speaker != "" and ResourceLoader.exists("res://story/npcs/%s.tres" % speaker):
		actors.append({"who": speaker, "x": 100, "y": 126, "face": "right"})
		actors.append({"who": "hero", "x": 152, "y": 130, "face": "left"})
	else:
		actors.append({"who": "hero", "x": 128, "y": 130, "face": "down"})
	return {"bg": bg, "actors": actors}
