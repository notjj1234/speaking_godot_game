# Loqui Quest — Codebase Map

A compact reference so later sessions don't re-read the whole project. It **complements `AGENTS.md`**: anything
described there is only linked (§ = AGENTS.md section), and this file adds what AGENTS.md lacks.
GEN = generated output: edit the generator, never the file.

## 0. Autoloads (actual order in `project.godot`)

`ViewScale, UiInputRouter*, Sfx*, STTManager, TTSManager*, LevelManager, PlayerHud, PlayerManager, SceneTransition,
PauseMenu, SaveManager, ProgressTracker*, WordTracker, SheetsManager, DialogSystem, VersionOverlay*, MusicManager*,
GameOver*, SettingsManager, AppFocusAudio, PronunciationManager*` (* = missing from § Autoloads).

| Autoload | Path |
|---|---|
| UiInputRouter | `00_globals/ui_input_router.gd` |
| Sfx | `audio/sfx_player.gd` |
| TTSManager | `speech_tts/TTSManager.gd` |
| ProgressTracker | `00_globals/progress_tracker.gd` |
| VersionOverlay | `gui/version_overlay/version_overlay.tscn` |
| MusicManager | `audio/music_manager.gd` |
| GameOver | `gui/game_over/game_over.tscn` |
| PronunciationManager | `speech_scoring/pronunciation_manager.gd` |

Load-order consequences: SaveManager boots before ProgressTracker, so it defers `_boot_load_progress_only`.
SettingsManager loads late, so STTManager null-guards `/root/SettingsManager`.

Static helper classes outside `00_globals/`:

| Class | Path |
|---|---|
| HordeCurve | `levels/endless_horde/horde_curve.gd` |
| TrainingState, CoachTips | `levels/training/` |
| PhoneticMatcher | `speech_scoring/phonetic_matcher.gd` |
| IntentMatcher | `speech_to_text/intent_matcher.gd` |
| MobileSafeLayout | `touch_controls/Scripts/mobile_safe_layout.gd` |

## 1. Globals (`00_globals/`)

**UiInputRouter** — the single pointer dispatcher: one press → one action, delivered to the topmost element of the
topmost layer. It exists because mouse-emulated touch arrives twice. Contract: `docs/ui-input-rules.md`.
- Binding:
  - `bind(item, handler, layer=0)` — fires on release inside the item; a bound Button gets mouse_filter IGNORE.
  - `bind_button(btn, handler, layer=0)` — also covers the keyboard / `ui_accept` path.
  - `bind_rect(rect_fn: Callable, handler, layer)` — a region with no node.
  - `bind_held(item, action)` — sends `InputEventAction` events.
  - `unbind(item)`.
- Layers:
  - `push_layer(name, owner) -> int` / `pop_layer(id)` — modal; only the newest layer receives presses.
  - `active_layer[_name]()`.
- Gameplay: `set_gameplay_enabled(b)`, `is_gameplay_suppressed()`, `allow_multi_touch(control, group)` (D-pad only).
- Signal `activated(item)`. Debug: `debug_regions()`, probe via `--ui-probe` / `?ui_probe`.

**LevelManager** — signals `level_load_started` (after fade-out, before the scene change), `level_loaded`,
`tilemap_bounds_changed(bounds)`. API: `load_new_level(path, transition, offset)`, `change_tilemap_bounds(b)`.
Vars: `target_transition`, `position_offset`, `is_loading`.

**PlayerManager**
- Signals: `interact_pressed`, `weapon_changed(id)`, `appearance_changed`.
- Constants: `HORDE_BASE_HP` 20, `NORMAL_HP` 6, `BASE_WALK_SPEED` 100, `GEM_PATH`,
  `INVENTORY_DATA` (`gui/pause_menu/inventory/player_inventory.tres`).
