class_name Loot
extends RefCounted
## What chests hold, by how dangerous the place is (tier 0..5).

const COMMON := [["scrap", 2, 6], ["cloth", 1, 3], ["ammo_pistol", 6, 16], ["bandage", 1, 2], ["herb", 1, 3], ["stick", 2, 5], ["rags", 1, 3], ["berry", 2, 5], ["water", 1, 2], ["ammo_nail", 6, 14]]
const BETTER := [["iron", 1, 3], ["ammo_rifle", 5, 14], ["ammo_shell", 3, 8], ["ammo_arrow", 4, 10], ["gunpowder", 2, 5], ["medkit", 1, 1], ["stew", 1, 2], ["crystal", 1, 2], ["ammo_flare", 2, 4], ["mana_tonic", 1, 2], ["string", 1, 3], ["feather", 2, 5], ["leather", 1, 3]]
const WEAPON_TIERS := [
	["combat_knife", "baseball_bat"],
	["machete", "crowbar", "nailed_bat", "hunting_bow", "spear"],
	["revolver", "pickaxe", "fire_axe", "double_barrel", "crossbow", "flare_gun"],
	["smg", "pump_shotgun", "sledgehammer", "nail_gun", "katana"],
	["assault_rifle", "sniper", "hunting_rifle"],
	["sniper", "sunblade", "void_tome"],
]

static func roll(tier: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	for i in rng.randi_range(2, 3):
		var e: Array = COMMON[rng.randi() % COMMON.size()]
		out.append([e[0], rng.randi_range(e[1], e[2])])
	for i in clampi(tier, 0, 3):
		var e: Array = BETTER[rng.randi() % BETTER.size()]
		out.append([e[0], rng.randi_range(e[1], e[2])])
	if rng.randf() < 0.22 + tier * 0.07:
		var list: Array = WEAPON_TIERS[clampi(tier, 0, 5)]
		out.append([list[rng.randi() % list.size()], 1])
	return out
