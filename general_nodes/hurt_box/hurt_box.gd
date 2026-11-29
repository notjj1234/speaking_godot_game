# hurt_box.gd

class_name HurtBox extends Area2D

@export var damage: int = 1
var was_crit: bool = false
## The hero's weapon that swung / cast this (its impact sound); "" for enemies.
var weapon_id: String = ""

# Called when the node enters the scene tree for the first time.
func _ready():
	area_entered.connect(self._area_entered)
	pass # Replace with function body.


func _area_entered(a: Area2D) -> void:
	if a is HitBox:
		a.take_damage(self)
	pass