- Vars: `player`, `player_spawned`, `dialog_open`, `voice_only`, `bonfire_points`, `vitality/might/haste/crit/satchel_rank`.
- API:
  - Player: `set_health(hp, max)`, `set_player_position`, `set_as_parent` / `unparent_player`, `revive_for_horde()`.
  - Combat stats: `horde_max_hp()`, `crit_chance()`, `roll_attack_damage()`, `apply_combat_modifiers()`.
  - Save: `bonfire_save_dict()` / `apply_saved_bonfire(d)` / `bonfire_look_dict()`.
  - Economy: `convert_gems_to_points()`, `upgrade_cost(stat)`, `try_upgrade(stat, discount) -> String`.
  - Bag: `item_count(path)`, `use_consumable(path) -> String` (returns the refusal reason or "").
  - Weapons and looks: see § Weapons and § Hero looks.

**SaveManager**
- Signal `game_loaded`.
- API: `has_save()`, `save_game()`, `can_load()`, `load_game()` (coroutine), `read_saved_bonfire()`,
  `patch_saved_look(d)`, `add_persistent_value` / `check_persistent_value`, `reset_save()`.
  `reset_save()` writes an empty save, because a web delete can survive.
- **Save dict** (`user://save.sav`, one JSON line):
  - `scene_path`
  - `player{hp, max_hp, pos_x, pos_y}`
  - `items`
  - `persistence[]`
  - `quests[]` (written, never used)
  - `bonfire{points, vitality, might, haste, crit, satchel, weapons[], weapon, look{}, look_chosen, outfits[3]}`
    — the default dict omits `satchel`, which loads as 0.
  - `progress{}` = `ProgressTracker.snapshot()`: version, phrases, days, day_order, lifetime{runs, best_stage,
    kills{…}, …}, horde_run{…}. **Unknown keys are preserved.**

**ProgressTracker** — stats, streaks and the journal.
- Recording: `record_phrase(p)`, `record_kill(kind)`, `record_run_started`, `record_stage_*`, `record_horde_death`.
- Horde run: `horde_resume_stage()`, `horde_warmup()`.
- Boss: `record_boss_cleared`, `claim_boss_reward`, `boss_reward_pending()`.
- Stats: `lifetime()`, `streak()`, `recent_days(n)`.
- Journal: `show_journal()` / `hide_journal()` / `is_journal_open()`.
- **It autosaves**: `SaveManager.save_game()` every 5 s while dirty (`FLUSH_INTERVAL_SEC`).

**WordTracker**
- Vars: `speech_challenge_active` (mutes Sfx, blocks pause), `horde_stage`, `available_words` / `available_sentences`.
- API: `get_speech_challenge_for_stage(stage, band_override=-1)`, `get_random_speech_challenge()` (non-horde,
  alternates word/sentence), `lookalike_phrases(target, n)`, `add_spoken_word(w) -> bool` (de-dupes within 3 s and
  calls `ProgressTracker.record_phrase`), `get_paginated_word_list`.
- **Difficulty = length band only** (`_band_of_phrase`):

  | Band | Phrase |
  |---|---|
  | 0 | one word, 4 letters or fewer |
  | 1 | a longer single word |
  | 2 | 2-3 words |
  | 3 | 4+ words |

  `HordeCurve.band_for_stage` maps stage ≤2 → 0, ≤5 → 1, ≤9 → 2, then 3.
- There are no topics, pictures, CEFR levels or translations.

**SettingsManager** (`user://settings.cfg`)

| Section | Keys |
|---|---|
| `[audio]` | music/sfx volume, muted |
| `[video]` | fullscreen |
| `[speech]` | stt_language, speech_difficulty |
| `[input]` | touch_controls_forced |
| `[accessibility]` | ui_scale, reduce_motion, color_blind_mode |
| `[tutorial]` | completed, tips_seen |
| `[dev]` | enabled |
| `[decor]` | stickers, unlocked, backdrop, tint, show_hero, hero_look |

- Signals: `settings_changed`, `dev_mode_changed(on)`.
- **Dead settings**: `speech_difficulty` and `color_blind_mode` are shown in the UI but never read by gameplay.

**ViewScale** — `static base_size(window, css)`, `apply()`; see § Guided Training (portrait phones).
**AppFocusAudio** — no API.

## 2. Speech (`speech_to_text/`, `speech_tts/`, `speech_scoring/`)

