class_name ItemData extends Resource


@export var name: String = ""
@export_multiline var description: String = ""
@export var texture: Texture2D
## Legacy: the old sword item. Using it turns it into the owned weapon.
@export var equip_id: String = ""
## A dropped weapon: picking it up unlocks this weapon (WeaponCatalog id)
## instead of taking a bag slot.
@export var weapon_id: String = ""

@export_category("Item Use Effects")
@export var effects: Array[ ItemEffect ]

func use() -> bool:
	if equip_id != "":
		PlayerManager.unlock_weapon(equip_id)
		return PlayerManager.equip_weapon(equip_id)
	if effects.size() == 0:
		return false
	
	for e in effects:
		if e:
			e.use()
	return true
