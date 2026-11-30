extends Node2D
## The gold coin (the currency pickup, items/gem.tres) and the Slime Ball (the
## old gem art, dropped by slimes, no use yet).

const COIN := "res://items/gem.tres"
const SLIME_BALL := "res://items/slime_ball.tres"
const SLIME := "res://enemies/slime/slime.tscn"

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _ready() -> void:
	var coin := load(COIN) as ItemData
	_check("coin: the currency is called Coin", coin != null and coin.name == "Coin", coin.name if coin else "null")
	_check("coin: drawn from coin.png", coin != null and coin.texture != null
		and coin.texture.resource_path == "res://items/Sprites/coin.png",
		coin.texture.resource_path if coin and coin.texture else "no texture")

	var ball := load(SLIME_BALL) as ItemData
	_check("slime ball: exists", ball != null and ball.name == "Slime Ball")
	_check("slime ball: wears the old gem art", ball != null and ball.texture is AtlasTexture
		and (ball.texture as AtlasTexture).region == Rect2(0, 0, 32, 32))
	_check("slime ball: has no use yet", ball != null and not ball.use())

	var slime := (load(SLIME) as PackedScene).instantiate()
	var destroy := slime.find_child("Destroy", true, false)
	var ball_drop: DropData = null
	var coin_drop: DropData = null
	if destroy:
		for d in destroy.get("drops"):
			if d and d.item and d.item.resource_path == SLIME_BALL:
				ball_drop = d
			if d and d.item and d.item.resource_path == COIN:
				coin_drop = d
	_check("slime: can drop a slime ball", ball_drop != null and ball_drop.probability > 0.0)
	_check("slime: still drops coins", coin_drop != null and coin_drop.probability >= 100.0)
	slime.free()

	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures > 0 else 0)
