# Story mode overhaul: scene panels + a story that holds together (design)

## Context

Story mode works end to end, but the user has two problems with it:

1. **Presentation.** Story beats are a parchment text bar with a floating row of 24-48 px icons (`StoryPictureBubble`). The user wants classic console-JRPG storytelling, Dragon Quest style as inspiration only: an illustrated picture of the moment plus a text box saying what is happening. Icons stay as helpers on speech tiles.
2. **Story.** The Prologue feels empty and aimless, and nothing is consistent. The audit confirms it:
   - Lyra is quoted before you meet her.
   - Hesk is "Mother" in one place and "Grandma" in another.
   - Baskets get sold twice (to Tobin, then again as Ch1's premise).
   - PLAN's "laughed at by the trader" setback is missing.
   - Saved coins don't matter, because the robbery takes everything and the boss refunds a flat 30.
   - Lyra and Wren stay standing in town after joining the party.
   - Item names don't match what you get: bread and milk give apples.
   - The world logic contradicts itself: "no rain", then a flood, then "Ashvale took the river yesterday".
   - Chapters 2-6 bring in people (Wren's debt, Sol, Sable, Brenna, Rask) and a treaty with no setup.
   - There are **5 softlocks**: pressing Leave mid-talk clears the queue before the progress beats run (`story_conversation.gd:370` `_end()`). This hits Lyra's join, the robbery, the Ch1 finale, the betrayal, and every boss aftermath.

The outcome:
- A tight, motivated Prologue of about 10-15 minutes, fully polished first.
- Then a consistency pass over Ch1-6.
- Every talk and story beat shown as a picture-plus-text scene.

Stage 1 (this plan) is the audit and plan. Step 0 of Stage 2 writes this design into
`docs/superpowers/specs/2026-12-01-story-overhaul-design.md` (plan mode can only write this file).

## A. Story bible

**Premise (kept).** The Scattered Vales. The Common Word (English) is the one language that crosses borders. Dunmire never learned it, which is part of why it's poor. The hero (never named, never gendered) dreams of a home where nobody goes thirsty.

**The through-line: water.** It fixes the world logic and ties every chapter to the last.
- Dunmire is dry because Ashvale, upstream, has dammed the river. Corrin's father built the dam with coin from Marshal Varl.
- Ch3's flood: a storm bursts the overfilled dam and floods the hero's low plot.
- Ch4: the dispute over who owns the river.
- Ch5: the treaty that shares it.
- Ch6: Varl, who wants the river (and every valley's voice) under his control.

**Antagonist seeded early.**
- A torn "Common Word is banned. By order of Marshal Varl" poster on the Dunmire signpost.
- Tobin says Varl's men closed the north road.
- The Tollmaster is a Varl-licensed "toll collector".

**Cast, one-line motivations.** Everyone keeps their names, art and roles.

| Character | Motivation |
|---|---|
| Grandma Hesk | Wants her field planted before the well dies. Speaks only Vale-talk. |
| Lyra | A travelling bard with the caravan. Believes words open doors. Teaches because someone once taught her. |
| Tobin | The caravan trader. Fair, but won't bargain without the Common Word. |
| Fenn | Dunmire's reed-cutter; slimes are ruining the reeds the baskets are made from. |
| Pell | A child whose goat wanders off. |
| Wren | Owes Lyra her life (Lyra mentions it in Ch1). Repays it as the guide. |
| Oda | A Dunmire farmer who stayed behind. Leads the villagers after the flood. |
| Corrin | Proud heir of Ashvale. Learns his father's dam has hurt everyone. |
| Varl | Unites by fear. Bans the Common Word because people who can talk to each other can't be divided. |

**Tone.** Warm, scrappy and hopeful, with real setbacks. Lines stay at 8 words or fewer in the Prologue and Ch1.

**Chapter arcs (goal → obstacle → payoff)**

| Ch | Goal | Obstacle | Payoff |
|---|---|---|---|
| P | Buy seed for Hesk's field | The hero can't speak to the trader and is laughed at | Lyra teaches the first words, the seed is bought, the cause of the drought is learned, the dream is spoken, the village pools its baskets |
| 1 | Sell the village's baskets in Cobbleford and buy a plot deed | Varl's toll-goblins rob the purse | Win back exactly what was stolen and buy the deed |
| 2 | Reach the plot beyond Whisperwood with Sol's tool caravan | The hero gets the caravan lost | Wren repays Lyra by guiding; the hero learns directions |
| 3 | Found the hamlet | The dam bursts and floods it | Oda brings Dunmire's people; rebuild on high ground |
| 4 | Make Ashvale share the river | Losing the first hearing | Witnesses testify in the past tense; Corrin joins |
| 5 | A council and a treaty between valleys | Sable sells the treaty to Varl, and the river is cut | Re-sign valley by valley; the water returns |
| 6 | Stop Varl's march | Capture | Varl's soldiers defect when spoken to; Varl stands down; the coronation |

## B. Prologue rewrite, beat by beat (Dunmire, about 12 min)

The goal pill shows a concrete goal at every step. `[panel]` marks the scene shown.

1. **Arrival** `[dunmire_dawn: cracked well, dry field, hero + Hesk]`.
   - Narration: "Dunmire. No rain for a year."
   - Hesk shows Vale-talk pictures as a speech bubble inside the panel: seed jar, empty.
   - Goal: "Talk to Grandma Hesk."
2. **Hesk** `[hesk_field]`.
   - Pictures: baskets → caravan → seed.
   - She hands over 3 reed baskets (item: Reed Basket ×3).
   - Goal: "Trade baskets at the caravan."
3. **Caravan** `[caravan_east_road: wagon prop, Tobin]`.
   - Tobin: "Hello! Baskets? How many?" The hero can only answer in pictures.
   - Tobin laughs: "No words, no deal!" This is the setback panel `[tobin_laughs]`.
   - Goal: "Someone by the fire is watching."
4. **Lyra** `[lyra_fire]`.
   - "I am Lyra. I heard. I will teach you."
   - Asks `hello` (placement), then `yes`, then `basket`.
   - "Words need practice. Help Fenn." Goal: "Help Fenn at the reeds."
5. **Fenn** `[fenn_reeds: slimes in the reed bed]`. All Fenn lines are narration; Lyra only speaks once she's met.
   - Lyra coaches `attack`. Two slimes give the battle tutorial (`p_slimes` becomes required).
   - Fenn's thanks: 2 more baskets.
   - Goal: "Sell baskets to Tobin."
6. **Tobin again** `[caravan_east_road]`. Asks `hello`, then `basket`, then `five` (how many). He pays coins, opens the seed shop and buys the seed.
   - He says: "Varl's men closed the north road."
   - Goal: "Bring the seed to Hesk."
7. **Seed in dry soil** `[hesk_field_dry]`.
   - Hesk shows pictures: river, upstream, wall.
   - Lyra: "Someone dammed your river upstream."
   - The hero's dream: asks `dream` ("Kingdom" … "One day I will build a kingdom for everyone").
   - Lyra: "A home needs land, people, words."
8. **The village gathers** `[village_baskets: Fenn, Pell, Hesk bring baskets]`.
   - Dunmire pools its baskets for the deed money.
   - Goal: "Rest at the fire. Leave at dawn."
   - Rest → Ch1 card panel → `road_open`.

**Optional (kept, rewritten as review).**
- Pell's goat (`goat`, `home`).
- The well (`well`).
- The sign (`road` + the Varl poster).

These are gated so no Lyra lines appear before step 4; before that, narration only.

**Map changes** (`tools/story_build/maps/dunmire.txt`):
- Tobin's caravan and wagon move to the east road.
- Lyra sits at the caravan fire and hides once she joins (`story_ifnot`).
- A reed bed with Fenn's slimes.
- The poster on the signpost.

## C. Chapter 1 fixes (then a lighter pass on 2-6)

**Chapter 1**
- Baskets are sold once per chapter: Ch1 sells the village's pooled baskets to Marla, and her "how many" is set up by the pooling.
- The robbery takes the purse; a new flag stores the stolen amount, and Grubb returns exactly that plus a reward. That way saving coins and the "five vs ten" choice matter.
- The clerk sells at once if you can afford it, and the robbery happens on the walk home with the deed money.
- Lyra mentions Wren's debt.
- The hideout's rest fire becomes a cold campfire prop.
- Lyra's cue points the way to the hideout gate (south-west), and the c1 step 4 arrow targets `ExitHideout`.
- Bread, milk and cheese give a new story item **Bread** (heals like an apple), so names match.
- Lyra / Ada / Joss / Kip / Corrin hide in their old spots after they join or move (`story_ifnot`).

**Chapters 2-6 (consistency pass, same structure)**
- Every new person gets an intro line before they matter (Sol, Brenna, Rask, Sable).
- The flood is caused by the dam bursting; Oda arrives after the flood.
- The treaty is signed on screen before it's stolen; the famine is resolved by the re-signing.
- A short capture beat in Ch6, and Varl's fate resolved (he stands down before his own soldiers).
- Off-tier prompts fixed: Corrin's `disagree` moves to `stronger`; `will` gets an honest T0 "I will". Unreachable lines removed.
- **No chapter, NPC or quest is cut.**

## D. Engine fixes and the presentation system

**1. Softlock fix** (`story/conversation/story_conversation.gd`)
- When a talk ends early (Leave or `_end()`), the rest of the queue is not just dropped. First its **state beats** are applied silently, in order: `set` / `unset` / `step` / `done` / `start` / `chapter` / `gain` / `give` / `join` / `settler` / `coins`.
- Line, ask, choose, battle, card and travel beats are skipped.
- `travel` and `battle` stop the flush, because they can't run silently.
- Boss aftermath scripts get the same treatment.

**2. Scene panels, the core new system**
- New `StoryScenePanel` (`story/conversation/story_scene_panel.gd`): CanvasLayer 6, above both HUDs (2, 3) and below BattleScreen (7) and DialogSystem (8). It ignores input, so taps still go to the text bar.
- The picture sits in a framed box (parchment frame, `DialogSystem.parchment_style`):
  - a generated **background** PNG at 256×144, nearest filter, scaled to fit;
  - **live actors** placed on top from data: the hero as `PlayerSprite03` + `PlayerLook`, so it's always in the player's look; NPC hero-style sheets; monster frames; each with frame, position and flip;
  - optional **Vale-talk picture bubbles** drawn over the speaking actor, which replaces the floating `StoryPictureBubble` row.
- The **text box** is the existing DialogSystem bar (speaker name, portrait, line), so there is one text system.
- Fit: the picture box sits between the top inset (y 50 portrait / 12 landscape) and `DialogSystem.bar_rect_for(view).position.y - 12`. Width is `min(view.x - 24, 512)` at 16:9, shrunk to the free height.
  - 360×720 portrait: about 336×189.
  - 640×480 landscape: about 336×189 above a bar about 150 tall.
  - It re-lays out on `size_changed`.
- **When panels appear:**
  - every talk shows a panel by default: the level's `default_panel` background with the speaker and the hero as actors;
  - beats override with `{"panel": "id"}`, which persists until changed or the talk ends;
  - arrival scripts, quest starts and ends, setbacks, boss intros and aftermaths, and chapter cards always name a specific panel;
  - `StoryCard` gains an optional background panel behind its title.
- **With StorySpeechPanel:**
  - the scene panel fades out while a speech run is active and comes back after, so the speech card (layer 9, top 56) never overlaps it;
  - this also fixes today's bubble/speech-card overlap.
- **With BattleScreen:**
  - its tiled-grass backdrop is replaced by a generated **battle backdrop** per biome, from the same generator: meadow, reeds, town road, forest, hamlet, ashvale, bridge, pass, hideout;
  - the chapter tint stays as a fallback when a backdrop is missing;
  - battle-intro and victory/defeat text is unchanged.
- **Data:** a new `story/data/story_panels.gd` (`StoryPanels`) const table: id → bg, actors[], bubble. The story writes panel ids; the test checks every id resolves.

**3. Art generator** (new `tools/story_build/build_story_panels.py`)
- Writes `story/panels/bg_<id>.png` (256×144) and `story/panels/battle_<biome>.png`.
- Built on top of `render_story_maps.py`'s compositing:
  - tile crops from `Grass-01.png` with the region tint;
  - `StoryProps.png` / `Props.png` cells;
  - a sky gradient band and a horizon;
  - plus a few `pixrig` set pieces: the dam, the wagon, the cracked field, flood water, the podium.
- Has `--check` (byte-identical rerun) and `--preview` (contact sheet).
- No characters are baked in; actors are live, which keeps the hero's look and avoids baking every NPC.
- About 12 Prologue/Ch1 scenes, about 15 Ch2-6 scenes, 9 per-level defaults and 9 battle backdrops.
- New props it needs (wagon, poster, dam) go into `build_story_props.py`. Existing prop cells must stay byte-identical (only new cells are appended).

## E. Files

**Changed**
- `story/conversation/story_conversation.gd`: the flush, panel beats, bubble → panel.
- `story/conversation/story_lines.gd`: the Prologue and Ch1 rewrite.
- `story/conversation/story_lines_later.gd`: the consistency pass.
- `story/quests/story_quests.gd`: the new step text and targets.
- `story/conversation/story_shop.gd`: Bread.
- `story/conversation/story_card.gd`: the optional background.
- `story/battle/battle_screen.gd`: the backdrop.
- `story/levels/story_level.gd`: `default_panel`.
- `story/data/story_chapters.gd`: biome per chapter.
- `story/conversation/story_picture_bubble.gd`: kept only as the fallback.
- `sentence_data/story_words.json`: a few added phrases (`five`, `attack` reuse), ASCII, tiers kept.
- `tools/story_build/maps/dunmire.txt`, `reedway.txt`, `cobbleford.txt`, `goblin_hideout.txt`, and the `ifnot` metadata in other maps.
- `tools/story_build/build_story_maps.py`: emits `default_panel` per level.
- `tools/story_build/build_story_props.py`: new cells appended.
- `tools/tests/test_story_world.gd`: drives and asserts the new Prologue, panels shown and hidden, the Leave-flush.
- `AGENTS.md` § Story mode.
- `docs/story_mode/PLAN.md` "As built".

**New**
- `story/conversation/story_scene_panel.gd`
- `story/data/story_panels.gd`
- `story/items/bread.tres` (an `ItemEffectHeal` like the apple)
- `tools/story_build/build_story_panels.py` → `story/panels/*.png`
- `tools/tests/test_story_panels.gd` + `.tscn`: layout at 360×720 and 640×480, no overlap with the bar, fade during speech, every panel id has art.
- `docs/superpowers/specs/2026-12-01-story-overhaul-design.md`

**Untouched**
- `enemies/scripts/enemy.gd`, all horde, camp and training code.
- `StorySpeechRunner` rules (0.72 fuzzy, tiles, web silence, dev-only typing).
- `StorySession` / `SaveManager`.

## F. Risks and the one save-format item (needs your OK)

- **Old mid-Prologue saves.** The `p_dream` steps change meaning. Proposal:
  - the save format stays the same;
  - `StoryState.apply` maps an old in-progress `p_dream` to the nearest new step;
  - the new flags are additive;
  - no save keys are deleted.
  
  Approving this plan approves that mapping. Anything beyond it, I'll stop and ask.
- **DialogSystem is shared** with camp and the horde. It is read-only here (`bar_rect_for`, `parchment_style`); no changes to it.
- **CanvasLayer 6 is new.** Check the pause menu (10) and the HUD notices still sit above or below as intended.
- **Generator byte-identity.** Existing `story/levels`, `story/npcs`, props, icons and monsters change only where the maps and data intend. Everything else is hash-compared before and after.
- **Content volume** is the long pole: about 45 backgrounds.
- **Not verified.** Visual quality on a real phone; I'll attach the generator's contact sheets for you to judge.

## Milestones (each ends with ✅ done / files / tests / open questions)

0. Write the design doc.
1. Softlock flush + `StoryScenePanel` + `StoryPanels` + bubble-in-panel + speech fade (with a placeholder bg), plus `test_story_panels`.
2. `build_story_panels.py` + Prologue backgrounds and props, plus the Dunmire map.
3. **The Prologue rewrite, polished end to end**, plus the play-through test.
4. Ch1 rewrite + backgrounds + battle backdrops.
5. The Ch2-6 consistency pass + backgrounds.
6. Docs: AGENTS.md, PLAN "As built".

## Verification

After each milestone, on the scratch copy, using `sync_run.sh` and the Godot 4.7.1 headless console binary:
- **Tests:** `test_story_save`, `test_story_speech`, `test_story_battle`, `test_story_world` (extended: new Prologue beats in order, a panel is visible on every arrival and talk, hidden during speech, the goal pill is non-empty at every step, Leave mid-talk still advances the quest), and the new `test_story_panels`.
- **Generators:** rerun `build_story_panels.py --check`, `build_story_props.py --check` and `build_story_maps.py`. Hash all non-intended outputs before and after; they must be byte-identical.
- **Done when:** the Prologue plays start to finish with a clear goal at every step, every story beat has a picture-plus-text panel, all story tests pass, and AGENTS.md is updated.
- **Rules:** no commits, no new dependencies.
- **Manual (you):** play the Prologue in the editor at 360×720 portrait and 640×480.
