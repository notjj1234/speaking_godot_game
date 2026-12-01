## Story shops: a choose-beat of goods. Picking one asks for its word; the
## price drops by the tier said (a higher tier = a discount, never below 1).
## Goods are heals into the bag, or story items kept as flags (seed, cart).
class_name StoryShop
extends RefCounted

const APPLE := "res://items/apple.tres"
const POTION := "res://items/potion.tres"
const BREAD := "res://story/items/bread.tres"
const CHEESE := "res://story/items/cheese.tres"

const SHOPS := {
	"tobin": {"greet": "What do you want? Show me with words!", "goods": [
		{"word": "seed", "price": 3, "flag": "has_seed", "label": "Seeds"},
		{"word": "bread", "price": 2, "item": BREAD, "label": "Bread (heals)"},
	]},
	"marla_food": {"greet": "Fresh food! Tell me what you want.", "goods": [
		{"word": "apple", "price": 2, "item": APPLE, "label": "Apple"},
		{"word": "cheese", "price": 3, "item": CHEESE, "label": "Cheese (heals)"},
		{"word": "potion", "price": 5, "item": POTION, "label": "Potion"},
	]},
	"bram_cart": {"greet": "A cart? Ask me nicely.", "goods": [
		{"word": "cart", "price": 10, "flag": "has_cart", "label": "Cart"},
	]},
	"wren_supply": {"greet": "Arrows and potions. Ask!", "goods": [
		{"word": "potion", "price": 5, "item": POTION, "label": "Potion"},
		{"word": "apple", "price": 2, "item": APPLE, "label": "Apple"},
	]},
	"hamlet_store": {"greet": "Our own little store!", "goods": [
		{"word": "potion", "price": 4, "item": POTION, "label": "Potion"},
		{"word": "bread", "price": 1, "item": BREAD, "label": "Bread"},
	]},
}


static func price(good: Dictionary, tier: int) -> int:
	return maxi(1, int(good.price) - maxi(tier, 0))


## The beats that run a shop visit (StoryConversation prepends them).
static func beats(shop_id: String) -> Array:
	var shop: Dictionary = SHOPS.get(shop_id, {})
	var opts: Array = []
	for good in shop.get("goods", []):
		var cond: Variant = {"not": str(good.flag)} if good.has("flag") else {}
		var opt := {"label": "%s - %d" % [good.label, int(good.price)], "icon": str(good.word),
			"word": str(good.word), "then": [{"buy": shop_id, "good": str(good.word)}]}
		if good.has("flag"):
			opt["if"] = cond
		opts.append(opt)
	opts.append({"label": "Bye", "icon": "bye", "then": [{"say": "Come back soon!"}]})
	return [{"choose": opts, "say": str(shop.get("greet", "What do you want?"))}]


static func find(shop_id: String, word: String) -> Dictionary:
	for good in SHOPS.get(shop_id, {}).get("goods", []):
		if str(good.word) == word:
			return good
	return {}


## Pays and gives; returns the line to say.
static func buy(shop_id: String, word: String, tier: int) -> Dictionary:
	var good := find(shop_id, word)
	if good.is_empty():
		return {"ok": false, "say": "We don't have that."}
	var cost := price(good, tier)
	if PlayerManager.bonfire_points < cost:
		return {"ok": false, "say": "That is %d coins. You have %d." % [cost, PlayerManager.bonfire_points]}
	PlayerManager.bonfire_points -= cost
	if good.has("flag"):
		StoryState.flags[str(good.flag)] = true
	elif good.has("item"):
		PlayerManager.INVENTORY_DATA.add_item(load(str(good.item)))
	var saved := int(good.price) - cost
	return {"ok": true, "say": "Here you are! %d coins.%s" % [cost, (" (You saved %d!)" % saved) if saved > 0 else ""]}
