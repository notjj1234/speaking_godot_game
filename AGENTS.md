# AGENTS.md

Loqui Quest — a 2D topdown RPG in **Godot 4.7** (Forward Plus) where you fight enemies by speaking. Voice/STT is the core mechanic.

## Running / building

- **No `godot` binary is installed on this Mac** (not in PATH, not in `/Applications`). You cannot run or export the project here. Do not invent a run/lint/test command that doesn't exist.
- Main scene: `res://levels/title_screen/title_screen.tscn` (set in `project.godot`).
- There is no test framework, linter, or formatter. Verification is manual via the Godot editor, which isn't available in this environment.

## Platform & STT architecture (the important part)

Speech-to-text uses a **provider pattern** with a base class, selected at runtime by platform:
- `speech_to_text/stt_provider.gd` — abstract base (`SttProvider`)
- `android_stt_provider.gd` — uses the `SpeechToText` Android singleton from the enabled editor plugin `addons/speech_to_text_android/` (AARs committed in its `bin/`)
- `web_stt_provider.gd` — wraps the browser Web Speech API via `JavaScriptBridge`
- `unavailable_stt_provider.gd` — fallback

Selection happens in `speech_to_text/STTManager.gd:_create_provider()`. Keep new STT backends behind this pattern; don't special-case platforms in callers.

Known platform reality (README is partially stale; web is now the primary focus and works):
- **Android**: fully functional STT.
- **Web**: functional via Web Speech API (needs a Secure Context — see below).
- **Windows**: plays but speech challenge does NOT work.
- STT code paths are heavily gated on `OS.has_feature("web")` and `OS.get_name() == "Android"` — mind this when editing shared code.

## State machines (player & enemy)

