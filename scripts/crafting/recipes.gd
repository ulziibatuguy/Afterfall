class_name Recipes
extends RefCounted
## Shaped 3x3 recipes. Letters in the pattern are looked up in KEYS.

const KEYS := {
	"L": "log", "P": "plank", "K": "stick", "T": "stone", "O": "iron_ore", "I": "iron", "S": "scrap", "C": "cloth", "R": "rags",
	"E": "leather", "B": "bone", "G": "gunpowder", "H": "herb", "Y": "crystal", "X": "string", "F": "feather", "N": "ammo_nail",
	"W": "water", "M": "meat_cooked", "A": "baseball_bat", "1": "ember_core", "2": "frost_core", "3": "storm_core",
	"4": "void_core", "5": "sun_shard", "Q": "fang", "Z": "chitin",
}

# [output, count, rows...]
const LIST := [
	["plank", 4, "L"], ["stick", 4, "P", "P"], ["iron", 1, "OO"], ["iron", 1, "SS", "SS"], ["cloth", 1, "RR"],
	["string", 2, "R", "R"], ["gunpowder", 3, "B", "T"], ["gunpowder", 2, "Q", "T"],
	["ammo_pistol", 12, "I", "G"], ["ammo_rifle", 10, "I", "G", "G"], ["ammo_shell", 6, "C", "G", "I"],
	["ammo_arrow", 4, "T", "K"], ["ammo_arrow", 8, "I", "K", "F"], ["ammo_nail", 12, "I"], ["ammo_flare", 3, "G", "C"],
	["bandage", 2, "CC"], ["medkit", 1, "CHC"], ["herb_tea", 1, "H", "W"], ["mana_tonic", 1, "Y", "W"], ["stew", 1, "M", "H", "W"],
	["combat_knife", 1, "I", "K"], ["hatchet", 1, "TT", " K", " K"], ["machete", 1, "I", "I", "K"],
	["spear", 1, "  I", " K ", "K  "], ["baseball_bat", 1, "P", "P", "K"], ["nailed_bat", 1, "NAN"],
	["crowbar", 1, "II", " I", " I"], ["fire_axe", 1, "II", "IK", " K"], ["sledgehammer", 1, "III", "IKI", " K "],
	["pickaxe", 1, "III", " K ", " K "], ["katana", 1, "I", "I", "E"],
	["hunting_bow", 1, " KX", "K X", " KX"], ["crossbow", 1, "KIK", "XKX", " P "],
	["pistol", 1, "III", "  P"], ["revolver", 1, "III", " IP"], ["smg", 1, "III", "IIP", " I "],
	["assault_rifle", 1, "III", "PIP", " I "], ["hunting_rifle", 1, "III", "PPP"], ["sniper", 1, " Y ", "III", " PP"],
	["pump_shotgun", 1, "III", "III", "  P"], ["double_barrel", 1, "II ", "II ", "  P"],
	["nail_gun", 1, "III", "ISI", "  P"], ["flare_gun", 1, "II", "CP"],
	["leather_vest", 1, "E E", "EEE", "EEE"], ["iron_vest", 1, "I I", "III", "III"],
	["ember_staff", 1, "1", "K", "K"], ["frost_staff", 1, "2", "K", "K"], ["storm_staff", 1, "3", "K", "K"],
	["void_tome", 1, " E ", "E4E", " E "], ["sunblade", 1, "5", "5", "K"],
]

## Nine item ids (or "") laid out in reading order for one recipe.
static func layout(index: int) -> Array:
	var r: Array = LIST[index]
	var out := ["", "", "", "", "", "", "", "", ""]
	var rows := r.slice(2)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != " ":
				out[y * 3 + x] = KEYS[row[x]]
	return out

static func needs(index: int) -> Dictionary:
	var out := {}
	for id in layout(index):
		if id != "":
			out[id] = out.get(id, 0) + 1
	return out

static func _trim(grid: Array) -> Array:
	var x0 := 3
	var x1 := -1
	var y0 := 3
	var y1 := -1
	for i in 9:
		if grid[i] != "":
			x0 = mini(x0, i % 3)
			x1 = maxi(x1, i % 3)
			y0 = mini(y0, i / 3)
			y1 = maxi(y1, i / 3)
	var out := []
	for y in range(y0, y1 + 1):
		var row := []
		for x in range(x0, x1 + 1):
			row.append(grid[y * 3 + x])
		out.append(row)
	return out

## Index of the recipe the grid spells out (either mirroring), or -1.
static func find(grid: Array) -> int:
	var have := _trim(grid)
	if have.is_empty():
		return -1
	var mirrored := []
	for row in have:
		var m: Array = row.duplicate()
		m.reverse()
		mirrored.append(m)
	for i in LIST.size():
		var want := _trim(layout(i))
		if want == have or want == mirrored:
			return i
	return -1