- **STTManager** (Node2D, PROCESS_MODE_ALWAYS)
  - Signals (re-emitted from the provider): `listening_completed(result)`, `partial_transcript(result)`,
    `error(code)`, `listening_started`, `listening_stopped`.
  - API: `is_speech_available()`, `listen()`, `stop()`, `begin_challenge_listen` / `end_challenge_listen`,
    `set_language`, `prime_web_permission()`, `hold_mic(reason)` / `release_hold(reason)` / `mic_held()`.
  - Provider order: Android `SpeechToText` → **iOS `LoquiSpeechIOS` (`ios_stt_provider.gd`, not in AGENTS)** → web →
    Unavailable. Web error `-1` means the mic was refused.
- **TTSManager** — the same provider pattern (Android / Web `window.LQSpeak` / Unavailable; no iOS).
  Signals `speech_started` / `speech_finished`. API: `speak(text) -> bool`, `stop()`, `is_speaking()`.
  This powers the existing **Listen (read-aloud)** button.
- **PronunciationManager**
  - API: `get_scorer()`, `can_score(text)`, `phonemes_for(text)` (lowercases, looks up `sentence_data/phonemes.json`).
  - `PronunciationScorer` base: signals `capture_started`, `capture_finished(score, phones, ms, ok)`; methods
    `begin_capture()`, `end_capture_and_score(phonemes, cb)`, `abandon_capture()`.
  - The web build uses `window.LQPron` (wav2vec2, `tools/pronunciation_spike`).
  - **New phrases need phonemes** (generator: `tools/gen_phonemes.py`, see §9).
- **PhoneticMatcher** (static)
  - `FUZZY_MIN_SIMILARITY` 0.72; `key(word)` (metaphone-like), `similarity(a, b)`, `normalize_word`.
  - `transcript_contains_fuzzy(hay, target, min)`.
  - `match_words(heard, target, min) -> {heard_hits, target_hits, span}`.
- **IntentMatcher** (static, undocumented) — `normalize(t)`, `contains_phrase(transcript, phrase)`,
  `best_intent(transcript, {id: [phrases]}) -> id`. **This is the natural engine for spoken battle commands.**

## 3. Player (`player/`)

`Player`:
- Signals: `direction_changed`, `player_damaged`.
- API: `move_with_animation`, `start/stop_continuous_move`, `attack_with_animation`, `update_hp(delta)`,
  `make_invulnerable`, `refresh_look()`, `refresh_weapon()`, `attack_voice()`, test hook `on_defeat`.
- Horde death is keyed on `current_scene.name == "EndlessHorde"`, another name match.
- `_process` ignores the move axes while `PlayerManager.dialog_open` or `voice_only` is set.

`PlayerStateMachine`: `states[0]` (Idle) is the start state. `State` adds static `decay_factor` / `turn_weight`
helpers. `PlayerInteractionsHost.update_direction(dir)` (undocumented) rotates the interact area.

Other classes:
- `PlayerCamera.update_limits(bounds)`, `static portrait_zoom(view, map_size, band_h)`.
- `PlayerWeapon` / `PlayerBolt` — see § Weapons.
- Look code: `LookCatalog`, `PlayerLook.apply(look)`; data in § Hero looks.

## 4. Enemies (`enemies/`)

`Enemy` (CharacterBody2D) is the base class **and** the owner of the speech challenge.
- Signals: `direction_changed`, `enemy_damaged(hb)`, `enemy_destroyed(hb|null)`, `boss_phase_changed(phase, phases)`.
- API: `make_training_target()`, `make_practice_dummy()`, `make_boss(profile, phase_hp)` (before add_child),
  `is_boss()`, `in_grace()`, `sound_kind()`, `horde_arena()`, `spawn_split_children()`.
- Exports: hp, move_speed, body_scale, and the "Split On Destroy" group.
- Challenge flow (`enemy.gd` ≈ L624-1264):

  | Step | Functions |
  |---|---|
  | start | `_take_damage` → `_start_speech_challenge(target, hb)`: pauses the tree, `PlayerHud.show_speech_challenge`, wires STT, schedules tiles |
  | judge | `_on_listening_completed_impl` (substring → fuzzy → web score ≥ 75), `_on_partial_transcript` (web; same partial twice), `_on_word_tile` |
  | finish | `_on_speech_result(success, score)` → `_resume_game_after_challenge` |
  | fail | `_register_challenge_attempt` → `_host_challenge_fail` (heal to max) |

  - Tries: `MAX_CHALLENGE_TRIES` 3, `TILE_COUNT` 3, `tiles_after_sec` 10.
  - In the horde the phrase comes from `get_speech_challenge_for_stage`; `get_random_speech_challenge` is used only
    outside the horde.