Player and enemy AI both use a **custom child-node state machine** (not Godot's built-in):
- Player: `player/Scripts/player_state_machine.gd` (`PlayerStateMachine`) + base `state.gd` (`State`); states are `Node`s under the machine, e.g. `state_idle.gd`, `state_walk.gd`, `state_attack.gd`, `state_stun.gd`.
- Enemy: `enemies/scripts/enemy_state_machine.gd` (`EnemyStateMachine`) + `states/enemy_state.gd` (`EnemyState`); states in `enemies/scripts/states/` (`chase`, `idle`, `wander`, `stun`, `destroy`).
- The machine's `process_mode` starts `DISABLED`; `Initialize(entity)` collects child states and flips it on. A state implements `init` / `enter` / `exit` / `process` / `physics` / `handle_input` and returns the next state (or `null`).
- **Footgun**: `State.player` and `State.state_machine` are **`static var`** (shared across all player states). `EnemyState` uses instance `var enemy` / `var state_machine` instead. Don't "normalize" the static to instance casually, and remember edits to it affect all player states at once.
- Add a new behavior by adding a child `Node` + extending `State`/`EnemyState`; the machine picks up children automatically.

## Weapons

- Six weapons, one `WeaponData` resource each (`items/weapons/<id>.tres`, class in `weapon_data.gd`): price, `damage_bonus`, `reach_bonus`, `hit_radius`, `swing_time`, `style` (SLASH / THRUST / CHOP / CAST; CAST is appended last so stored ints keep their meaning), `projectile_speed` / `projectile_range` (CAST only), `trail_color`, `sparkles`, a 16x32 sprite (`items/weapons/sprites/`, head up) and its `grip` pixel. `WeaponCatalog` lists them in shop order (stick, sword, spear, axe, staff, hammer); the stick is the free starter and the fallback for unknown ids. Add a weapon = one `.tres` + one PNG + its id in `WeaponCatalog.IDS`.
- `PlayerManager.owned_weapons` / `equipped_weapon` (saved in the bonfire dict as `weapons` / `weapon`); `unlock_weapon`, `equip_weapon` (owned only, saves, emits `weapon_changed`), `current_weapon()`. `attack_damage()` adds the weapon's bonus. Old saves (sword as a bag item + `sword_equipped`) migrate in `_apply_saved_weapons`.
- The sword is no longer drawn into the hero: `player/Sprites/PlayerSprite03.png` is `PlayerSprite02.png` with it erased (`tools/art/strip_baked_sword.py`; 02 is kept). The weapon is `Sprite2D/WeaponRig` (`player/Scripts/player_weapon.gd`, `PlayerWeapon`): carried on his back between attacks, swung from the hand by the Attack state (body frames run at `0.3 / swing_time`, the swoosh is tinted, the hurtbox goes to `17 + reach_bonus` with `hit_radius`; the scene's hurtbox position tracks are disabled). While swinging, the grip pixel sits on the pivot, and the pivot follows the glove for the body frame being drawn (`PlayerWeapon.HAND_BY_FRAME`, measured from PlayerSprite03; the up frames 24-26 are estimates because the cape hides the hands). Retiming or redrawing the attack frames means re-measuring that table.
- The Magic staff is ranged (`style = CAST`): no melee hurtbox and no swoosh. After the usual 0.075 s, `State_Attack._cast_bolt` fires a `PlayerBolt` (`player/Scripts/player_bolt.gd`, a `BossProjectile` subclass with mask 256, group `player_bolt`) from `PlayerWeapon.tip_global_position()` into the level. It hits one enemy and then frees itself; walls and its lifetime (`range / speed`) also free it. Aim assist (`_aim_direction`) bends it toward the nearest live `"enemy"` within range and 45° of the facing, judged from his body. The bolt is placed, then `reset_physics_interpolation()` is called (as boss shots do); without it, it flashes in from the origin. The bolt is freed long before its challenge ends, so `enemy_destroyed` may carry `null`; `EnemyStateDestroy` then falls back to `Enemy.challenge_hit_position`. Never read the challenge hurt box without `is_instance_valid`. Weapon art comes from `tools/art/make_weapons.py` (the hero sheet's palette).
- Getting them: the Smith's "Weapons" chip opens `CampConversation` Step.ARMORY (one chip per weapon with its picture: "Axe - 10 gems" or "Use Axe", then Back); saying a weapon's name at the Smith goes straight to it; buying goes through the normal offer -> practice path with offer id `weapon:<id>` (`CampShop`). Rare drops: `WeaponDrops.roll` (horde only: bosses always while any are missing, normal enemies 2%), called from `EnemyStateDestroy`; a weapon pickup (`ItemData.weapon_id`) unlocks and equips at once. The pause menu's Weapon row (shown once you own two) switches.

## Combat sounds

- Generated, stdlib only, by `tools/audio_build/build_combat.py` (seeded per sound, byte-identical reruns) into `audio/combat/<id>_<n>.wav` plus the table `audio/combat/combat_bank.gd` (`CombatBank.SOUNDS`: id -> variant paths). Edit the generator, never the outputs. Ids: `voice_<girl|boy>_<attack|hurt|death>` (formant-synth voice barks: glottal pulse + "h" onset + 3 vowel formants; the girl about 320 Hz, the boy about 190 Hz; saturated to about -10 dBFS rms so they sit clearly over swings and hits, which players found too faint before; `test_combat_audio` pins the level), `weapon_<id>_<swing|hit>` (the staff's swing is its cast, its hit the bolt's), `enemy_<kind>_<hit|die>`. Older recordings stay in as extra variants (`KEPT`: the sword swoosh, bandit / orc / skeleton hit + die, slime `hit_00` as a hit and `hit_01` as a death). A new weapon or enemy kind needs its sounds added to the generator; until then it falls back to the stick / slime (`Sfx.resolve_combat`).
- Played by `Sfx.play_combat(id, heavy)` (`audio/sfx_player.gd`, SFX bus, so the SFX volume / mute settings apply): a random variant (never the same twice in a row), +-7% pitch, a per-id cooldown (0.06 s; hero attack voice 0.5 s, hurt 0.3, death 1.0) so a horde can't stack hits, `heavy` (bosses) = pitch x0.75 and +4 dB. **Silent while `WordTracker.speech_challenge_active`** (nothing leaks into STT): the killing blow's impact plays before `_take_damage` sets the flag, the death sound after the challenge clears it. `Sfx.play_voice(event)` picks the hero's body from the look.
- Hooks: `State_Attack.enter` (weapon swing + `Player.attack_voice()`, a shout on ~60% of swings; tags `HurtBox.weapon_id`, also set on `PlayerBolt`), `Enemy._take_damage` (weapon impact if the hurt box has a `weapon_id`, then `enemy_<sound_kind()>_hit` while hp > 0; the practice dummy too), `EnemyStateDestroy.enter` (die), `Player._take_damage` (hurt cry; a horde death plays the death cry and calls `GameOver.show_defeat()` `DEFEAT_CRY_SEC` (0.8 s) later, token- and scene-guarded; `Player.on_defeat` lets tests time it). The enemies' `stun_*` / `destroy_*` animation audio tracks are disabled (kept in the scenes) so nothing plays twice; the hero's `damaged` effect animation still plays the `hit_player` thud under the hurt cry. Tested by `test_combat_audio`.

## Hero looks (customization)

- The hero is drawn through a palette shader (`player/look/hero_palette.gdshader`). A **parts map** (`player/Sprites/look/parts_<style>.png`, the same 16x3 grid as PlayerSprite03) stores a palette slot in each pixel's red channel, and the look's colours live in a 64x1 palette texture (`LookCatalog.palette_image`). Slots: 1 outline, 2-7 hair, 8-10 cape, 11-13 skin, 14 face shade, 15 blush, 16-19 shirt, 20-22 pants, 23-25 boots and belt, 26-28 gloves, 29 iris, 30 eye white, 31-33 buckle metal, 34+ fixed overlay colours. With the default look the result is pixel-identical to PlayerSprite03 (asserted by `tools/art/make_looks.py --check` and `test_looks`). The Sprite2D keeps PlayerSprite03 as its texture, so the editor and the no-shader fallback show today's hero. The shader multiplies by the vertex colour, so modulate (the hit flash) still works.
- 16 categories (`LookTables.CATEGORIES`): colours (hair, skin, eyes, cape, shirt, pants, boots, gloves, metal) are ramps; shapes are a hairstyle (its own parts map) or back / body / bottom / neck / face / hat overlays (drawn in that order, `make_looks.OVERLAY_ORDER` = `PlayerLook.OVERLAYS`). One generated `LookOption` .tres per option in `player/look/<category>/`, plus `LookOutfit` presets in `player/look/outfits/`. **Everything under `player/look/` (except the hand-written .gd/.gdshader) and `player/Sprites/look/` is generated by `tools/art/make_looks.py`; edit the generator, never the outputs.** Colour ramps are in `tools/art/look_data.py`, hairstyles in `look_shapes.py` (operations on the original mop: trim, shave, curls, spikes, pasted pieces), and overlays in `look_overlays.py` (one drawing per facing). `--preview DIR` writes labelled/colour/style/overlay/outfit contact sheets.
- Shapes stay aligned because the head is rigid in the sheet: every frame is its facing's idle frame (0 / 3 / 6) moved down 0-2 px (`head_offsets`). Overlays are `Sprite2D`s that `PlayerLook` (`player/look/player_look.gd`, node `Sprite2D/Look`) adds as children of the hero's Sprite2D, before WeaponRig. Each copies the body frame on `frame_changed`, so walk bob, attacks, stun and the left flip come free; the back layer sits behind the body except in the up frames. Labelling the sheet's shared colours (the iris uses the cape green, the eye white the shirt grey, the cheeks the hair reds; gloves and boots share the leather) is done by position in `make_looks.label` plus `LABEL_OVERRIDES`. Redrawing the sheet means rerunning the generator and checking its label sheet.
- `PlayerManager.appearance` ({category: id}), `look_chosen` and `saved_outfits` (3 slots) are saved in the bonfire dict as `look` / `look_chosen` / `outfits`, cleaned by `LookCatalog.sanitize`. A save from before looks existed keeps today's hero and never forces the picker. `set_look`, `wear` (whole or partial look), `save_outfit` and `commit_look` (Done: sets `look_chosen` and saves); `appearance_changed` makes `Player.refresh_look()` re-dress him. Settings -> Reset restores the default and shows the picker again.
- **Girl / Boy** is the `body` category (`tools/art/look_body.py`). Neither is an overlay: the boy is PlayerSprite03 (the mop parts map) and the girl is her own body map, `girl_body`, built per frame from it: `GIRL_DROP` columns are taken out of every row below the chin (`NECK_ROW` 28, so her face and mouth stay the boy's) (shoulders, chest, arms and stance narrow together, so her head reads bigger), the waist and legs are eroded 1 px (slimmer legs, smaller boots), her eyes stay the boy's (players found taller eyes alien) with a small lash flick at each outer corner (`LASHES`, `LASH_OVERRIDES` for shut-eyed stun frame 30), and her mouth (`MOUTH`) is pink lipstick (`LIPSTICK`, the fixed mid pink: all 30 fixed slots are taken). Her **head** is narrower and softer too (`look_body.girl_head`): above the neck `HEAD_DROP` columns come out (facing down / up one cheek column each side, so face and hair dome are 2 px narrower; sideways one behind the skull and one cheek column, so her eye and mouth sit 1 px back), with a merge rule so a dropped thin rim or strand survives, seams outlined again, and facing down the jaw tapers (`CHIN_TAPER_ROW`). It runs AFTER each girl layer is drawn at the boy's coordinates, on every layer that can sit on her head (her body map, every hairstyle, and a girl version of every hat / face / neck / back item, `make_looks.HEAD_CATS`), so they stay aligned; the lashes go on after it (`_lashes`). Worn items are still drawn against the unnarrowed maps (`GIRL_PRE_HEAD`), so the boy's items don't change. Every hairstyle, bottom and worn item is generated again for her (`parts_<style>_girl.png` / `<cat>_<id>_girl.png`, `LookOption.parts_girl` / `overlay_girl`); `PlayerLook.apply` swaps them in when `LookCatalog.is_girl(look)`. Her fists sit closer to the middle, so `PlayerWeapon.hand_position` adds `LookCatalog.girl_shift_x` (from the generated `LookTables.GIRL_DROP` / `GIRL_CX` / `FACING_OF`). **Bottoms** (`bottom`: pants = no overlay, shorts, skirt, long skirt, tutu) are generated per frame from the labelled pants pixels: they start below the belt (buckle / strap row), flare, use the pants slots, paint only over pants / leg outline / background (never cape, shirt, gloves, boots), and turn the legs below the hem into bare skin so a skirt never reads as trousers. **Girl / boy / neutral items**: `look_data.GENDER` tags options girl or boy (absent = neutral; colours are always neutral), written into `LookOption.gender` / `LookOutfit.gender` (outfits from their `body`) and `LookTables.GENDER` / `OUTFIT_GENDER`. The editor lists the hero's own items plus neutral ones (`LookCatalog.ids_for` / `outfits_for`); the "Show all" chip on the sub-chip row lists everything (cross-wear; a worn cross item always stays listed). Random keeps the body (`random_look(rng, body)`). Switching Girl / Boy (the Body chip or the hero page after first play) runs `LookCatalog.swap_for_body`: only the other body's items change, via `look_data.BODY_SWAP` (generation asserts every swap goes to a real item that isn't the same body's). Saves keep any id (`sanitize` ignores tags). `test_looks` also checks that nothing floats: every overlay piece touches the body, and no hairstyle has more loose bits than the original sheet (its antenna strand); `look_body._reattach` rejoins cape tips that narrowing cuts off. First play opens on "Who is your hero?" (Girl wears `LookScreen.GIRL_STARTER` = `look_data.GIRL_STARTER`, Boy `BOY_STARTER`; both partial, so colours and extras stay). Afterwards the "Girl / Boy - change" button under the preview reopens that page (with Back), and Body is also a normal chip. The preview's `WALK` frames ping-pong like player.tscn's walk (a 9-10-11-12 loop that jumps back to 9 reads as a limp; `npc_hero_style.tscn` does the same).
- Where: `LookScreen` (`gui/look_screen/look_screen.gd`, a CanvasLayer built in code, tap-only through UiInputRouter, pauses the tree) opens from the camp **mirror** (`levels/endless_horde/camp/camp_mirror.tscn`, same interaction as CampFire, touch prompt "Look") and once before the first lesson of Training while `look_chosen` is false. Groups Outfits / Hair / Body / Clothes / Extras, paged option grids (8 per page), Random, Undo, 3 saved looks, Done. All looks are free (`LookOption.price` is unused for now).

## Camp NPCs, chests and the title decoration

- **Hero-style NPCs** (Mira the Tailor, Pip, Wren, Lyra): `tools/art/make_npcs.py` renders each `look_data.NPC_LOOKS` look into `npc/sprites/hero_style/<id>.png` (the hero's 16x3 grid, baked, no shader) and a 400x148 portrait (`npc/sprites/portraits/<id>_portrait.png`, 4 frames DialogSystem cycles while she talks: neutral, mouth open, blink, smile) drawn from the same layers as the sheet (her girl body and head; `test_npcs_female` checks the portrait matches the sheet). They use `npc/npc_hero_style.tscn` (same `npc.gd`, hero frames for idle/walk). Mira's `conversation_id = "tailor"` (`CampLines`) offers "New look" (action `look` -> `camp.gd` opens LookScreen). The older NPCs keep their 40x64 sheets.
- **Chests** (`interactables/treasure_chest/`): `item_data` x `quantity` into the bag, `gems` into `bonfire_points`, `sticker_id` unlocks a rare title sticker, `signal opened`. `persistent = false` for spawned chests (never touches `IsOpen` / the save); `big` = the gold boss chest. Live uses: the **boss chest** at camp (`camp.gd:_place_boss_chest`, while `ProgressTracker.boss_reward_pending()`; opening it claims the reward and saves, so leaving unopened keeps it for the next visit), a transient **bonus chest** in the horde on every 5th non-boss stage clear (`HordeCurve.is_bonus_chest_stage`, `bonus_chest_gems`, `horde_waves.spawn_bonus_chest`, 25% rare sticker), and Training's `chest` lesson (after `gems`; gems + the Golden Gift sticker).
- **Title hero** (`gui/title_decor/title_hero.gd`, `TitleHero`, a flat Button bound through UiInputRouter): the player's hero in the title's bottom-right corner, in their look, running a little `ROUTINE` (breathe, look around, stroll, hop, wiggle; breathing only with reduce motion), with an "Edit" tag. A tap opens `LookScreen` with `on_title = true`: Done calls `commit_look(false)` (settings `decor_hero_look`) and `SaveManager.patch_saved_look` (only `bonfire.look` / `look_chosen` / `outfits` change in save.sav; no save = nothing written), never `save_game()` (there's no level at the title). The title's `_ready` calls `PlayerManager.restore_look_for_title()` (the save's look, else `decor_hero_look`), so Main Game and the hero start from the saved look.
- **Title decoration** (`gui/title_decor/`): `StickerCatalog` over the generated `StickerTables` (`tools/art/make_stickers.py`: crops of the game's own art plus small drawings, all with a white rim + outline; ~60 free, 14 rare). `TitleDecor` sanitizes the saved list (fractions of the screen, scale 1-4, flip, at most 60, one `@hero` = the player's hero in `decor_hero_look`, copied by `commit_look`). Saved in **settings.cfg `[decor]`** (`SettingsManager.decor_*`), not the save, because the title shows before any save loads; Settings -> Reset clears it. The title's `DecorLayer` (`TitleDecorLayer`) draws it above `Dim` and below the menu; the **Decorate** button (built in code between Journal and Settings) opens `DecorateScreen`: tray of stickers (locked rare ones show "?"), tap the screen to place, tap + drag to move (it reads `InputEventScreenTouch` / `ScreenDrag`: the project emulates touch from the mouse), Bigger / Smaller / Flip / Front / Delete / Clear all (asks twice) / Backdrop (the 4 arenas) / Tint / Hero, Done saves.

## Combat & speech-challenge flow

- Damage uses an Area2D pair: `HitBox` (`general_nodes/hit_box/hit_box.gd`) emits `damaged(hurt_box)`; `HurtBox` (`general_nodes/hurt_box/hurt_box.gd`) carries `damage` and calls `a.take_damage(self)` on overlap.
- On an enemy reaching 0 HP (`enemies/scripts/enemy.gd:_take_damage`): the game **pauses**, a challenge is chosen via `/root/WordTracker.get_random_speech_challenge()`, shown in the PlayerHud, and STT starts. Success → `enemy_destroyed` → `EnemyStateDestroy` runs the destroy animation then `queue_free`.
- **Speech-match logic** (in `enemy.gd:_on_listening_completed`): both platforms accept a normalized **substring** match plus a fuzzy pass (`PhoneticMatcher.transcript_contains_fuzzy`, 0.72 threshold). **Web additionally**: fuzzy-matches live partial transcripts, and runs a phoneme forgiveness pass — the mic clip is recorded during the challenge (`_begin_web_scorer_capture`) and scored against `sentence_data/phonemes.json` phonemes, passing at ≥ 75/100 (the score shows on the success toast). On final fail the enemy heals to full and the HUD shows "Out of tries — the enemy recovers!". Non-horde "death" refills HP with a "Practice — you can't die here!" HUD notice instead of being silent.
- On **web**, a challenge never fails on silence — STT keeps restarting and the Speak button plus **pick-the-word tiles** are the escape hatch. Don't regress this.
- **Typing answers is developer-only** (players on phones/tablets have no keyboard; desktop players move with the keyboard but never type answers): `SettingsManager.dev_mode` (**Ctrl+`** = `dev_toggle` action, `?dev=1` in the web URL, or five taps on the version badge; saved in `settings.cfg [dev]`) sets `PlayerHud.typed_test_input`. Look-alike tiles come from `WordTracker.lookalike_phrases(target, n)` (same length band, no side effects). Players get word tiles instead (`Enemy._offer_word_tiles` → `PlayerHud.show_word_tiles` / `word_tile_picked`): offered when there's no STT, on a mic error, after a missed attempt, or after `tiles_after_sec` (10 s) with nothing heard. The right tile wins (not logged as a spoken word); a wrong one costs a try. Camp's Say-it box offers tiles after `FALLBACK_AFTER_MISSES` (`DialogSystem.set_say_tiles` / `say_tile_picked`); a tile purchase pays full price.
- STT signals are wired/unwired per challenge (`_connect_stt_signals` / `_disconnect_stt_signals`) plus separate `_connect_fallback` / `_connect_speak_button`. Web also toggles the touch-controls challenge mic (`begin_challenge_mic` / `end_challenge_mic`).

## Google Sheets integration

- `google_sheets/sheets_manager.gd:5` has a **placeholder** `const API_URL = "YOUR APP SCRIPT URL"`. Until replaced with a real Apps Script URL, Sheets calls fail.
- The game deliberately falls back to local data when Sheets is unavailable:
  - Sentences: `res://sentence_data/sentences.txt` (each line = one word or sentence; multi-word lines count as sentences).
  - Built-in defaults live in `00_globals/global_word_tracker.gd` (`DEFAULT_WORDS` / `DEFAULT_SENTENCES`).
  - `global_word_tracker.gd` merges Sheets data over the local fallback, so a broken placeholder URL must not break gameplay.
- Testing offline: expect `[INFO] Loaded local fallback` messages; the `[ERROR]` path only means Sheets is unreachable.

## Autoloads (singletons) — registered in `project.godot`

```
STTManager       speech_to_text/STTManager.gd
LevelManager     00_globals/global_level_manager.gd
PlayerHud        gui/player_hud/player_hud.tscn
PlayerManager    00_globals/global_player_manager.gd
SceneTransition  gui/scene_transition/scene_transition.tscn
PauseMenu        gui/pause_menu/pause_menu.tscn
SaveManager      00_globals/global_save_manager.gd
WordTracker      00_globals/global_word_tracker.gd
SheetsManager    google_sheets/sheets_manager.gd
DialogSystem     gui/dialog_system/dialog_system.tscn
SettingsManager  00_globals/global_settings.gd
AppFocusAudio    00_globals/app_focus_audio.gd   (mutes Master while a native app is paused)
```

Access these via `/root/NAME` (e.g. `/root/WordTracker`). `WordTracker` resolves `SheetsManager` lazily (STTManager no longer talks to Sheets) because autoload `_ready` may run before other nodes exist.

## Level / travel system

- `LevelManager.load_new_level(level_path, transition_name, offset)` (`00_globals/global_level_manager.gd`) is the single way to change levels: pause → `SceneTransition.fade_out()` → `change_scene_to_file` → fade_in → unpause.
- Player is a **global singleton** (`PlayerManager`) that is **reparented into each level**: the `Level` root node (`levels/scripts/level.gd`, class `Level`) calls `PlayerManager.set_as_parent(self)` on ready and `unparent_player` on free. Most level root scenes are therefore not self-contained player scenes.
- `LevelTransition` (`levels/scripts/level_transition.gd`, an `Area2D`): each marker has `level` (target .tscn), `target_transition_area` (matching name on the destination), `side`, `size`. On load the destination marker `_place_player()` matches `LevelManager.target_transition`, positions the singleton player, and nudges it opposite the travel direction.
- Title screen (`levels/title_screen/title_screen.gd`): "Tutorial" → Guided Training (`levels/training/training.tscn`, always). "Main Game" → Training on the first launch (until `TrainingState.is_completed()`), otherwise `levels/endless_horde/endless_horde.tscn`. Before leaving it calls `_prime_web_mic()` to request the browser mic permission — keep that ordering. The old tutorial (`playground.tscn`, `tutorial_area/01-03`) is kept but no longer linked.

## Guided Training (the tutorial)

- `levels/training/training.gd` (`extends Level`, scene root **must** be named `Training`: that name makes it a non-horde level, so deaths refill HP, and `TrainingState.in_tutorial()` keys off it). It loads horde arena 1 and runs 13 step-gated lessons through `TrainingCoach` (`training_coach.gd`) shown in the Trainer's `CoachBanner` (`coach_banner.gd`, CanvasLayer 5). Each lesson shows the full bubble (480 wide, font 17), then after `collapse_sec` (4 s) or the first move/attack it shrinks to a top-left pill (46 tall, font 16, ends at y 50 to clear the HUD mic-banner line; under the pause button on portrait phones) with the lesson's `"goal"`, which pops in when it changes; tap the pill or press H (`coach_toggle` action) to reopen it. Tap-to-continue lessons and flash tips never shrink. It hides (`set_suppressed`) while a speech card or dialog is up.
- The open Trainer bubble moves to the bottom (`CoachBanner.set_avoid(GuidePointer.world_target_rect())`, fed every frame by Training and the camp tour) whenever its top spot would cover the lesson's target.
- Mic switch: touch devices use the cluster's Mic button; desktop has no floating button - the HUD's top-right plate is the switch (`PlayerHud.set_stt_plate_clickable`, signal `stt_plate_pressed`). No STT: no switch, plate says "No mic". Touch Interact only shows while something is in reach (`set_talk_prompt(active, label)`: NPC "Talk", chest "Open").
- Portrait phones: `MobileSafeLayout.portrait_arena_height` gives the map all the height above the controls band and `PlayerCamera.portrait_zoom` zooms to fill it (sides cropped, camera follows). Settings "Touch Controls: On" really forces touch UI (`MobileSafeLayout.set_force_touch_ui`).
- Guide arrows: `GuidePointer` (`levels/training/guide_pointer.gd`, CanvasLayer 9, draw-only, never takes taps). A lesson's optional `"point"` Callable (re-read every frame) returns a world `Node2D` / `Vector2` (bobbing gold arrow, or an edge arrow when off screen), a `Control` / screen-layer button (pulsing ring), or null. `TrainingCoach.pointer` follows it per lesson; Training and the camp tour each own one. Hidden under the pause menu; while a challenge pauses the game only rings show.
- DialogSystem layout: a bottom-centred column (`bar_rect_for`: full width minus 24 on phones, at most 600 wide), name / choices / status indented past a framed portrait card that is a square as tall as the text box (64-112). Chips, the portrait frame, the Say-it box and the result toast share `parchment_style()`. `show_toast(text, good)` shows a short result line above the bar.
- Camp purchases and refusals play their cue through `_play_sfx`, which lifts the mic's game-sound mute (SFX bus) for `CUE_LIFT_SEC`, and show a toast ("Bought! -N gems" / "Need N gems - you have M"). The tour gift, boss reward and treasure chests play `purchase` / `victory`.
- Graces (boss phase `HordeCurve.BOSS_PHASE_GRACE`, split-spawn) go through `Enemy._hold_grace`: a token so only the latest grace ends it, a wall-clock remainder so a long frame can't cut it short, and `in_grace()` so the stun state's `exit()` doesn't clear `invulnerable` mid-grace (it used to, letting a quick swing chain into the next phase's challenge).
- Enemy size: `Enemy.body_scale` (export, set per scene: bandit/skeleton/goblin 1.25, orc 1.5, slime/beetle 1.15) scales the root (art + hit boxes) in `_apply_body_scale`; VisionArea is counter-scaled so detection range is unchanged. Bosses use `BOSS_SCALE` instead, their adds come out at the kind's body size, and split children inherit the parent's scale (`body_scale = 1`).
- Camp conversations (`npc/conversation/camp_conversation.gd`) use only the DialogSystem Say-it box, which has its own Listen / Speak / typing tools (`DialogSystem.set_say_tools`, signals `say_listen_pressed` / `say_speak_pressed` / `say_typed_submitted`). Never call the HUD battle card (`show_speech_challenge`) from camp. Listen there stops the mic, reads the phrase aloud, then listens again by itself (`_on_say_listen`, token-guarded).
- DialogSystem emits `opened` / `closed`; PlayerHud hides the optional-mic banner while a dialog or the speech card is up (and the hint fades after `mic_banner_fade_sec`).
- Lesson targets use `Enemy.make_training_target()` (stands still, harmless, real HP). `make_practice_dummy()` never dies — don't use it for lessons.
- The last lesson loads the camp with `TrainingState.tour_mode = true` (talk → buy → Fight). Fight (or pause → "Skip tutorial") marks Training complete and sets `TrainingState.direct_start`, so the horde starts straight at stage 1 with no practice pad.
- Flags live in `settings.cfg [tutorial]` (`completed`, `tips_seen`) via `SettingsManager`, not the save file; Settings → Reset clears them. The `SettingsManager` setters only change values in memory: closing the Settings screen or the pause menu calls `save_settings()`. Saves made inside Training store the horde path, so Load never resumes mid-tutorial.
- One-time reminder tips: `CoachTips.show_once(host, id, text)` (camp after a death, shop affordable, first boss, new arena).
- First run only: `HordeCurve.first_run_ease(stage, runs)` eases stages 1-5 (0.6 → 1.0) and drops the alive cap by 1.

## Saving & persistence

- `SaveManager` persists a single JSON dict to `user://save.sav`. `save_game()`/`load_game()`; load re-enters the saved level then restores player position/HP/inventory. `load_game()` is a coroutine that silently does nothing on a missing/corrupt save, so anything that awaits the level load afterwards must check `SaveManager.can_load()` first (title and pause Load do).
- `PersistentDataHandler` (`general_nodes/persistent_data_handler/`) marks a node's state for persistence across saves (e.g. already-destroyed enemies) via `SaveManager.add_persistent_value` / `check_persistent_value`, keyed by `scene_file_path + parent name + node name`. Implement `set_value()`/`get_value()` on a handler to persist a node.

## Web export / HTTPS serving

- Export preset **"Web"** → `build/web/` (see `export_presets.cfg`), custom shell `export/web_shell.html`.
- The shell installs a focus guard (`LQ_AUDIO_FOCUS_BEGIN` block, before the engine script): while the page is hidden it suspends every AudioContext, cancels read-aloud speech and disables every `getUserMedia` track (mic/camera); on return it resumes only what was running. Tested by `tools/tests/test_web_audio_visibility.mjs`.
- Browser Web Speech API requires a Secure Context, so the build is served locally over **self-signed HTTPS**:
  ```
  python3 tools/web/play_in_browser.py --phone   # export, then serve for phone testing (preferred)
  python3 build/serve_https.py                   # serve the last export (PORT/HOST env overridable)
  ```
  `tools/web/play_in_browser.py` (no flag) is the desktop path: plain `http://localhost:8060`, no certificate.
- `build/serve_https.py` generates its own certificate in **`build/phone-certs/`** (gitignored) with SANs for
  `localhost`, `127.0.0.1`, `<mac-name>.local` and every current LAN IPv4, regenerating only when the LAN
  changes or it expires. It serves that cert at `/cert.crt` for installing on a phone, self-tests the LAN URL,
  and prints iOS/Android trust steps plus a firewall hint.
- That cert is a CA (iOS only offers full trust for roots) with critical **nameConstraints** (`localhost`,
  `.local`, 127/8, 10/8, 172.16/12, 192.168/16), so its key can never vouch for a real site. Older unconstrained
  certs are regenerated, not reused. Never commit a cert or key: the old `build/web-certs/` (an unconstrained CA
  whose key was public in this repo's history) was removed; without `openssl` the script exits and points to the
  plain-HTTP desktop path.
- The TLS handshake runs per connection in the handler thread with a 30 s timeout (`do_handshake_on_connect=False`),
  so one phone stalled on the certificate warning can't block other requests.
- `build/web/` is a generated export target (`index.html`, `index.js`, `index.wasm`, `index.pck`).

## Mic-only voice command mode

- `touch_controls/Scripts/touch_controls.gd` gives the player a mic-toggle mode driven entirely by voice: spoken commands `move forward` / `move backward` / `move left` / `move right` / `attack` call `Player.move_with_animation()` / `attack_with_animation()`.
- The per-level challenge mic is separate from the toggle (`begin_challenge_mic` / `end_challenge_mic`); the toggle is ignored while a challenge is active.
- `MobileSafeLayout` (class, RefCounted) is the responsive layout helper — assumes 640×480 design with stretch aspect "expand", not a real device rect.
- Some buttons are hidden per-level by **scene-name string match** (e.g. scene names `"02"`, `"Playground"`) — brittle; be careful when renaming levels.

## Android build specifics

- `android/.build_version` = **4.4.stable**, but `project.godot` / `config/features` say **4.7** — the Android toolchain is older than the main project; mind this if you touch Android build config.
- The Android STT plugin is `addons/speech_to_text_android/` (the only entry in `[editor_plugins]`), with `SpeechToText-debug.aar` / `-release.aar` committed in its `bin/`. The old v1 `.gdap` configs live in `legacy/android_v1_speech/` and are not used.
- `android/plugins/BluetoothPlugin/*.java` and `android/plugins/src/com/example/godotgame/BluetoothPlugin.java` exist but appear **unused** — don't assume they're wired into a build.

## Export plugin & committed artifacts

- `addons/exclude_colored_folders/` is an `EditorExportPlugin` that can skip files in **colored** folders (see `file_customization/folder_colors` in `project.godot`) per `addons/exclude_colored_folders/folder_color_operation/<color>`. All settings default to `NO_OPERATION` (no-op) unless configured — if files mysteriously vanish from a build, check these. It is **not** listed in `[editor_plugins]`, so it does nothing until enabled.
- `build/web/` (the generated export: `index.*`) **is committed** to git; re-exporting Web overwrites it.

## Other quirks

- `00_globals/global_word_tracker.gd:get_device_name()` shells out to `getprop` (Android-only) via `OS.execute` with a graceful fallback to `"Unknown Device"` on other platforms — don't remove the fallback.
- Physics layers and input actions (WASD, attack=`,`, interact=E, Esc=pause) are defined in `project.godot`; use the named actions, don't hardcode keycodes.
- Heavy use of ✅/❌/⚠️ emoji prefixes in runtime `print` logging throughout scripts — match this style when adding logs.
- `.godot/` and `export_presets.cfg` are **gitignored** — a fresh clone has no export presets (recreate the "Web" preset: export path `build/web/index.html`, shell `res://export/web_shell.html`, threads off, include filter `sentence_data/*.txt, sentence_data/*.json`). The stray `repomix-output.xml` at repo root is committed.
