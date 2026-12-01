# Story Mode: "The Common Word" — Design & Implementation Plan

**Context.** Loqui Quest's modes today are Endless Horde (real-time arena) and Guided Training. This plan adds a
story mode in the style of a classic JRPG. Its real job is to make players *want* to speak English: every door,
ally, dispute and building in the hero's rise from a poor village to a kingdom needs a spoken English line.

It must work for a player who knows zero English words and still be worth playing for fluent speakers.
Codebase references point to `docs/CODEBASE_MAP.md` (map §n) and `AGENTS.md` (§ name).

**Decisions (phase-2 answers)**
- Battles: turn-based menus, inside an **open world** the hero roams freely in real time. Monsters are visible and
  avoidable; touching one starts a turn-based battle.
- Voice in battle: layered by level. Command words first, then spell phrases, then answering the enemy. Better
  phrasing gives a stronger effect.
- Native-language support: **icons + audio only** (pictures, read-aloud, picture tiles). No translations, so no font
  or localization work.
- First slice: **Prologue + Chapter 1 (~1 h)**.
- Party: a mix of existing camp NPCs (Lyra, Wren, Pip, with Smith / Cook / Mira as shop cameos) and new original
  companions.
- Progress: **separate story progress** under one new top-level key `story{}` in the existing `save.sav`. Looks are
  shared. Coins, weapons, bag and stats are separate. Spoken phrases feed the shared Journal.

---

## 1. Story bible

**World: the Scattered Vales.** The old crown fell generations ago, and the valleys split into villages that
distrust each other. Each valley keeps its own tongue. The one language that crosses every border, and that
traders, guilds and treaties use, is **the Common Word** (English).

In-world, whoever speaks it can trade, travel and lead. The hero's village never learned it, which is part of
why it stayed poor. So the player learns English *alongside* the hero, and the in-world reason is the same as
the real one.

**Tone.** Warm, scrappy and hopeful, with honest setbacks: being poor, being cheated, failing in front of
people. Gentle humour, no grimdark, no world-ending prophecy.

The kingdom is built from people, not conquest. The main "weapon" is persuasion, and battles are the obstacles
on the way.

**The hero.** The player's own customised Girl or Boy hero (`LookCatalog`). They are never named and never
gendered: NPCs say "you", "friend", and later a title the player chooses by voice ("Founder", "Chief", "Ruler").
Players never type a name (typing is dev-only).

**Dunmire, the poor village.** Reed huts on a dried-up riverbed. The village owns one cracked well, a goat and
a lot of mud. Villagers speak "Vale-talk", shown as picture bubbles (icons), never as text, so the player feels
what not understanding is like.

The hero has nothing except a stick and the dream of one day founding a kingdom where nobody goes hungry.

**Main cast**

| Character | Origin | Role |
|---|---|---|
| The Hero | player | leader; every spoken command |
| Lyra the Bard | existing NPC art (`camp_bard`) | travelling teacher-figure. Speaks the Common Word slowly and kindly; her songs heal and buff (party, Prologue/Ch1) |
| Wren the Scout | existing NPC art | sharp-tongued tracker, owes a debt; ranged attacks, reveals map paths (party, Ch2) |
| Pip the Collector | existing NPC art | merchant who becomes the kingdom's treasurer; non-combat, runs the kingdom ledger (Ch3+) |
| Oda Reedhand | **new** (`make_npcs.py` look) | childhood friend from Dunmire, stubborn farmer, stayed behind and joins later; tank / defender (party, Ch3) |
| Corrin Ashvale | **new** | rich rival from a neighbouring valley who mocks the hero, turns ally after a dispute; mage (party, Ch4) |
| Marshal Varl Ironmouth | **new** (boss art, `build_bosses.py`) | warlord who bans the Common Word and unites valleys by fear; final antagonist, the mirror of the hero |
| Smith, Cook, Mira | existing | shopkeepers in towns (cameos, same art; story-only lines) |

**Chapters**