- States: see § State machines. Additionally `EnemyStateSearch` (added in code by `_ensure_search`),
  `EnemyStateChaseBandit/Orc/Skeleton`, and the `BossRangedAttack` "Ranged" node. `EnemyState` has **no**
  `handle_input`.
- Other classes:
  - `BossProjectile extends HurtBox` — `setup(kind, vel, dmg, life)`.
  - `EnemyHealthBar` — `setup`, `update_bar`, `set_phases`.
  - `DropData` — item, probability, min/max.
  - `VisionArea` — `player_entered` / `player_exited`.
- Kinds: slime, goblin, beetle, orc, skeleton, bandit, as `enemies/<kind>/<kind>.tscn` (8x3 sheets of 64 px).
  Bosses (128 px sheets): slime_king, bone_captain, orc_warlord, frost_bandit.

## 5. GUI (`gui/`)

**PlayerHud** (`PlayerHudUI`, CanvasLayer)
- Signals: `fallback_submitted(text)`, `speak_pressed`, `feedback_closed`, `word_tile_picked(text)`, `stt_plate_pressed`.
- Battle card: `show_speech_challenge(sentence, title)`, `hide_speech_challenge`, `show/hide_word_tiles(opts)`,
  `show/hide_speak_button`, `show/hide_typed_fallback`, `update_live_transcript(t)`, `show_feedback(ok, score)`,
  `set_challenge_tries(n)`, `show_enemy_recovered()`.
- Other: `show_notice(text)` (ASCII only), `update_hp`, `set_stt_state`, `refresh_quick_heal`.
- **Reuse note:** the card has no reference to `Enemy`, so a turn-based screen can drive it. Coupling to deal with:
  1. `show_enemy_recovered` text is hard-coded.
  2. Listen re-arm needs `WordTracker.speech_challenge_active` = true.
  3. The "Warm-up" tag reads horde progress.
  4. The title screen hides the HUD; call the `_restore_game_ui` equivalent.

  The challenge *controller* (STT wiring, tries, tiles, web scorer) is fused into `enemy.gd`.

**DialogSystem** (`DialogSystemNode`)
- Signals: `opened`, `closed`, `say_cancelled`, `say_listen_pressed`, `say_speak_pressed`,
  `say_typed_submitted(t)`, `say_tile_picked(t)`.
- Lines mode: `show_dialog(speaker, portrait, lines, on_finished, hframes=4)`, `close()`.
- Conversation mode:
  - `show_conversation(speaker, portrait, hframes, on_leave)`, `set_conversation_line(t)`,
    `set_choices([{id, label, icon?}], cb)`.
  - Say-it box: `show_say_box(letter, phrase)`, `set_say_tools(listen, speak, typed)`, `set_say_tiles(opts)`,
    `set_heard`, `set_say_feedback`, `set_listening`.
  - `set_purse(coins, bag)`, `show_toast(t, good)`.
- Static `parchment_style(border, radius, margin, bg)` is the shared widget look.
- Opening sets `PlayerManager.dialog_open`, freezes group `"enemy"`, and pushes router layer `&"dialog"`.
- **No tree pause**: the game keeps running.

**Other screens**
- `PauseMenu` — `shown` / `hidden`, `show_pause_menu()`, `hide_pause_menu(unpause)`.
- `SceneTransition` — `fade_out()` / `fade_in()` (awaitable).
- `GameOver.show_defeat()` loads the camp.
- `LookScreen.open(host, first_time)` — signal `closed`, var `on_title`.
- Journal via `ProgressTracker`. `SettingsNode` (`gui/settings/`): `closed`, `show_settings` / `hide_settings`.
- `DamageNumber.spawn(at, amt, crit, parent)`, `QuickHealSlot.make(path, action, show_key)`, `MuteLook.apply`.
- Fonts: `gui/fonts/` (Abaddon Bold / Light, m5x7). **The pixel font is ASCII only**, so non-Latin text can't render
  without a new font.

