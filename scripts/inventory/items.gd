class_name Items
extends RefCounted
## Every item and weapon in the game, as data.

# type: gun/bow fire projectiles or rays, melee swings, magic spends mana
const WEAPONS := {
	"pistol": {"name": "Service Pistol", "type": "gun", "dmg": 22, "delay": 0.28, "mag": 9, "reload": 1.33, "ammo": "ammo_pistol", "spread": 0.020},
	"revolver": {"name": "Long Revolver", "type": "gun", "dmg": 46, "delay": 0.55, "mag": 6, "reload": 1.7, "ammo": "ammo_pistol", "spread": 0.012},
	"smg": {"name": "Courier SMG", "type": "gun", "dmg": 14, "delay": 0.09, "mag": 30, "reload": 1.6, "ammo": "ammo_pistol", "spread": 0.042, "auto": true},
	"assault_rifle": {"name": "Gannet Rifle", "type": "gun", "dmg": 27, "delay": 0.12, "mag": 30, "reload": 2.0, "ammo": "ammo_rifle", "spread": 0.022, "auto": true},
	"hunting_rifle": {"name": "Hunting Rifle", "type": "gun", "dmg": 90, "delay": 1.0, "mag": 5, "reload": 2.2, "ammo": "ammo_rifle", "spread": 0.005},
	"sniper": {"name": "Ridge Longshot", "type": "gun", "dmg": 170, "delay": 1.5, "mag": 4, "reload": 2.6, "ammo": "ammo_rifle", "spread": 0.001, "zoom": 22.0},
	"pump_shotgun": {"name": "Pump Shotgun", "type": "gun", "dmg": 15, "delay": 0.85, "mag": 6, "reload": 2.3, "ammo": "ammo_shell", "spread": 0.075, "pellets": 8, "range": 34},
	"double_barrel": {"name": "Double Barrel", "type": "gun", "dmg": 17, "delay": 0.3, "mag": 2, "reload": 1.7, "ammo": "ammo_shell", "spread": 0.095, "pellets": 10, "range": 28},
	"nail_gun": {"name": "Nail Gun", "type": "gun", "dmg": 17, "delay": 0.14, "mag": 40, "reload": 1.8, "ammo": "ammo_nail", "spread": 0.03, "auto": true, "proj": "nail", "speed": 42},
	"flare_gun": {"name": "Flare Pistol", "type": "gun", "dmg": 40, "delay": 0.8, "mag": 1, "reload": 1.3, "ammo": "ammo_flare", "spread": 0.01, "proj": "flare", "speed": 26, "blast": 2.6, "burn": 4.0},
	"crossbow": {"name": "Crossbow", "type": "gun", "dmg": 110, "delay": 0.4, "mag": 1, "reload": 1.3, "ammo": "ammo_arrow", "spread": 0.004, "proj": "arrow", "speed": 48, "quiet": true},
	"hunting_bow": {"name": "Hunting Bow", "type": "bow", "dmg": 58, "delay": 0.25, "mag": 1, "reload": 0.55, "ammo": "ammo_arrow", "spread": 0.012, "proj": "arrow", "speed": 36, "quiet": true},
	"hatchet": {"name": "Hatchet", "type": "melee", "dmg": 32, "delay": 0.55, "reach": 1.9, "chop": 1},
	"combat_knife": {"name": "Combat Knife", "type": "melee", "dmg": 22, "delay": 0.27, "reach": 1.6, "crit": 0.3},
	"machete": {"name": "Machete", "type": "melee", "dmg": 36, "delay": 0.45, "reach": 2.0, "chop": 1},
	"crowbar": {"name": "Crowbar", "type": "melee", "dmg": 34, "delay": 0.55, "reach": 2.0, "mine": 1},
	"baseball_bat": {"name": "Baseball Bat", "type": "melee", "dmg": 30, "delay": 0.55, "reach": 2.1, "knock": 4.0},
	"nailed_bat": {"name": "Nailed Bat", "type": "melee", "dmg": 46, "delay": 0.6, "reach": 2.1, "knock": 3.0},
	"fire_axe": {"name": "Fire Axe", "type": "melee", "dmg": 66, "delay": 0.85, "reach": 2.2, "chop": 2, "cleave": true},
	"sledgehammer": {"name": "Sledgehammer", "type": "melee", "dmg": 92, "delay": 1.15, "reach": 2.2, "knock": 6.0, "mine": 2, "cleave": true},
	"spear": {"name": "Iron Spear", "type": "melee", "dmg": 42, "delay": 0.65, "reach": 3.0},
	"katana": {"name": "Katana", "type": "melee", "dmg": 62, "delay": 0.38, "reach": 2.3, "cleave": true, "crit": 0.2},
	"pickaxe": {"name": "Pickaxe", "type": "melee", "dmg": 40, "delay": 0.75, "reach": 2.0, "mine": 3},
	"sunblade": {"name": "Sunblade", "type": "melee", "dmg": 85, "delay": 0.45, "reach": 2.5, "cleave": true, "wave": true, "holy": true},
	"ember_staff": {"name": "Ember Staff", "type": "magic", "dmg": 62, "delay": 0.7, "mana": 14, "spell": "fire"},
	"frost_staff": {"name": "Frost Staff", "type": "magic", "dmg": 22, "delay": 0.45, "mana": 9, "spell": "frost"},
	"storm_staff": {"name": "Storm Staff", "type": "magic", "dmg": 55, "delay": 0.75, "mana": 17, "spell": "storm"},
	"void_tome": {"name": "Void Tome", "type": "magic", "dmg": 30, "delay": 1.6, "mana": 34, "spell": "void"},
}