| # | Title / setting | Conflict | Setback → comeback | English taught |
|---|---|---|---|---|
| P | **Nothing but a Dream**: Dunmire village | The well is dry; the family can't buy seed | The hero walks to a passing caravan to trade reeds, can't speak, and is laughed at. Lyra arrives and teaches the first words; the hero buys seed with words | pre-A1: hello / yes / no / thanks / bye; 20 picture nouns (water, bread, home…); battle words (attack, heal, run) |
| 1 | **The Road to Market**: the Reedway route + Cobbleford market town | Sell baskets in town, buy a cart and a plot deed | A goblin gang (the Tollmaster) robs the hero's coin purse on the road home. Comeback: track them, defeat the Tollmaster, win the purse back plus the deed to "a plot of mud" | A1-low: numbers 1-20, colours, food, "I want ___", "How much?", "This is ___" |
| 2 | **The Scout's Debt**: Whisperwood forest | Escort a caravan through the woods for a land charter | The hero gets the whole caravan lost. Wren (who owes Lyra) guides them out, and only if the hero learns to give directions | A1: directions, imperatives, there is/are, prepositions, "Where is ___?" |
| 3 | **A Plot of Mud**: the wasteland plot, then the new hamlet | Found a settlement and convince the first settlers | A flood destroys the first houses. Oda comes from Dunmire with the villagers, and they rebuild on higher ground | A2-low: present simple, can / can't, jobs, materials, "We need ___" |
| 4 | **Neighbours**: the Ashvale estate | A water-rights dispute with Corrin's valley | The hero loses the first public debate. Comeback: gather witnesses (past-tense testimony), win the second hearing, and Corrin joins | A2: past simple, comparatives, feelings, "What happened?" |
| 5 | **The Council**: the hamlet becomes a town, a trade city | Run a council, sign treaties | A trusted advisor sells the treaty to Varl, and famine follows. Comeback: renegotiate with each valley | B1: wh-questions, polite requests ("Could you…"), future "will", giving reasons |
| 6 | **Crown of Words**: Varl's fortress, then the coronation | Varl marches to silence the Common Word | The hero is captured and stripped of allies. Comeback: speak to Varl's own soldiers until they defect; final debate-battle; coronation speech before every valley | B1/B2: conditionals, opinions, persuasion, short spontaneous dialogues |

Originality rule: all names, monsters, tunes, maps and story beats here are new. Monster *art* reuses the
project's own generic sprites (slime, beetle, goblin, bandit, orc, skeleton) under new story names (Mud Slime,
Reed Beetle, Goblin Cutpurse…). New bosses get new generated art.

---

## 2. English curriculum

**Tiers** (stored per phrase in `story_words.json`):

| Tier | CEFR | Form | Example (Attack) | Example (shop) |
|---|---|---|---|---|
| T0 | pre-A1 | one word, picture + audio | "Attack!" | "Bread." |
| T1 | A1 | 2-4 word chunk | "Hit the slime!" | "Bread, please." |
| T2 | A2 | full simple sentence | "I hit the green slime." | "I want two breads, please." |
| T3 | B1/B2 | complex sentence or answer | "I strike the slime before it jumps." | "Could I have two loaves? I'll pay now." |

Every speaking moment accepts **any tier at or above the minimum**. A higher tier gives a better result: more
battle power, a shop discount, an NPC's extra reward. So beginners always have a way through, and fluent players
are paid for fluency instead of being bored.

**Chapter → language map**

| Chapter | Min tier | New words / patterns (≈ count) | Grammar focus |
|---|---|---|---|
| Prologue | T0 | 25 nouns, 6 social words, 6 battle words | none: single words |
| Ch1 | T0 → T1 | numbers 1-20, 8 colours, 15 food / market words | "I want", "How much?", "this / that", plurals |
| Ch2 | T1 | directions, 10 nature words | imperatives, there is/are, in/on/under/next to |
| Ch3 | T1 → T2 | jobs, materials, 15 verbs | present simple, can / can't |
| Ch4 | T2 | feelings, 20 past verbs | past simple, comparatives |
| Ch5 | T2 → T3 | civic words | wh-questions, could / would, will |
| Ch6 | T3 | opinion / persuasion phrases | if-clauses, because / so / but, short dialogues |

**How a zero-English player knows what to say** (never a wall of English):
1. **Picture first.** Every target phrase carries an icon (new `make_word_icons.py`). The speech panel shows a big
   icon above the words; command chips show an icon plus one word.
2. **Hear it.** The Listen button reads the target aloud with `TTSManager.speak`, like the HUD Listen flow (stop
   STT → speak → re-arm). NPC Common-Word lines can be replayed the same way. At T0 the target is read
   automatically once when it appears.