## 6. Levels (`levels/`)

**Level** (`levels/scripts/level.gd`) — y-sort, `PlayerManager.set_as_parent`, frees itself on
`level_load_started`, plays `music_track()` (override it; default `&"tutorial"`). `NO_OPTIONAL_MIC` lists scene names.

**LevelMetadata** (`levels/scripts/level_metadata.gd`, undocumented) — a Resource set as meta `"level_metadata"`.
Fields: `disable_movement_arrows/mic/interact/attack`, `force_voice_only`, `struggle_unlock_count`,
`custom_voice_commands`. TouchControls prefers it over the legacy scene-name rules. **Use it for new scenes.**

**Title screen** (`levels/title_screen/title_screen.gd`, a CanvasLayer, not a Level)
- Menu: `Control/CenterContainer/VBoxContainer` = StartTutorial, StartGame ("Endless Horde"), Load, Journal,
  Decorate (added in code), Settings, ExitGame.
- To add a button, follow `_add_decorate_button` (~L445), then:
  1. add it to the arrays in `_setup_menu_focus_neighbors` (~L184) and `apply_menu_size` (~L163);
  2. write a handler like `_on_game_pressed`: guards → `_prime_web_mic()` → `_restore_game_ui()` →
     `LevelManager.load_new_level`.
- `levels/coming_soon/` is an unlinked Back-to-title placeholder.

**Horde**
- `horde_waves.gd`: root must be named `EndlessHorde`. API: `spawn_bonus_chest`, `_apply_arena`, `_begin_stage`.
- `HordeArena` (group `horde_arena`): `is_blocked`, `spawn_point`, `nearest_open`, `line_clear`, `boss_path` (AStar on 16 px).
- `HordeArenaHelpers` (static): `clamp_to_grass`, `paint_patch`, `add_glow`.
- `HordeCurve`: spawn/HP/speed curves, `kind_for`, the arenas (Meadow, Stone Ruins, Ashen Camp, Frozen Hollow;
  20 stages each), `BOSSES`, `band_for_stage`.

**Camp** — `Camp extends Level`: `_prepare_ground` reuses arena_03; `_on_fire_action` handles fight / title /
journal / look. Also `CampFire.prompt_text(verb)` and `CampMirror`.

**Training**
- `TrainingCoach` is a **generic step sequencer**: `lessons[{id, text, touch_text, tap, begin, goal, point}]`,
  `start(banner)`, signal `finished`.
- `CoachBanner`: `say(text, tap, goal)`, `flash(t, s)`, `set_skip`, `set_avoid(rect)`, `set_suppressed`.
- `GuidePointer`: `follow(fn)`, `clear()`.
- `TrainingState` (static): paths, `in_tutorial(tree)`, `tip_seen` / `mark_tip_seen`.
- `CoachTips.show_once(host, id, text)`.

**Multi-room example** — the legacy `levels/playground.tscn` and `levels/tutorial_area/01-03.tscn` are the only
linked rooms (LevelTransition plus wander/patrol NPCs).

**Tiles and props**
- `tile_maps/grass-01.tscn` is the **only tileset**: 32 px `Grass-01.png`, a 47-tile "Path" terrain, and a cliff wall
  ring with collision. `LevelTileMap` reports camera bounds.
- `props/Sprites/Props.png` — GEN, 16x3 cells of 64 px; place with offset (0, -16). Props: meadow, ruins, camp
  (tent, barrel, crates, banner) and frost sets.
- Arenas are 20x15 tiles (640x480), biome = ground modulate.

## 7. NPCs & conversation (`npc/`)

- **NPC** (`@tool`): signal `do_behavior_enabled`; `player_interact()`.
  - With `conversation_id` it starts group `"camp_conversation"`; otherwise it calls `DialogSystem.show_dialog(lines)`.
  - While talking it plays `npc_resource.music_track`.
- **NPCResource**: `npc_name`, `sprite`, `portrait`, `portrait_hframes`, `dialog_lines`, `conversation_id`,
  `music_track`, `job_icon`, `job_word`.