const OTHER := {
	"log": ["Log", 32, "Chopped from trees."], "plank": ["Plank", 64, "Sawn wood."], "stick": ["Stick", 64, "A straight haft."],
	"stone": ["Stone", 64, "Broken from boulders."], "iron_ore": ["Iron Ore", 64, "Mine boulders with a pickaxe or crowbar."],
	"iron": ["Iron Bar", 64, "For blades and barrels."], "scrap": ["Scrap", 99, "Salvage. Traders take it as money."],
	"cloth": ["Cloth", 64, "Clean fabric."], "rags": ["Rags", 64, "Torn from the dead."], "leather": ["Leather", 64, "From deer and boar."],
	"bone": ["Bone", 64, "Grind it into powder."], "fang": ["Fang", 64, "A wolf's tooth."], "chitin": ["Chitin", 64, "Spider plate."],
	"gunpowder": ["Gunpowder", 64, "Handle with care."], "herb": ["Herb", 64, "Picked from bushes."], "crystal": ["Crystal", 64, "Hums faintly."],
	"ember_core": ["Ember Core", 16, "Warm to the touch. Heart of a staff."], "frost_core": ["Frost Core", 16, "Never thaws."],
	"storm_core": ["Storm Core", 16, "Crackles in your palm."], "void_core": ["Void Core", 16, "It whispers."],
	"sun_shard": ["Sun Shard", 16, "Light from before."], "string": ["Cord", 64, "Twisted fibre."], "feather": ["Feather", 64, "For fletching."],
	"ammo_pistol": ["Pistol Rounds", 120, "Pistol, revolver and SMG."], "ammo_rifle": ["Rifle Rounds", 120, "Rifles."],
	"ammo_shell": ["Shells", 60, "Shotguns."], "ammo_arrow": ["Arrows", 60, "Bow and crossbow."],
	"ammo_nail": ["Nails", 200, "Nail gun and crafting."], "ammo_flare": ["Flares", 20, "Flare pistol."],
	"keycard": ["Gannet Keycard", 1, "Opens the armory at Fort Gannet."], "seal": ["Warden's Seal", 1, "Proof the Iron Warden fell."],
	"radio_log": ["Relay Log", 3, "A recording from the missing team."], "diary_page": ["Ilse's Page", 3, "Torn from her notebook."],
}

const FOOD := {
	"berry": ["Berries", 64, {"hunger": 8, "thirst": 5}], "meat_raw": ["Raw Meat", 32, {"hunger": 12, "health": -8}],
	"meat_cooked": ["Cooked Meat", 32, {"hunger": 40, "health": 12}], "water": ["Canteen", 16, {"thirst": 45}],
	"stew": ["Hunter's Stew", 16, {"hunger": 75, "health": 35, "thirst": 15}], "herb_tea": ["Herb Tea", 16, {"thirst": 30, "health": 20}],
	"bandage": ["Bandage", 16, {"health": 35}], "medkit": ["Medkit", 8, {"health": 90}], "mana_tonic": ["Mana Tonic", 16, {"mana": 70}],
}

const ARMOR := {"leather_vest": ["Leather Vest", 0.2], "iron_vest": ["Iron Vest", 0.38]}

static var icons := {}

static func is_weapon(id: String) -> bool:
	return WEAPONS.has(id)

static func exists(id: String) -> bool:
	return WEAPONS.has(id) or OTHER.has(id) or FOOD.has(id) or ARMOR.has(id)

static func title(id: String) -> String:
	return Lang.t(_english_title(id))

static func _english_title(id: String) -> String:
	if WEAPONS.has(id):
		return WEAPONS[id]["name"]
	if OTHER.has(id):
		return OTHER[id][0]
	if FOOD.has(id):
		return FOOD[id][0]
	return ARMOR[id][0] if ARMOR.has(id) else id

static func stack_size(id: String) -> int:
	if OTHER.has(id):
		return OTHER[id][1]
	if FOOD.has(id):
		return FOOD[id][1]
	return 1

## Sprite class of a weapon: which pose columns its held sheet has.
static func pose_class(id: String) -> String:
	var t: String = WEAPONS[id]["type"]
	return "gun" if t in ["gun", "bow"] else t

static func describe(id: String) -> String:
	if WEAPONS.has(id):
		var w: Dictionary = WEAPONS[id]
		var dmg := str(w["dmg"]) + (" x%d" % w["pellets"] if w.has("pellets") else "")
		if w["type"] == "magic":
			return Lang.t("Magic. Damage %s, mana %d.") % [dmg, w["mana"]]
		if w["type"] == "melee":
			var also := Lang.t("Chops wood.") if w.has("chop") else (Lang.t("Mines stone.") if w.has("mine") else "")
			return Lang.t("Melee. Damage %s, reach %.1f m.%s") % [dmg, w["reach"], " " + also if also != "" else ""]
		return Lang.t("Damage %s. Holds %d %s.") % [dmg, w["mag"], title(w["ammo"])]
	if FOOD.has(id):
		var parts := []
		for k in FOOD[id][2]:
			parts.append("%s %+d" % [Lang.t(k.capitalize()), FOOD[id][2][k]])
		return ", ".join(parts)
	if ARMOR.has(id):
		return Lang.t("Armor. Blocks %d%% of damage.") % int(ARMOR[id][1] * 100)
	return Lang.t(OTHER[id][2]) if OTHER.has(id) else ""

static func icon(id: String) -> Texture2D:
	if not icons.has(id):
		icons[id] = load("res://assets/icons/items/%s.png" % id)
	return icons[id]
