class_name WeaponData
extends Resource
## One weapon the hero can hold: how it looks, what it costs at the Smith and
## how it fights. Add a weapon = one .tres in items/weapons/ (listed in
## WeaponCatalog.IDS) + one 16x32 sprite (blade/head up, grip low).

## CAST (ranged) is last so the ints stored in existing .tres files keep their meaning.
enum Style { SLASH, THRUST, CHOP, CAST }

@export var id: String = ""
@export var display_name: String = ""
@export var price: int = 0
## Added to every hit (on top of the Smith's "Hit harder" ranks).
@export var damage_bonus: int = 0
## Extra distance (px) from the body to the centre of the hit circle.
@export var reach_bonus: float = 0.0
@export var hit_radius: float = 20.0
## Seconds per swing; the body's attack frames are sped up or slowed to match.
@export var swing_time: float = 0.3
@export var style: Style = Style.SLASH
## CAST only: the bolt's speed (px/s) and how far it flies (px).
@export var projectile_speed: float = 0.0
@export var projectile_range: float = 0.0
## Tint of the white swoosh arc (alpha 0 hides it).
@export var trail_color: Color = Color(1, 1, 1, 1)
@export var sparkles: bool = false
@export var texture: Texture2D
## The pixel in `texture` the hand holds.
@export var grip: Vector2 = Vector2(7.5, 24)
## Words that pick it at the Smith ("axe", "big axe").
@export var phrases: PackedStringArray = []
## The Smith's offer, formatted with the price ("%d coins. Deal?").
@export var offer_line: String = ""
@export var done_line: String = ""