- Behaviors: `npc_behavior_wander` / `_patrol` + `PatrolLocation`.
- **JobBadge**: `static make(icon, word, height)`, `reveal(on)`.
- **CampLines** (pure data) — `NPCS{id: {…}}`:
  - Per NPC: `name`, `greet[]`, `greet_first[]`, `clarify[]`, `farewell`, `practice_intro`, `praise*`, `retry`,
    `refuse{broke, maxed, full}`, `offers{}`, `small_talk[{expect[], reply}]`.
  - Each offer: `label`, `say`, `offer` (`%d`), `done`, `phrases[]`, plus optional `action: true` or `menu`.
  - Shared lists: `YES`, `NO`, `BYE`. Text must be ASCII.
- **CampConversation** — steps IDLE / ASK / OFFER / PRACTICE / ARMORY.
  - Signals: `started`, `purchase_made`, `action_chosen`, `ended`.
  - API: `start(npc_id, portrait, hframes, on_end)`, `submit_transcript(text)` (the single input for STT, typing
    and tests), `choose(id)`, `leave()`.
  - ASK matches the offers' `phrases` with `IntentMatcher.best_intent`.
  - PRACTICE uses a *horde-band* phrase, not the offer word. A first-try pass (not via a tile) gives a 1-coin discount.
  - Constants: `FALLBACK_AFTER_MISSES` 3, `STT_ERRORS_BEFORE_TAP` 3.
- **CampShop** (static) — `price`, `discounted_price`, `refusal`, `buy`, `carry_cap`, `bag_text`. A new offer type
  means editing `price`, `refusal` and `buy`, plus `CampConversation._refresh_purse`.
- NPC data: `npc/00_npcs/*.tres` (Smith, Trainer, Cook, Mira, Pip, Wren, Lyra, Daniel, Stefano).

## 8. Items, interactables, general nodes

- `ItemData`: name, description, texture, `weapon_id`, `effects[]`, `use()`. `ItemEffectHeal` is the **only** effect.
- `ItemPickup` (`@tool`).
- `InventoryData`: `add_item(item, n) -> bool`, `get_save_data` / `parse_save_data`.
- Items: apple (heal 4), potion (10), gem = Coin, slime_ball, stone (no effect), sword (legacy).
  Atlas: `items/Sprites/items.png` (hand-made).
- `WeaponData` extra fields: `id`, `display_name`, `phrases`, `offer_line`, `done_line`.
  `WeaponCatalog.item_for(id)`, `WeaponDrops.in_horde(tree)` (scene name `EndlessHorde`).
- `TreasureChest` (`@tool`): `player_interact()`, needs an `IsOpen` PersistentDataHandler, `signal opened`.
- `HitBox` / `HurtBox` (`damage`, `was_crit`, `weapon_id`).
- `PersistentDataHandler`: key = scene path / parent / name.

## 9. Tools & generators (`tools/`)

Python 3 with Pillow for art; audio uses the stdlib, and music also needs **ffmpeg**. On this Windows machine,
replace the docs' `python3` / `python3.13` with `py`.

