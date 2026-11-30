class_name WeaponDrops
extends RefCounted
## Rare weapon drops in the horde: a weapon the hero doesn't own yet. Bosses
## always drop one (while any are left); normal enemies very rarely do, and only
## from NORMAL_FROM_STAGE on, so weapons are mostly earned (bought with coins at
## the Smith or won from bosses). Never in Training, and never a weapon that is
## already lying on the ground. Pacing model: about the first weapon by stage
## 9-10 and all five by stage 30-36 (prices in items/weapons/<id>.tres).

const NORMAL_CHANCE := 0.002
const NORMAL_FROM_STAGE := 10

## Weapon ids currently lying on the ground (kept by ItemPickup).
static var lying := {}
static var rng := RandomNumberGenerator.new()


## "" when nothing drops.
static func roll(is_boss: bool, random: RandomNumberGenerator, in_horde: bool, stage: int) -> String:
	if not in_horde:
		return ""
	var left: Array[String] = []
	for id in WeaponCatalog.ids():
		if not PlayerManager.owns_weapon(id) and not lying.has(id):
			left.append(id)
	if left.is_empty():
		return ""
	if not is_boss and (stage < NORMAL_FROM_STAGE or random.randf() >= NORMAL_CHANCE):
		return ""
	# The cheapest missing weapon first: drops feel like steady upgrades.
	return left[0] if is_boss else left[random.randi_range(0, left.size() - 1)]


## True in a real horde run (not the tutorial or the practice levels).
static func in_horde(tree: SceneTree) -> bool:
	var scene := tree.current_scene
	return scene != null and scene.name == "EndlessHorde"