3. **Picture word tiles.** These follow the existing rules (no STT, mic error, a missed attempt, or 10 s of
   silence): 3 tiles with icons. Look-alikes come from the same chapter and tier, never random hard words.
4. **Demonstrate.** Lyra says the phrase first in new situations (the "I do, you do" pattern), with
   `TrainingCoach` + `CoachBanner` for first-time systems and `GuidePointer` pointing at chips.
5. **Short lines.** NPC text is at most ~8 words per bubble in the Prologue and Ch1, with the key word highlighted.
   Story beats are carried by portraits, icons and staging. Villagers' Vale-talk is pictures only.
6. **Never stuck.** No timers in battle. Failing all tries still lets the action happen weakly (50% power), and
   tiles always work. On the web, silence never fails (§ Combat & speech-challenge flow).

**Adaptive difficulty** (`StoryCurriculum`)
- **Per-phrase mastery**: `story.words[id] = {seen, spoken, tile, best}`. A phrase is *known* after 2 spoken passes
  without tiles.
- **Suggested tier per player** (`story.tier_pref`):
  - Goes up one tier after 5 first-try passes in a row at the current tier.
  - Goes down after 3 tile-passes in a row.
  - The panel shows the suggested tier's phrase. A small "easier / harder" toggle chip lets players override it.
- **Placement**: at the start of the Prologue, Lyra asks you to "say anything you know". A recognised T2+ sentence
  sets `tier_pref = 2`, so fluent players skip the hand-holding but still see the picture.
- **Review**: battles and shops mix in 1 known phrase out of every 3 from earlier chapters (spaced review), and
  favour phrases with a low `best`.
- Mastery feeds `WordTracker.add_spoken_word` → `ProgressTracker.record_phrase`, so the shared Journal shows story
  words too. The horde word corpus (`sentences.txt`) is **not** changed.

---

## 3. Core loop & mechanics

**Loop:** roam the open world → talk / help / trade (speaking) → quests → battles on the road (speaking) →
rewards (coins, XP, words, allies) → found and grow the kingdom (speaking) → next chapter opens more world.

