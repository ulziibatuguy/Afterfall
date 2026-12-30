class_name WeaponState
extends RefCounted
## Timers and ammunition for whatever weapon is in the selected slot.

var inv: Inventory
var cooldown := 0.0
var reloading := 0.0

func _init(inventory: Inventory = null) -> void:
	inv = inventory

func id() -> String:
	var i: String = inv.held().get("id", "")
	return i if Items.is_weapon(i) else ""

func def() -> Dictionary:
	return Items.WEAPONS.get(id(), {})

func kind() -> String:
	return def().get("type", "")

func uses_ammo() -> bool:
	return def().has("mag")

func mag() -> int:
	return inv.held().get("mag", 0) if uses_ammo() else 0

func reserve() -> int:
	return inv.count(def()["ammo"]) if uses_ammo() else 0

func busy() -> bool:
	return cooldown > 0.0 or reloading > 0.0

## True on the tick a reload completes.
func tick(delta: float) -> bool:
	cooldown = maxf(0.0, cooldown - delta)
	if reloading <= 0.0:
		return false
	reloading -= delta
	if reloading > 0.0:
		return false
	reloading = 0.0
	if not uses_ammo():
		return false
	var want: int = def()["mag"] - mag()
	var take := mini(want, reserve())
	inv.held()["mag"] = mag() + take
	inv.remove(def()["ammo"], take)
	return true

## Spends one shot or swing. Magic mana is checked by the player.
func try_use() -> bool:
	if id() == "" or busy():
		return false
	if uses_ammo() and not Game.admin:
		if mag() <= 0:
			return false
		inv.held()["mag"] = mag() - 1
		inv.changed.emit()
	cooldown = def()["delay"]
	return true

func try_reload() -> bool:
	if not uses_ammo() or reloading > 0.0 or mag() >= def()["mag"] or reserve() <= 0:
		return false
	reloading = def()["reload"]
	return true

func cancel() -> void:
	reloading = 0.0
