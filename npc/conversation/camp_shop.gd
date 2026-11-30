class_name CampShop
extends RefCounted
## Prices, refusals and purchases for everything the camp NPCs sell.
## Coins are PlayerManager.bonfire_points.

const ITEM_PATHS := {"apple": "res://items/apple.tres", "potion": "res://items/potion.tres"}
const ITEM_PRICES := {"apple": 2, "potion": 4}
## Apples / potions carried before the Cook says the pack is full; Pip's
## satchel (PlayerManager.satchel_rank) adds one of each per rank.
const CARRY_CAP := 3
const SATCHEL_BASE_PRICE := 15
const SATCHEL_PRICE_STEP := 10
const DISCOUNT := 1
const STATS := ["vitality", "might", "haste", "crit"]
## Weapon offers are "weapon:<WeaponCatalog id>".
const WEAPON_PREFIX := "weapon:"


static func weapon_id(offer_id: String) -> String:
	return offer_id.substr(WEAPON_PREFIX.length()) if offer_id.begins_with(WEAPON_PREFIX) else ""


static func carry_cap() -> int:
	return CARRY_CAP + PlayerManager.satchel_rank


## "Apples 2/3  Potions 3/3 (full)": what the satchel holds, for the shop.
static func bag_text() -> String:
	var parts: PackedStringArray = []
	for id in ["apple", "potion"]:
		var n := PlayerManager.item_count(ITEM_PATHS[id])
		var noun: String = (load(ITEM_PATHS[id]) as ItemData).name + "s"
		parts.append("%s %d/%d%s" % [noun, n, carry_cap(), " (full)" if n >= carry_cap() else ""])
	return "  ".join(parts)


static func price(offer_id: String) -> int:
	if offer_id == "satchel":
		return SATCHEL_BASE_PRICE + SATCHEL_PRICE_STEP * PlayerManager.satchel_rank
	if offer_id in STATS:
		return PlayerManager.upgrade_cost(offer_id)
	if ITEM_PRICES.has(offer_id):
		return ITEM_PRICES[offer_id]
	if weapon_id(offer_id) != "":
		return WeaponCatalog.get_weapon(weapon_id(offer_id)).price
	return 0


static func discounted_price(offer_id: String) -> int:
	return maxi(price(offer_id) - DISCOUNT, 1)


## Returns "", "maxed", "owned", "full" or "broke" (checked in that order).
static func refusal(offer_id: String) -> String:
	if offer_id == "haste" and PlayerManager.haste_rank >= PlayerManager.HASTE_MAX:
		return "maxed"
	if offer_id == "crit" and PlayerManager.crit_rank >= PlayerManager.CRIT_MAX:
		return "maxed"
	if offer_id == "satchel" and PlayerManager.satchel_rank >= PlayerManager.SATCHEL_MAX:
		return "maxed"
	if weapon_id(offer_id) != "" and PlayerManager.owns_weapon(weapon_id(offer_id)):
		return "owned"
	if ITEM_PATHS.has(offer_id) and PlayerManager.item_count(ITEM_PATHS[offer_id]) >= carry_cap():
		return "full"
	if PlayerManager.bonfire_points < price(offer_id):
		return "broke"
	return ""


static func buy(offer_id: String, discounted: bool) -> bool:
	if offer_id in STATS:
		var err: String = PlayerManager.try_upgrade(offer_id, DISCOUNT if discounted else 0)
		if err != "":
			print("⚠️ CampShop: upgrade %s refused: %s" % [offer_id, err])
		return err == ""
	if offer_id == "satchel":
		return _buy_satchel(discounted_price(offer_id) if discounted else price(offer_id))
	if ITEM_PATHS.has(offer_id):
		return _buy_item(offer_id, discounted_price(offer_id) if discounted else price(offer_id))
	if weapon_id(offer_id) != "":
		return _buy_weapon(weapon_id(offer_id), discounted_price(offer_id) if discounted else price(offer_id))
	print("❌ CampShop: unknown offer '%s'" % offer_id)
	return false


## Pays, adds it to the armory and puts it in the hero's hand (which saves).
static func _buy_weapon(id: String, cost: int) -> bool:
	if PlayerManager.owns_weapon(id) or PlayerManager.bonfire_points < cost:
		return false
	PlayerManager.bonfire_points -= cost
	PlayerManager.unlock_weapon(id)
	PlayerManager.equip_weapon(id)
	print("✅ CampShop: bought weapon %s for %d" % [id, cost])
	return true


static func _buy_satchel(cost: int) -> bool:
	if PlayerManager.satchel_rank >= PlayerManager.SATCHEL_MAX or PlayerManager.bonfire_points < cost:
		return false
	PlayerManager.bonfire_points -= cost
	PlayerManager.satchel_rank += 1
	SaveManager.save_game()
	print("✅ CampShop: satchel rank %d for %d" % [PlayerManager.satchel_rank, cost])
	return true


static func _buy_item(offer_id: String, cost: int) -> bool:
	if PlayerManager.bonfire_points < cost:
		return false
	PlayerManager.bonfire_points -= cost
	var item: ItemData = load(ITEM_PATHS[offer_id])
	if not PlayerManager.INVENTORY_DATA.add_item(item):
		PlayerManager.bonfire_points += cost
		print("⚠️ CampShop: inventory full, refunded %d for %s" % [cost, offer_id])
		return false
	SaveManager.save_game()
	print("✅ CampShop: bought %s for %d" % [offer_id, cost])
	return true
