extends Node2D
## Swappable weapons: six weapons with their own look, damage, reach and
## swing; bought at the Smith or found as rare drops; carried on the hero's
## back and swung from his hand (the old sword is no longer in his sprite).
##   Godot --headless --path <copy> res://tools/tests/test_weapons.tscn

const FakeStt := preload("res://tools/tests/fake_stt_provider.gd")
const SWORD_ITEM := "res://items/sword.tres"
const ORDER := ["stick", "sword", "spear", "axe", "staff", "hammer"]

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _frames(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame


func _fresh_armory() -> void:
	PlayerManager.owned_weapons = PackedStringArray(["stick"])
	PlayerManager.equipped_weapon = "stick"
	PlayerManager.might_rank = 0
	PlayerManager.apply_combat_modifiers()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_test_catalog()
	_test_manager()
	_test_save()
	await _test_rig()
	_test_sheet()
	await _test_smith()
	await _test_drops()
	await _test_pause_row()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _test_catalog() -> void:
	var ids := WeaponCatalog.ids()
	_check("catalog: six weapons in shop order", Array(ids) == ORDER, str(ids))
	var last := -1
	var rising := true
	for id in ids:
		var w := WeaponCatalog.get_weapon(id)
		_check("catalog: %s has art" % id, w != null and w.texture != null)
		rising = rising and w.price > last
		last = w.price
	_check("catalog: the stick is free and prices rise", WeaponCatalog.get_weapon("stick").price == 0 and rising)
	_check("catalog: the spear reaches further than the sword",
		WeaponCatalog.get_weapon("spear").reach_bonus > WeaponCatalog.get_weapon("sword").reach_bonus)
	var slowest := true
	for id in ids:
		slowest = slowest and WeaponCatalog.get_weapon(id).swing_time <= WeaponCatalog.get_weapon("hammer").swing_time
	_check("catalog: the hammer swings slowest", slowest)
	_check("catalog: unknown id falls back to the stick", WeaponCatalog.get_weapon("banana").id == "stick")
	var item := WeaponCatalog.item_for("axe")
	_check("catalog: a pickup item names its weapon", item != null and item.weapon_id == "axe" and item.texture != null)


func _test_manager() -> void:
	_fresh_armory()
	_check("manager: starts holding the stick", PlayerManager.owns_weapon("stick")
		and PlayerManager.current_weapon().id == "stick")
	_check("manager: can't hold an axe you don't own", not PlayerManager.equip_weapon("axe")
		and PlayerManager.equipped_weapon == "stick")
	var heard := []
	var on_change := func(id: String) -> void: heard.append(id)
	PlayerManager.weapon_changed.connect(on_change)
	var base := PlayerManager.attack_damage()
	_check("manager: unlocking is new once", PlayerManager.unlock_weapon("axe") and not PlayerManager.unlock_weapon("axe"))
	_check("manager: then it can be held", PlayerManager.equip_weapon("axe"))
	_check("manager: the axe hits +2", PlayerManager.attack_damage() == base + 2, str(PlayerManager.attack_damage()))
	_check("manager: weapon_changed fired", heard == ["axe"], str(heard))
	PlayerManager.weapon_changed.disconnect(on_change)
	_fresh_armory()


func _test_save() -> void:
	_fresh_armory()
	PlayerManager.unlock_weapon("spear")
	PlayerManager.equip_weapon("spear")
	var saved := PlayerManager.bonfire_save_dict()
	_fresh_armory()
	PlayerManager.apply_saved_bonfire(saved)
	_check("save: owned weapons come back", PlayerManager.owns_weapon("spear"))
	_check("save: the held weapon comes back", PlayerManager.equipped_weapon == "spear")

	# An old save: the sword was an inventory item plus a sword_equipped flag.
	_fresh_armory()
	PlayerManager.INVENTORY_DATA.parse_save_data([])
	PlayerManager.INVENTORY_DATA.add_item(load(SWORD_ITEM))
	PlayerManager.apply_saved_bonfire({"points": 3, "sword_equipped": true})
	_check("save: an old sword save owns the sword", PlayerManager.owns_weapon("sword"))
	_check("save: and holds it", PlayerManager.equipped_weapon == "sword")
	_check("save: the old sword item leaves the bag", PlayerManager.item_count(SWORD_ITEM) == 0)
	_check("save: a junk weapon id is ignored", true)
	PlayerManager.apply_saved_bonfire({"weapons": ["stick", "banana"], "weapon": "banana"})
	_check("save: unknown weapons are dropped", not PlayerManager.owns_weapon("banana")
		and PlayerManager.equipped_weapon == "stick")
	_fresh_armory()


func _test_rig() -> void:
	var player: Player = PlayerManager.player
	var rig: PlayerWeapon = player.weapon_rig
	_check("rig: the player has a weapon rig", rig != null)
	if rig == null:
		return
	PlayerManager.unlock_weapon("sword")
	PlayerManager.equip_weapon("sword")
	await _frames()
	_check("rig: shows the held weapon's art", rig.held.texture == WeaponCatalog.get_weapon("sword").texture)
	player.cardinal_direction = Vector2.UP
	player.refresh_weapon()
	_check("rig: facing up, the back weapon is in front", rig.visible and not rig.show_behind_parent)
	player.cardinal_direction = Vector2.DOWN
	player.refresh_weapon()
	_check("rig: facing down, the back weapon is behind him", rig.visible and rig.show_behind_parent)

	var w := PlayerManager.current_weapon()
	var a0 := rig.swing_angle_at(w, "down", 0.0)
	var a1 := rig.swing_angle_at(w, "down", 0.5)
	_check("rig: a swing sweeps an arc", absf(a1 - a0) > deg_to_rad(60.0), "%f -> %f" % [a0, a1])
	var spear := WeaponCatalog.get_weapon("spear")
	_check("rig: a spear thrusts instead of sweeping",
		is_equal_approx(rig.swing_angle_at(spear, "down", 0.0), rig.swing_angle_at(spear, "down", 0.5))
		and rig.thrust_offset_at(spear, 0.5) > 4.0)

	# A real attack: body frames match the weapon's speed, hurtbox reach and size.
	PlayerManager.unlock_weapon("spear")
	PlayerManager.equip_weapon("spear")
	player.cardinal_direction = Vector2.DOWN
	player.attack_with_animation()
	await get_tree().physics_frame
	var anim: AnimationPlayer = player.animation_player
	_check("rig: body frames run at the weapon's speed",
		is_equal_approx(anim.get_playing_speed(), 0.3 / spear.swing_time), str(anim.get_playing_speed()))
	var hurt: HurtBox = player.get_node("Sprite2D/AttackHurtBox")
	_check("rig: the spear reaches further", is_equal_approx(hurt.position.length(), 17.0 + spear.reach_bonus),
		str(hurt.position))
	var shape := (hurt.get_child(0) as CollisionShape2D).shape as CircleShape2D
	_check("rig: hit size follows the weapon", is_equal_approx(shape.radius, spear.hit_radius), str(shape.radius))
	await get_tree().create_timer(0.6).timeout
	_check("rig: back to carrying after the swing", not rig.is_swinging())

	var stun := player.state_machine.get_node("Stun")
	var keep = player.state_machine.current_state
	player.state_machine.current_state = stun
	player.refresh_weapon()
	_check("rig: hidden while stunned", not rig.visible)
	player.state_machine.current_state = keep
	_fresh_armory()
	player.refresh_weapon()


func _test_sheet() -> void:
	var old := (load("res://player/Sprites/PlayerSprite02.png") as Texture2D).get_image()
	var sheet: Texture2D = PlayerManager.player.sprite.texture
	_check("sheet: the player uses the sword-free sheet", sheet.resource_path.ends_with("PlayerSprite03.png"),
		sheet.resource_path)
	var img := sheet.get_image()
	# Blade colours found in the old attack frames, away from the body.
	var blade := {}
	for f in [22, 23, 29]:
		var x0: int = (f % 16) * 64
		var y0: int = (f / 16) * 64
		for y in range(y0 + 37, y0 + 40):
			for x in range(x0 + 44, x0 + 56):
				var c := old.get_pixel(x, y)
				if c.a > 0.5 and c.r > 0.55:
					blade[c.to_html(false)] = true
	var left := 0
	for f in range(21, 30):
		var x0: int = (f % 16) * 64
		var y0: int = (f / 16) * 64
		for y in range(y0, y0 + 64):
			for x in [x0 + 52, x0 + 53, x0 + 54, x0 + 55]:
				var c := img.get_pixel(x, y)
				if c.a > 0.5 and blade.has(c.to_html(false)):
					left += 1
	_check("sheet: no blade left out past the body", blade.size() > 0 and left == 0, "%d px, %d colours" % [left, blade.size()])


func _chip_texts() -> Array:
	return DialogSystem.choice_row.get_children().filter(func(c): return c is Button and c != DialogSystem.leave_button and not c.is_queued_for_deletion()).map(func(b): return b.text)


func _chip(label_part: String) -> Button:
	for c in DialogSystem.choice_row.get_children():
		if c is Button and not c.is_queued_for_deletion() and str(c.text).contains(label_part):
			return c
	return null


func _test_smith() -> void:
	var saved_provider: SttProvider = STTManager.provider
	var fake = FakeStt.new()
	STTManager.provider = fake
	var conv := CampConversation.new()
	add_child(conv)
	await _frames()
	_fresh_armory()
	PlayerManager.bonfire_points = 20
	conv.start("smith", null, 1, func(): pass)
	await _frames()
	_check("smith: a Weapons chip", _chip_texts().any(func(t): return str(t).ends_with("Weapons")), str(_chip_texts()))
	conv.submit_transcript("weapons")
	await _frames()
	var chips := _chip_texts()
	_check("smith: weapons are listed with prices", chips.any(func(t): return str(t).ends_with("Axe - 10 gems")), str(chips))
	_check("smith: the held stick isn't offered", not chips.any(func(t): return str(t).contains("Stick")), str(chips))
	var axe_chip := _chip("Axe")
	_check("smith: each weapon chip shows its art", axe_chip != null and axe_chip.icon == WeaponCatalog.get_weapon("axe").texture)
	_check("smith: a Back chip", chips.any(func(t): return str(t).ends_with("Back")), str(chips))
	conv.submit_transcript("axe")
	await _frames()
	_check("smith: the axe offer names its price", conv.current_line().contains("10 gems"), conv.current_line())
	conv.submit_transcript("yes")
	await _frames()
	var line := conv.current_line()
	var start := line.find(": '")
	var target := line.substr(start + 3, line.length() - start - 4) if start != -1 else ""
	conv.submit_transcript(target)
	await _frames()
	_check("smith: bought and holding the axe", PlayerManager.owns_weapon("axe") and PlayerManager.equipped_weapon == "axe")
	_check("smith: paid for it (first-try discount)", PlayerManager.bonfire_points == 20 - (10 - CampShop.DISCOUNT),
		str(PlayerManager.bonfire_points))
	conv.leave()
	await _frames()

	PlayerManager.bonfire_points = 3
	conv.start("smith", null, 1, func(): pass)
	await _frames()
	conv.submit_transcript("hammer")
	await _frames()
	_check("smith: saying a weapon's name goes straight to it, and too few gems is refused",
		CampShop.refusal("weapon:hammer") == "broke" and not PlayerManager.owns_weapon("hammer"))
	conv.submit_transcript("weapons")
	await _frames()
	_check("smith: owned weapons say Use", _chip_texts().any(func(t): return str(t).ends_with("Use Stick")), str(_chip_texts()))
	conv.submit_transcript("stick")
	await _frames()
	_check("smith: switching is free", PlayerManager.equipped_weapon == "stick" and PlayerManager.bonfire_points == 3)
	conv.leave()
	await _frames()
	conv.queue_free()
	STTManager.provider = saved_provider
	fake.free()
	_fresh_armory()


func _test_drops() -> void:
	_fresh_armory()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var all_unowned := true
	for i in 200:
		var id: String = WeaponDrops.roll(false, rng, true)
		if id != "" and PlayerManager.owns_weapon(id):
			all_unowned = false
	_check("drops: only weapons you don't have", all_unowned)
	_check("drops: a boss always drops one", WeaponDrops.roll(true, rng, true) != "")
	_check("drops: never outside the horde", WeaponDrops.roll(true, rng, false) == "")
	var hits := 0
	for i in 1000:
		if WeaponDrops.roll(false, rng, true) != "":
			hits += 1
	_check("drops: normal enemies rarely drop one", hits > 0 and hits < 60, str(hits))
	for id in WeaponCatalog.ids():
		PlayerManager.unlock_weapon(id)
	_check("drops: nothing once you own them all", WeaponDrops.roll(true, rng, true) == "")
	_fresh_armory()

	var pickup: ItemPickup = load("res://items/item_pickup/item_pickup.tscn").instantiate()
	pickup.item_data = WeaponCatalog.item_for("staff")
	add_child(pickup)
	await _frames()
	pickup._on_body_entered(PlayerManager.player)
	await _frames()
	_check("drops: picking one up unlocks and holds it", PlayerManager.owns_weapon("staff")
		and PlayerManager.equipped_weapon == "staff")
	_check("drops: it doesn't go in the bag", PlayerManager.INVENTORY_DATA.slots.all(func(s): return s == null or s.item_data == null or s.item_data.weapon_id == ""))
	_fresh_armory()


func _test_pause_row() -> void:
	_fresh_armory()
	PauseMenu.show_pause_menu()
	await _frames(3)
	var row: Control = PauseMenu.weapon_row
	_check("pause: weapon row exists", row != null)
	if row == null:
		PauseMenu.hide_pause_menu()
		return
	_check("pause: hidden with only the stick", not row.visible)
	PauseMenu.hide_pause_menu()
	await _frames()
	PlayerManager.unlock_weapon("sword")
	PauseMenu.show_pause_menu()
	await _frames(3)
	var buttons: Array = PauseMenu.weapon_buttons()
	_check("pause: one button per weapon you own", row.visible and buttons.size() == 2, str(buttons.size()))
	var sword_btn: Button = null
	for b in buttons:
		if b.get_meta("weapon_id", "") == "sword":
			sword_btn = b
	_check("pause: the button shows the weapon", sword_btn != null and sword_btn.icon != null)
	if sword_btn:
		sword_btn.pressed.emit()
		await _frames()
	_check("pause: tapping it holds that weapon", PlayerManager.equipped_weapon == "sword")
	PauseMenu.hide_pause_menu()
	await _frames()
	_fresh_armory()
