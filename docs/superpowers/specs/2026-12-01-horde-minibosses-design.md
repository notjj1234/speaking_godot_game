# Endless Horde — midpoint minibosses (design, as built)

**Why.** Each horde arena runs 20 stages with the same enemy mix before its boss, which the player found too long.
Stage 10 of every arena (10, 30, 50, 70, 90…) is now one miniboss that breaks up the run and hints at that arena's
boss.

**Decisions (from the user).**
- A win does not go to camp. The run goes on, and the stage's bonus chest drops as the big gold chest with extra coins.
- Each miniboss uses a smaller version of its boss's attack plus one signature move of its own.
- New sprite art comes from `tools/art_build/build_bosses.py`.

**Approaches considered.**
1. Signature move each (picked): unique fights that still foreshadow the boss, for a little new code per miniboss.
2. A shrunken copy of each boss: data-only, but the minibosses wouldn't feel distinct.
3. Fully new fighters: the most work, and the weakest foreshadowing.

**The four**

| Stage | Miniboss | Hints at | Signature |
|---|---|---|---|
| 10 | Slime Herald | Slime King: globs, adds | Hop Slam: marks your spot, hops there, lands in a ring of globs; phase 2 adds a minion |
| 30 | Bone Drummer | Bone Captain: bones, thrusts | Bone Boomerang: the bone flies out and comes back; phase 2 throws two |
| 50 | Standard-Bearer | Orc Warlord: telegraphed charges | Double Charge: a quick second charge, then a long stagger to punish |
| 70 | Frost Scout | Frost Bandit: darts, shards | Frost Trail: darts leave lingering frost spikes; 1-shard volleys |

Each has 2 phases, the boss's per-phase HP bar, and challenge bands [2, 3].

**Calls I made**
- Minibosses get no guaranteed weapon drop, to keep weapon pacing.
- One shared `miniboss` music track, so each boss theme stays a surprise.
- A one-time tip on the first miniboss.
- A spawn notice that names the boss.

**Shared code.**
- `enemy.gd` gained profile keys.
- The orc and bandit chase states gained additive hooks; their defaults keep current behaviour.
- `enemy_state_destroy.gd` changed the weapon-drop condition.

See AGENTS.md § Guided Training ("Minibosses") and `tools/tests/test_miniboss.gd`.
