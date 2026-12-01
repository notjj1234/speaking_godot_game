## Chapter facts (docs/story_mode/PLAN.md §1-2): names, the minimum tier a
## talk asks for, battle backdrop tints, music.
class_name StoryChapters
extends RefCounted

const CHAPTERS := [
	{"title": "Prologue: Nothing but a Dream", "min_tier": 0, "tint": Color(0.95, 0.82, 0.6), "music": &"story_village"},
	{"title": "Chapter 1: The Road to Market", "min_tier": 0, "tint": Color(1.0, 0.95, 0.75), "music": &"story_road"},
	{"title": "Chapter 2: The Scout's Debt", "min_tier": 1, "tint": Color(0.6, 0.85, 0.6), "music": &"story_forest"},
	{"title": "Chapter 3: A Plot of Mud", "min_tier": 1, "tint": Color(0.8, 0.75, 0.6), "music": &"story_hamlet"},
	{"title": "Chapter 4: Neighbours", "min_tier": 2, "tint": Color(1.0, 0.75, 0.6), "music": &"story_road"},
	{"title": "Chapter 5: The Council", "min_tier": 2, "tint": Color(0.85, 0.85, 1.0), "music": &"story_hamlet"},
	{"title": "Chapter 6: Crown of Words", "min_tier": 3, "tint": Color(0.7, 0.7, 0.85), "music": &"story_boss"},
]
const LAST := 6


static func info(chapter: int) -> Dictionary:
	return CHAPTERS[clampi(chapter, 0, LAST)]


static func title(chapter: int) -> String:
	return str(info(chapter).title)


## The lowest tier a talk accepts in this chapter, never more than one step
## above what the player can do (tiles still pass at it).
static func min_tier(chapter: int) -> int:
	return mini(int(info(chapter).min_tier), StoryState.tier_pref + 1)


static func battle_tint(chapter: int) -> Color:
	return info(chapter).tint