| Generator | GEN output | Story-mode use |
|---|---|---|
| `tools/art/make_looks.py` (+look_data/shapes/overlays/body) | `player/look/**`, `player/Sprites/look/**` | hero looks; new outfits |
| `tools/art/make_npcs.py` | `npc/sprites/hero_style/<id>.png`, `npc/sprites/portraits/<id>_portrait.png` | **story cast**: one `look_data.NPC_LOOKS` tuple gives a sheet + 4-frame portrait |
| `tools/art/make_job_icons.py` | `npc/sprites/job_icons/*.png` (16 px) | **UI/command icons, picture-word icons** |
| `tools/art/make_weapons.py`, `make_coin.py` | weapon sprites, coin | items |
| `tools/art/make_stickers.py` | `gui/title_decor/stickers/*`, `sticker_tables.gd` | — |
| `tools/art_build/pixrig.py` + `humanoid.py` + `build_<kind>.py` (undocumented) | enemy sheets (bandit, orc, skeleton, beetle) | **new monsters** (new `build_<kind>.py`) |
| `tools/art_build/build_bosses.py` | `enemies/bosses/*.png` | new bosses |
| `tools/art_build/build_npcs.py`, `build_portraits.py` | old 40x64 NPC sheets + portraits (copied into `gui/dialog_system/sprites/`) | — |
| `tools/art_build/style_check.py` | — (exits 1 if a sheet misses the pixel-density bar) | QA |
| `tools/arena_build/build_arenas.py` (undocumented) | `levels/endless_horde/arenas/arena_0N.tscn` from `maps/*.txt` | town/overworld maps, but its **validator is horde-specific** |
| `tools/arena_build/build_props.py` | `props/Sprites/Props.png` (the `PROPS` table) | **town props** (houses, wells, stalls) |
| `tools/audio_build/build_sfx.py` | `audio/sfx/<cue>.wav` (9 cues) | menu/battle cues |
| `tools/audio_build/build_music.py` | `audio/music/<track>.ogg` (14 tracks, NES-style, original) | **story music**; register in `MusicManager.TRACKS` |
| `tools/audio_build/build_combat.py` | `audio/combat/*`, `combat_bank.gd` | battle hits |
| `tools/gen_phonemes.py` | `sentence_data/phonemes.json`, `phoneme_normalization.json` | **phonemes for every new phrase** (macOS gruut path hard-coded) |

Audio APIs:
- `MusicManager`: `play_track(id)` (crossfade), `set_ducked`, `set_intensity`, `stop_for_menu`.
- `Sfx`: `play(cue)`, `play_combat(id, heavy)`.

**Tests** (contradicts "no test framework"):
- `tools/tests/` holds about 56 Godot test scenes. Run each on a throwaway copy of the project:
  `Godot --headless --path <copy> res://tools/tests/test_X.tscn --quit-after 6000`. Each prints `PASS` / `FAIL` /
  `RESULT` and exits 1 on failure.
- Fakes: `fake_stt_provider.gd`, `fake_tts_provider.gd`.
- Python contract tests (`test_*_contracts.py`) and Node tests (`*.mjs`) need no Godot.
- `tools/ui_qa/run_headless_tests.py` runs only `tools/ui_qa/test_*.tscn`. Set
  `GODOT=C:\Users\orall\Downloads\Godot_v4.7.1-stable_win64_console.exe` on this machine.
- `input_audit.py` is a static 44 px touch-target audit.

## 10. Data & localization

- `sentence_data/sentences.txt`: 42 lines (26 words, 16 sentences). It's the only corpus: no pictures, topics or levels.
- `phonemes.json`: `{text: IPA}`. Title-case multi-word keys are corrupt (e.g. "Good morning" has no g), but runtime
  lowercases the text, so only the lowercase keys are used.
- **Localization: none.** No `tr()`, no translation files, no `[internationalization]` section, and the fonts are ASCII only.

## Stale docs (AGENTS.md vs code — noted, not fixed)

1. § Running: "No godot binary on this Mac / no test framework". The machine is Windows 11. Godot 4.7.1 is at
   `C:\Users\orall\Downloads\Godot_v4.7.1-stable_win64(_console).exe`, plus 4.4 on the Desktop. A headless test
   suite exists (§9).
2. § Autoloads lists 13 of the 21 (§0).
3. § Platform: an iOS STT provider exists (`ios_stt_provider.gd`, `LoquiSpeechIOS`).
4. § Combat flow: the horde uses `get_speech_challenge_for_stage`, not `get_random_speech_challenge`.
5. § State machines: `EnemyState` has no `handle_input`. `EnemyStateSearch`, the Chase subclasses and
   `BossRangedAttack` aren't listed.
6. § Title buttons read "Start Tutorial" / "Endless Horde", not "Tutorial" / "Main Game".
7. § Mic-only mode: the voice commands also include "move backwards", "stop", "halt" etc. Per-level hiding mainly
   uses `LevelMetadata`; the scene-name match is only the fallback.
8. § MobileSafeLayout "assumes 640×480" is superseded by ViewScale.
9. Input: attack is also J, movement also the arrow keys.
10. Generated but undocumented: `tools/art_build/*`, `tools/arena_build/*` (arena .tscn, `Props.png`),
    `tools/art_qa/*`, `audio/music/*.ogg` (`build_music.py`), `audio/sfx/*.wav` (`build_sfx.py`), and the old
    40x64 NPC sheets (`build_npcs.py`).
