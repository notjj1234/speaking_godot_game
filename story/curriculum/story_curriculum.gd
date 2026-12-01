## Adaptive difficulty for story mode (docs/story_mode/PLAN.md §2).
##
## - Every speaking moment accepts any tier >= its minimum; the panel shows the
##   player's suggested tier (StoryState.tier_pref, clamped to what the word has).
## - tier_pref rises after UP_AFTER first-try voice passes in a row at or above
##   it, and falls after DOWN_AFTER tile passes (or failures) in a row.
## - Per-word mastery: StoryState.words[id] = {seen, spoken, tile, best}.
##   A word is known after KNOWN_AFTER spoken passes.
class_name StoryCurriculum
extends RefCounted

const UP_AFTER := 5
const DOWN_AFTER := 3
const KNOWN_AFTER := 2
## Battle power per tier spoken (T0..T3); a tile pass counts as 1.0, a
## failure as FAIL_POWER. Never zero: beginners always make progress.
const TIER_POWER := [1.0, 1.25, 1.5, 1.75]
const TILE_POWER := 1.0
const FAIL_POWER := 0.5
const CRIT_SCORE := 90


## The tier shown for a word, never below `min_tier` nor above what it has.
static func suggested_tier(id: String, min_tier: int = 0) -> int:
	var top := StoryWords.top_tier(id)
	return clampi(maxi(StoryState.tier_pref, min_tier), mini(min_tier, top), top)


## Records one speaking result. `result` is a StorySpeechRunner result:
## {passed, tier, score, by_tile, tries_used}.
static func record(id: String, result: Dictionary) -> void:
	var m: Dictionary = StoryState.words.get(id, {"seen": 0, "spoken": 0, "tile": 0, "best": -1})
	m["seen"] = int(m.get("seen", 0)) + 1
	var passed := bool(result.get("passed", false))
	var by_tile := bool(result.get("by_tile", false))
	if passed and not by_tile:
		m["spoken"] = int(m.get("spoken", 0)) + 1
		m["best"] = maxi(int(m.get("best", -1)), int(result.get("tier", 0)))
	elif by_tile:
		m["tile"] = int(m.get("tile", 0)) + 1
	StoryState.words[id] = m
	_update_tier(passed, by_tile, int(result.get("tier", 0)), int(result.get("tries_used", 1)))


static func _update_tier(passed: bool, by_tile: bool, tier: int, tries: int) -> void:
	var c := StoryState.curriculum
	if passed and not by_tile and tries <= 1 and tier >= StoryState.tier_pref:
		c["up"] = int(c.get("up", 0)) + 1
		c["down"] = 0
		# Saying a harder tier than suggested counts double.
		if tier > StoryState.tier_pref:
			c["up"] = int(c["up"]) + 1
	elif by_tile or not passed:
		c["down"] = int(c.get("down", 0)) + 1
		c["up"] = 0
	else:
		c["up"] = 0
	if int(c.get("up", 0)) >= UP_AFTER and StoryState.tier_pref < StoryWords.MAX_TIER:
		StoryState.tier_pref += 1
		c["up"] = 0
		print("✅ StoryCurriculum: suggested tier up to T%d" % StoryState.tier_pref)
	elif int(c.get("down", 0)) >= DOWN_AFTER and StoryState.tier_pref > 0:
		StoryState.tier_pref -= 1
		c["down"] = 0
		print("✅ StoryCurriculum: suggested tier down to T%d" % StoryState.tier_pref)
	StoryState.curriculum = c


## The player's easier / harder chip.
static func nudge_tier(delta: int) -> void:
	StoryState.tier_pref = clampi(StoryState.tier_pref + delta, 0, StoryWords.MAX_TIER)
	StoryState.curriculum["up"] = 0
	StoryState.curriculum["down"] = 0


## Placement: the first thing said in the story. A full sentence (T2+) starts
## a fluent player at T2; anything else keeps T0.
static func place(tier_spoken: int) -> void:
	if bool(StoryState.curriculum.get("placed", false)):
		return
	StoryState.curriculum["placed"] = true
	if tier_spoken >= 2:
		StoryState.tier_pref = 2
		print("✅ StoryCurriculum: placement -> T2")


static func is_placed() -> bool:
	return bool(StoryState.curriculum.get("placed", false))


static func is_known(id: String) -> bool:
	return int((StoryState.words.get(id, {}) as Dictionary).get("spoken", 0)) >= KNOWN_AFTER


static func power_for(result: Dictionary) -> float:
	if not bool(result.get("passed", false)):
		return FAIL_POWER
	if bool(result.get("by_tile", false)):
		return TILE_POWER
	return float(TIER_POWER[clampi(int(result.get("tier", 0)), 0, 3)])


static func is_crit(result: Dictionary) -> bool:
	return bool(result.get("passed", false)) and not bool(result.get("by_tile", false)) \
		and int(result.get("score", -1)) >= CRIT_SCORE and int(result.get("tier", 0)) >= 1


## Spaced review: picks from `pool` (word ids), mixing in one known word from
## an earlier chapter for every REVIEW_EVERY picks, weakest (lowest best) first.
const REVIEW_EVERY := 3
static func pick(pool: Array, chapter: int) -> String:
	if pool.is_empty():
		return ""
	var c := StoryState.curriculum
	c["picks"] = int(c.get("picks", 0)) + 1
	StoryState.curriculum = c
	if int(c["picks"]) % REVIEW_EVERY == 0:
		var review := review_candidates(chapter, pool)
		if not review.is_empty():
			return review[0]
	# Prefer words not yet known, then any.
	var fresh := pool.filter(func(id): return not is_known(str(id)))
	var from: Array = fresh if not fresh.is_empty() else pool
	return str(from[randi() % from.size()])


## Known words from earlier chapters with the same topic family as `pool`,
## weakest first.
static func review_candidates(chapter: int, pool: Array) -> Array:
	var topics := {}
	for id in pool:
		topics[StoryWords.topic_of(str(id))] = true
	var out: Array = []
	for id in StoryWords.ids():
		if StoryWords.chapter_of(id) < chapter and topics.has(StoryWords.topic_of(id)) \
				and StoryState.words.has(id):
			out.append(id)
	out.sort_custom(func(a, b): return int(StoryState.words[a].get("best", -1)) < int(StoryState.words[b].get("best", -1)))
	return out


## Words learned so far (spoken at least once), for the word book.
static func learned() -> Array:
	var out: Array = []
	for id in StoryWords.ids():
		if int((StoryState.words.get(id, {}) as Dictionary).get("spoken", 0)) > 0:
			out.append(id)
	return out