| System | Speaking task | Reuses | New |
|---|---|---|---|
| **Overworld** (free roam; regions linked seamlessly) | Read signposts aloud to mark the map; say the region's name at a crossroads to fast-travel (later chapters) | `Level`, `LevelTransition`, `LevelManager.load_new_level`, `Player` movement, TouchControls + `LevelMetadata`, `PlayerCamera`, `grass-01` tileset, props | `StoryLevel`, story map generator, story props sheet, `StoryMonster` roaming enemies |
| **Towns & NPCs** | Every NPC talk uses the Say-it box; greetings, requests and answers at chapter tier | `NPC` + `npc_hero_style.tscn`, `DialogSystem` conversation / choices (icons) / Say-it box / tiles, `IntentMatcher`, `JobBadge`, `NPC.conversation_id` → group `"camp_conversation"` | `StoryConversation` (CampConversation's pattern, chapter-aware), `StoryLines` data |
| **Shops** | Ask for the item ("Bread, please" → "I want two breads"); a higher tier gets a discount | `CampShop` price / refusal ideas, `DialogSystem.set_purse`, `show_toast`, `Sfx` purchase cue | `StoryShop` (story items and prices) |
| **Quests** | Each step ends in a spoken exchange (deliver, persuade, testify) | `CoachBanner` goal pill, `GuidePointer` | `StoryQuests` data, `QuestLogScreen` |
| **Battles** (turn-based) | Pick a command by voice or tap, then speak its phrase for power; answer enemy taunts (T2+); **Talk** to calm or recruit a monster instead of fighting | Speech engine pieces (`STTManager`, `PhoneticMatcher`, `IntentMatcher`, `PronunciationManager` web pass), `TTSManager`, `WeaponCatalog` stats, `Sfx.play_combat`, `DamageNumber`, enemy and hero sheets, `PlayerLook` for the hero sprite, `parchment_style` | `BattleScreen`, `BattleStateMachine` + states, `StorySpeechRunner` + `StorySpeechPanel`, `BattlerData` / `PartyMemberData` / `BattleCommand` resources |
| **Party** | Each member's turn uses their own command phrase (Lyra: "Sing!" → "Sing a healing song!") | hero-style NPC sheets + portraits (`make_npcs.py`) | party data and levels / XP |
| **Kingdom** (from Ch3; seeded in Ch1 by the deed) | Recruit settlers by persuading them; each building is raised by a speaking task (name the materials, give the order) | `CampShop`-like costs, props | `KingdomScreen`, `StoryKingdom` data (milestone 9) |
| **Rest / save spots** | Say "rest" / "good night" at the inn or fire | the `CampFire` interaction pattern, `SaveManager` (guarded) | `StoryRestSpot` |
| **Rewards** | — | coins (story purse), the six `WeaponData` weapons (story-owned), apples / potions (`ItemEffectHeal`), Journal | XP and levels, word book |

**Battle detail**
- **Layout.** A full-screen CanvasLayer over the paused world:
  - monsters front-facing on a biome backdrop (enemy sheets' down idle frames, ×2);
  - the party at the bottom, seen from behind (the hero sheet's up idle frame through `PlayerLook`; companions'
    hero-style sheets), each with an HP bar;
  - command chips in a 2×3 grid: Attack / Skill / Defend / Item / Talk / Run (icons, 44 px minimum, fits 360 wide).
- **Turn flow.**
  1. The active member's chips appear.
  2. Say the command word, or tap.
  3. The speech panel shows the action phrase at the suggested tier.
  4. The result: a tier pass gives power ×(1.0 / 1.25 / 1.5 / 1.75); a web pronunciation score ≥ 90 is a crit;
     a tile pass gives ×1.0; failing all 3 tries gives ×0.5.
  5. Enemies act.
- **Enemy questions.** From Ch2, some enemy turns ask a question ("Where are you going?"). A fitting answer (intent
  match) halves the damage. A non-answer just takes normal damage, so it never blocks progress.
- **Talk.** Each monster has a small `talk_script` (want / question / answer). Satisfying it ends the battle
  peacefully, with a gift or a recruit for the kingdom. This is the "words win" theme in mechanics.
- **Bosses.** Multi-phase like the horde bosses (each phase raises the minimum tier by one, capped at the player's
  tier + 1).
- **Defeat.** Wake at the last rest spot with full HP and coins kept. No harsh penalty: the comeback theme.

**Open world rules**
- All unlocked regions are reachable at any time.
- Story gates are diegetic (a broken bridge, a guard who wants a spoken pass-phrase).
- Monsters respawn when you re-enter a region (bosses and chapter fights don't).
- Optional NPCs give side quests, which are spaced review of earlier words.
- First strike: attacking a monster before it touches you starts the battle with a free turn.

---

## 4. Technical architecture

**No new autoloads. No `project.godot` changes in the slice.** A quest-log hotkey would need a new input action;
that is deferred and needs approval.

**Folders**
```
story/
  story_state.gd          StoryState (static vars + snapshot()/apply(d)), like TrainingState's static pattern
  story_session.gd        StorySession: enter/exit, swaps PlayerManager runtime state, travel helper
  levels/                 StoryLevel (extends Level) + region scenes (GEN by story map builder)
  levels/maps/            ASCII region maps (source for the generator)
  world/                  StoryMonster (+ monster state machine), StoryRestSpot, StorySign, StoryGate
  conversation/           StoryConversation, StoryLines (ASCII data), StoryShop
  quests/                 StoryQuests data, QuestLogScreen, StoryHud (party HP, coins, Quests button)
  battle/                 battle_screen.tscn/.gd, BattleStateMachine, states/, data/ (BattlerData, PartyMemberData, BattleCommand .tres)
  speech/                 StorySpeechRunner, StorySpeechPanel
  curriculum/             StoryCurriculum (tiers, mastery, review picks), StoryWords (loader)
  icons/words/            GEN word icons (+ word_icons.gd table, GEN)
  props/                  GEN StoryProps.png
sentence_data/story_words.json   phrase table: id, text per tier, icon, chapter, topic (hand-written; exported by the existing include filter)
```

**Battle state machine.** It follows the player pattern (map §3, § State machines):
- `BattleStateMachine` (process_mode DISABLED until `Initialize(battle)`) collects child `BattleState` nodes.
- Each state implements `init / enter / exit / process / handle_input` and returns the next state or null.
- `BattleState` uses **instance** vars (`battle`, `state_machine`), like `EnemyState`, deliberately avoiding the
  player's `static var` footgun.
- States: Intro, ChooseCommand, SpeakAction, Resolve, EnemyTurn, EnemyQuestion, Victory, Defeat, Flee.
- `StoryMonster` uses a `StoryMonsterStateMachine` + `StoryMonsterState` (idle / wander / chase) in the
  `EnemyStateMachine` style. It does **not** extend `Enemy`, so none of the horde challenge, drop or death code
  runs.

**Speech.**
- `StorySpeechRunner` (Node, PROCESS_MODE_ALWAYS) is a self-contained re-implementation of the challenge flow for
  story use:
  - `run(phrase_tiers: Array, icon_id, min_tier)` → signal `finished({passed, tier, score, by_tile, tries_used})`.
  - Connects and disconnects STT signals per run.
  - Sets `WordTracker.speech_challenge_active` during a run (mutes Sfx, blocks pause), respects
    `STTManager.mic_held()`, uses the web partial-transcript rule and the phoneme pass, and offers picture tiles
    under the existing rules.
  - On the web it never fails on silence.
  - It talks only through `STTManager` (provider pattern intact).
- **`enemy.gd` is not refactored**, to protect the horde. Deduplicating the two later is listed as a risk / future
  item.
- `StorySpeechPanel` is the battle UI: icon, target with words highlighted via `PhoneticMatcher.match_words`,
  Listen / Speak, picture tiles. Built in code, router layer `&"story_speech"`, fits 360 px.
- Conversations use `DialogSystem`'s Say-it box, as camp does.

**Conversations.** `StoryConversation` joins group `"camp_conversation"` in story scenes and implements
`start(id, portrait, hframes, on_end)`. The existing `NPC.player_interact` therefore works **unchanged**. Steps:
GREET → ASK (intents from `StoryLines` via `IntentMatcher.best_intent`) → SAY (Say-it box with the chapter-tier
phrase) → OUTCOME (quest flag, shop, recruit).

**Session & save (the important part).**
- `SaveManager.save_game()` rewrites the top-level `scene_path`, `player`, `items` and `bonfire` from live state,
  and `ProgressTracker` autosaves every 5 s. Unguarded, story play would overwrite the horde save. So:
  1. `StorySession.enter()` snapshots the horde runtime state (`PlayerManager.bonfire_save_dict()` + the bag's
     `get_save_data()`) in memory, then applies the story's own: coins → `bonfire_points`, story weapons,
     story bag. Shared UI (pause bag, weapon row, purse) keeps working.
  2. `StorySession.exit()` restores that snapshot, keeping the current `look` / `look_chosen` / `outfits` because
     looks are shared. It runs from `StoryLevel._exit_tree()` unless `StorySession.travelling` (story → story
     travel) is set. Because story never writes the horde keys, a crash mid-story leaves the horde save intact.
  3. **SaveManager guard (shared-code change, R1):** at the top of `save_game()`, if the current scene is a
     `StoryLevel`, call `_save_story_only()`. It reads the raw save, sets `story = StoryState.snapshot()`,
     `progress = ProgressTracker.snapshot()` and the bonfire look keys, writes, and returns. In the normal path,
     carry the on-disk `story` key into `current_save` if it is missing, so a fresh-session horde save never drops
     it. In `load_game()`, if a `StoryLevel` is current, route to `StorySession.continue_from_save()` so pause →
     Load stays in story. Add `read_saved_story() -> Dictionary`.
- **New save key** (top level, additive, migration-safe: absent means no story yet):
  ```
  story: { version:1, chapter, scene_path, pos_x, pos_y, flags{}, quests{id:state},
           party[{id, level, xp, hp, max_hp, weapon}], active[ids], coins, weapons[], bag[],
           words{id:{seen,spoken,tile,best}}, tier_pref, bosses[], chests[], kingdom{} }
  ```
  `StoryState.apply(d)` fills defaults for any missing key, and `version` gates future migrations. Settings → Reset
  already wipes the whole save, so story progress is cleared with it (intended).
- Story chests use `TreasureChest.persistent = false` plus `story.chests`, never the shared `persistence[]`.

**Title entry (shared change, R2).** A "Story" button after "Endless Horde", added by following
`_add_decorate_button`, with both menu arrays updated.
- Handler: guards → `_prime_web_mic()` → `_restore_game_ui()` → if `read_saved_story()` has a `scene_path`,
  continue there; otherwise start a new story at `story/levels/dunmire.tscn`.
- The first time, the Prologue opens `LookScreen` ("Who is your hero?") if `look_chosen` is false, like Training.

**Rules respected**
- STT stays behind `STTManager`.
- Every generated asset comes from a `tools/` generator.
- 360-px layout.
- All taps go through `UiInputRouter`, with modal layers for battle, quest log and speech panel.
- Mic holds and word-tile fallbacks are kept.
- Typing answers stays dev-only.
- Story scene root names never equal `EndlessHorde` or `Training`, so name-keyed horde and training logic stays off.
- `WordTracker.horde_stage` is left untouched (0 outside the horde), so the HUD Warm-up tag stays off.

---

## 5. Art & audio needs

| Need | Existing generator can do it | New or extended generator |
|---|---|---|
| Hero in battle (back view) | `PlayerLook` live (up idle frame) | — |
| Lyra / Wren / Pip sheets + portraits | exist (`make_npcs.py` outputs) | — |
| Oda, Corrin, villagers, story shopkeepers | `make_npcs.py`: add tuples to `look_data.NPC_LOOKS` | data-only change to the generator |
| Slice monsters (Mud Slime, Reed Beetle, Goblin Cutpurse) | existing enemy sheets | — |
| Tollmaster boss (Ch1) | slice: reuse `orc_warlord` sheet + tint | M10: `build_bosses.py` new boss entry |
| Varl + later bosses, new monster kinds | — | `tools/art_build/build_<kind>.py` (pixrig) |
| Word and command icons (~80 for slice) | style of `make_job_icons.py` | **new** `tools/art/make_word_icons.py` (+ `--preview` contact sheet) |
| Village and town props (reed hut, house 2×2, well, stall, fence, signpost, field, bridge, inn) | `build_props.py` drawing helpers | **new** `tools/story_build/build_story_props.py` → `story/props/StoryProps.png` (`Props.png` untouched) |
| Region maps (bigger than 20×15, towns, exits) | `build_arenas.py` (horde validator) | **new** `tools/story_build/build_story_maps.py` reusing its tileset and terrain code with story rules; arena outputs must stay byte-identical (`--check`) |
| Battle backdrops | ground tint of `Grass-01` + props | generated by the map builder (a backdrop strip per biome) |
| Music: village, overworld, town, battle, boss, victory jingle | `build_music.py` (`SONGS` dict) | new `SONGS` entries + register in `MusicManager.TRACKS` (R3); needs ffmpeg |
| SFX: encounter, menu move, level up, quest done | `build_sfx.py` | new cue lambdas (additive) |
| Battle hits | `build_combat.py` ids already cover weapons and enemy kinds | none for the slice |
| Phonemes for story phrases | `tools/gen_phonemes.py` | extend it: read `story_words.json`, **add only missing keys** (existing entries byte-identical), Windows-friendly model path (R4) |

---

## 6. Milestones

Acceptance is checked by hand in the Godot editor (4.7.1) or the web build (`tools/web/play_in_browser.py`).
Optional headless checks follow the existing `tools/tests` pattern (map §9); no new runner.

**M1 — Foundation and save safety** — *implemented 2026-12-01*. Headless test: `tools/tests/test_story_save.tscn`.
The title menu gaps went from 16 to 6 px (portrait) / 10 px (landscape) so 8 rows still clear the
title hero.
- Files:
  - new: `story/story_state.gd`, `story/story_session.gd`, `story/levels/story_level.gd`,
    `story/levels/dunmire.tscn` (hand-placed stub on `grass-01`)
  - changed: `00_globals/global_save_manager.gd` (guard, carry, `read_saved_story`, load route),
    `levels/title_screen/title_screen.gd` (Story button)
- Accept:
  1. Story opens Dunmire and the hero walks.
  2. Pause → Save, quit, then Story continues at the same spot.
  3. **Horde save untouched**: a horde Load before and after story play lands at the same scene with the same
     coins, weapons and bag.
  4. A look changed in story shows in the horde.
  5. Settings → Reset clears story.
- Risks: R1, R2. ProgressTracker autosave timing.

**M2 — Speech core and curriculum data** — *implemented*. Test: `tools/tests/test_story_speech.tscn`.
- Files: `sentence_data/story_words.json` (Prologue + Ch1), `story/curriculum/*`, `story/speech/*`,
  `tools/art/make_word_icons.py` → `story/icons/words/*`, extended `tools/gen_phonemes.py` → `phonemes.json`
  (keys added only).
- Accept:
  - A debug talk in Dunmire runs `StorySpeechRunner`: icon shown, Listen reads aloud, saying the phrase passes.
  - A miss offers picture tiles; on the web, silence never fails.
  - Works at 360 px width.
  - Horde phrases and phoneme entries are unchanged (diff shows only additions).
- Risks: R4; TTS / STT interplay on iOS.

**M3 — Conversations and quests** — *implemented*. Test: `tools/tests/test_story_world.tscn`.
- Files: `story/conversation/*` (StoryConversation, StoryLines Prologue, StoryShop), `story/quests/*`, NPC
  `.tres` for the Prologue cast, `make_npcs.py` data for villagers.
- Accept:
  - Talk to Lyra and the villagers by voice or tap.
  - Buy bread at T0 and T1; T1 is cheaper.
  - The quest log lists steps; the goal pill plus guide arrow point at the objective.
  - Mid-quest save / load works.

**M4 — Battle v1** — *implemented*. Test: `tools/tests/test_story_battle.tscn`.
- Files: `story/battle/*` (screen, state machine and states, data resources), `story/world/story_monster*`.
- Accept:
  - Touching a Mud Slime starts a battle; the tree pauses, and the hero (in their look) and Lyra show from behind.
  - Commands work by voice and by tap. Tier changes damage. The 50% fallback works.
  - Victory gives XP and coins; defeat wakes you at the rest spot.
  - Talk calms a slime.
  - Pause is blocked during speech. Horde combat is unaffected.
- Risks: pause / process-mode interplay with PlayerHud and DialogSystem.

**M5 — Vertical slice: Prologue + Chapter 1** — *implemented* (play-through in `test_story_world`) *(village → route → battle type → boss → save / load)*
- Files: `tools/story_build/build_story_maps.py` + `build_story_props.py` (+ maps), regions `dunmire`, `reedway`,
  `cobbleford`; the Tollmaster boss (tinted sheet, 3 phases); `build_music.py` story tracks +
  `MusicManager.TRACKS`; `build_sfx.py` cues; Ch1 StoryLines and quests.
- Accept:
  - Play from a fresh save to the Tollmaster's defeat in about 1 h, with Lyra joining.
  - Free roam between the 3 regions; story gates hold.
  - The hero is never gendered in text.
  - Every line is ≤ 8 words in the Prologue.
  - The web build works on a phone over HTTPS.
  - The horde, Training and camp play exactly as before.
- Risks: map generator scope; music needs ffmpeg.

**M6 — Adaptive difficulty polish** — *implemented*: placement, Easier / Harder, spaced review (`{"review": true}` beats).
- Placement talk, tier suggestion and override chip, spaced review, Journal integration.
- Accept: a fluent tester reaches T2 suggestions within the Prologue; a beginner is never stuck.

**M7 — Chapter 2** (Wren joins, Whisperwood, enemy questions, directions). — *implemented*.
**M8 — Chapter 3 + kingdom building v1** (KingdomScreen, settlers, buildings, Oda, new map biome). — *implemented*.
**M9 — Chapters 4-5** (Corrin, debate battles, council). — *implemented*.
**M10 — Chapter 6 + new boss and monster art**, final debate and coronation. — *implemented* (see "As built").

### As built — deviations from this plan (2026-12-01)

- **Speech UI**: story speaking uses its own `StorySpeechPanel` (picture tiles, Listen, Speak, Easier / Harder) in
  talks *and* battles. The DialogSystem Say-it box only takes text tiles, and beginners need pictures. DialogSystem
  still shows NPC lines and the icon choice chips.
- **Data as GDScript tables**: party (`StoryParty.MEMBERS`), monsters and encounters (`StoryMonsters`), quests
  (`StoryQuests`), chapters (`StoryChapters`), shops (`StoryShop`), kingdom (`StoryKingdom`) and talks
  (`StoryLines` / `StoryLinesLater`) are const tables, not `.tres` resources.
- **Boss art**: `tools/story_build/build_story_bosses.py` makes one 128 px front frame per story boss (a horde
  boss's frame 0 recoloured, plus its own mark), since story battles only show the front. `build_bosses.py` is
  untouched.
- **Phonemes**: `gen_phonemes.py --story` was added (it only adds keys) but not run: gruut isn't installed on this
  machine. Until it is run, story phrases pass on text and fuzzy matching only, with no web phoneme pass.
- **SFX**: no new cues; the existing ones (`correct`, `wrong`, `purchase`, `phase`, `victory`) cover story needs.
- **Pip** is not in the story. The party is Lyra, Wren (camp NPCs) plus Oda and Corrin (new). Smith, Cook and Mira
  have no cameo; the towns have their own shopkeepers (Tobin, Marla, Bram, Joss).
- **Shared code touched**: `00_globals/global_save_manager.gd` (R1), `levels/title_screen/title_screen.gd` (R2; the
  menu gaps went from 16 to 10 px), `audio/music_manager.gd` (R3), `tools/gen_phonemes.py` (R4),
  `tools/art/look_data.py` (R5; the four existing NPC sheets came out byte-identical), and
  `tools/audio_build/build_music.py` (new songs only). Nothing else outside `story/`, `tools/story_build/`,
  `sentence_data/story_words.json`, generated story assets and the new tests.

### Story overhaul (2026-12-01)

Design and story bible: `docs/superpowers/specs/2026-12-01-story-overhaul-design.md`.
- **Presentation**: picture-plus-text scene panels for every talk (`StoryScenePanel`, `StoryPanels`, generated
  backgrounds and battle backdrops from `tools/story_build/build_story_panels.py`), Vale-talk bubbles inside the
  picture, pictures behind chapter cards.
- **Story**: a motivated Prologue (empty seed jar → laughed at by Tobin → Lyra teaches → Fenn's reed slimes → trade →
  the dam upstream → the dream → the village pools its baskets), Chapter 1 rebuilt around the deed (purse and deed
  stolen, exactly returned), and a water through-line for Chapters 2-6 (Ashvale's dam, Varl's gold, the flood, the
  hearing, the treaty, Varl standing down).
- **Fixes**: Leave mid-talk no longer strands quests; party members leave their old spots; items match their names
  (Bread, Cheese); the arrow points across levels.
- Not cut: every chapter, NPC, quest and shop is still there (Lyra's practice and Wren's shop moved to rest-spot
  choices).

Each later milestone ships its `story_words.json` slice, icons, phonemes, maps, music and acceptance checks in the
same format.

---

## 7. Open risks & out of scope

**Shared-code changes (each must leave the horde, Training and camp unchanged)**
- **R1** `global_save_manager.gd`: story guard in `save_game` / `load_game`, plus carrying the `story` key over.
  Highest risk; verify a horde save / load round-trip before and after.
- **R2** `title_screen.gd`: a new button. Focus neighbours and menu sizing arrays must include it; check portrait
  360 px.
- **R3** `audio/music_manager.gd`: `TRACKS` additions only.
- **R4** `tools/gen_phonemes.py` and its GEN `phonemes.json`: additive keys only; Windows path fix.
- **R5** `look_data.NPC_LOOKS` data additions regenerate NPC outputs; existing NPC PNGs must stay byte-identical.

**Other risks**
- Logic duplicated with `enemy.gd` / `CampConversation` (chosen to avoid touching the horde). A later unification is
  a separate, approved task.
- iOS Safari STT in a Home Screen app is unverified (AGENTS); story falls back to tiles.
- PlayerHud hearts show the hero's HP in the overworld. Battle HP lives in story data and syncs on exit.
- Content volume: the curriculum, icons and lines per chapter are the long pole, not the code.
- Monster reuse limits variety until M10.

**Out of scope**
- Translations and non-Latin fonts.
- Building interiors.
- Random (invisible) encounters.
- Online features.
- Changing Google Sheets.
- A quest-log hotkey (needs a `project.godot` input action, so ask first).
- Android-specific work.
- Refactoring `enemy.gd`.
- Any change to the horde or camp economy.