11. Pip's `dialog_lines` are dead because `conversation_id` wins. Wren and Lyra use linear dialog, not CampConversation.
12. `npc_02.tres` says "press E to talk"; interact is F (E is `use_potion`).
13. Mac-only paths: the `python3.13` commands, `gen_phonemes.py`'s gruut path, and `run_headless_tests.find_godot`.
14. `Level.NO_OPTIONAL_MIC` includes "TitleScreen", but the title isn't a Level.

## Reuse candidates for the story mode

| Need | Reuse | Gap |
|---|---|---|
| Hearing speech | `STTManager` + providers, `hold_mic` | none: keep everything behind it |
| Matching commands | `IntentMatcher.best_intent`, `PhoneticMatcher.match_words` | command vocab tables |
| Pronunciation | `PronunciationManager` scorer (web) | phonemes for new phrases via `gen_phonemes.py` |
| Read-aloud | `TTSManager.speak`, the Listen button pattern | — |
| Battle speech card | `PlayerHud.show_speech_challenge` / tiles / feedback | extract a `SpeechChallengeRunner` from `enemy.gd` (shared-code risk) |
| Word tiles | `WordTracker.lookalike_phrases`, `PlayerHud.show_word_tiles`, `DialogSystem.set_say_tiles` | picture tiles |
| Talking to NPCs | `DialogSystem` conversation + Say-it box, `CampConversation` / `CampLines` format | a story-specific conversation script |
| Shops | `CampShop` | story shop items |
| Weapons and looks | `WeaponCatalog`, `PlayerManager.equip_weapon`, `LookCatalog`, `PlayerLook` | — |
| Cast art | `make_npcs.py` (`NPC_LOOKS`), `JobBadge`, `NPC` + `npc_hero_style.tscn` | — |
| Monster art | `tools/art_build/pixrig.py`, `build_bosses.py` | battle-pose sheets |
| Maps | `grass-01` tileset, `Props.png` via `build_props.py`, `LevelTransition`, `LevelMetadata` | town props, a non-horde map builder |
| Travel | `LevelManager.load_new_level`, `SceneTransition`, `Level` | — |
| Saving | `SaveManager` dict (unknown keys are kept by progress; add a top-level key) | `story{}` key + migration |
| Stats | `ProgressTracker.record_phrase` | — |
| Tutorial and quest prompts | `TrainingCoach`, `CoachBanner`, `GuidePointer`, `CoachTips` | — |
| Music and SFX | `build_music.py` / `build_sfx.py`, `MusicManager.play_track` | new tracks |
| Input | `UiInputRouter` layers, `MobileSafeLayout` | — |



## Story mode (added after this map was first written)

See `AGENTS.md` § Story mode and `docs/story_mode/PLAN.md` ("As built"). Code lives in `story/`:

| Folder | Classes |
|---|---|
| root | `StoryState` (save data), `StorySession` (swap, travel, rest, respawn) |
| `levels/` | `StoryLevel` + generated region scenes (`dunmire`, `reedway`, `goblin_hideout`, `cobbleford`, `whisperwood`, `hamlet`, `ashvale`, `old_bridge`, `varl_pass`) |
| `speech/` | `StorySpeechRunner`, `StorySpeechPanel` |
| `curriculum/` | `StoryWords` (phrase table loader), `StoryCurriculum` |
| `conversation/` | `StoryConversation` (beat interpreter), `StoryLines`, `StoryLinesLater`, `StoryShop`, `StoryPictureBubble`, `StoryCard` |
| `quests/` | `StoryQuests`, `StoryHud`, `QuestLogScreen` |
| `battle/` | `BattleScreen`, `BattleStateMachine`, `states/BattleState*` |
| `data/` | `StoryParty`, `StoryMonsters`, `StoryChapters` |
| `world/` | `StoryMonster` (+ state machine), `StoryInteractable`, `StoryExit`, `StoryWorld` |
| `kingdom/` | `StoryKingdom`, `KingdomScreen`, `StoryBuilding` |
