class_name Story
extends RefCounted
## The main line, side jobs, what people say and how it can end.

# Each step finishes on one event. "say" plays when it completes, "intro" when it starts.
const STEPS := [
	{"ch": "Dead Air", "text": "Listen to the radio in the cabin", "type": "interact", "arg": "radio", "mark": "radio",
		"say": [["RADIO", "...if this is still playing, the batteries outlasted me. Good."], ["WARDEN ILSE MARR", "This is Relay Station Nine. It has been eleven days since the lights went out past the ridge."], ["WARDEN ILSE MARR", "There is a second signal underneath mine. It uses my voice. I never recorded it."], ["WARDEN ILSE MARR", "Take what's in the crates. Keep your powder dry. And whatever it asks you... do not answer the other one."]]},
	{"ch": "Dead Air", "text": "Search the supply crates", "type": "crate", "n": 3},
	{"ch": "Dead Air", "text": "Test your aim on the cans", "type": "can", "n": 5, "mark": "range"},
	{"ch": "Dead Air", "text": "Chop wood: hit trees with your hatchet", "type": "collect", "arg": "log", "n": 6,
		"intro": [["YOU", "The nights are getting colder. Wood first."]]},
	{"ch": "Dead Air", "text": "Open your bag and craft a Baseball Bat", "type": "craft", "arg": "baseball_bat",
		"intro": [["YOU", "Logs into planks, planks into sticks, then something with some swing to it."]]},
	{"ch": "Dead Air", "text": "Something is moving by the road", "type": "encounter", "arg": "road_hollows",
		"intro": [["YOU", "That isn't wind."]],
		"say": [["YOU", "Ranger jackets. These were people."], ["YOU", "Harrow's Ford is up the north road. Someone there has to know something."]]},

	{"ch": "Harrow's Ford", "text": "Follow the road north to Harrow's Ford", "type": "reach", "arg": "village", "mark": "village"},
	{"ch": "Harrow's Ford", "text": "Talk to Bram at the market stall", "type": "talk", "arg": "bram", "mark": "bram",
		"say": [["BRAM", "Stop there. ...Relay Nine? Then you've heard her."], ["BRAM", "Ilse Marr. Ran the relay line. She went quiet nine days ago. Her voice didn't."], ["BRAM", "Since then the Hollow come out of the trees at dusk. We lost Tam on Sunday."], ["BRAM", "Sena is stitching people up with bedsheets. Help her, and I'll believe you're not one of them."]]},
	{"ch": "Harrow's Ford", "text": "Talk to Sena, the medic", "type": "talk", "arg": "sena", "mark": "sena",
		"say": [["SENA", "Bram sent you? Good. I need hands, not opinions."], ["SENA", "There's fever in three beds. Bring me six sprigs of herb. Look in the bushes."]]},
	{"ch": "Harrow's Ford", "text": "Gather herbs from bushes", "type": "collect", "arg": "herb", "n": 6},
	{"ch": "Harrow's Ford", "text": "Bring the herbs to Sena", "type": "talk", "arg": "sena", "mark": "sena", "take": {"herb": 6},
		"give": [["medkit", 2], ["bandage", 4]],
		"say": [["SENA", "That'll hold the fever. Here, and don't bleed on my floor."], ["SENA", "One more thing. Nobody has dared hunt since the dusk walkers started. There are deer and boar out there."]]},
	{"ch": "Harrow's Ford", "text": "Hunt for the village", "type": "collect", "arg": "meat_raw", "n": 5},
	{"ch": "Harrow's Ford", "text": "Bring the meat to Bram", "type": "talk", "arg": "bram", "mark": "bram", "take": {"meat_raw": 5},
		"give": [["hunting_rifle", 1], ["ammo_rifle", 25], ["meat_cooked", 3]],
		"say": [["BRAM", "First full pot in a week."], ["BRAM", "This was my brother's rifle. He'd want it pointed at the right things."], ["BRAM", "Light's going. When they come, stand on the road."]]},
	{"ch": "Harrow's Ford", "text": "Defend Harrow's Ford", "type": "waves", "arg": ["wave1", "wave2", "wave3"], "n": 3, "mark": "village",
		"say": [["SENA", "They broke. They actually broke."], ["SENA", "Come and see me. The big one had something lodged in its ribs."]]},
	{"ch": "Harrow's Ford", "text": "Talk to Sena", "type": "talk", "arg": "sena", "mark": "sena",
		"give": [["ember_staff", 1], ["mana_tonic", 2]],
		"say": [["SENA", "A staff head, warm as bread. I strapped it to a broom handle."], ["SENA", "I don't believe in magic. Point it at something you dislike and tell me I'm wrong."]]},

	{"ch": "The Missing Team", "text": "Talk to Bram", "type": "talk", "arg": "bram", "mark": "bram",
		"say": [["BRAM", "Ilse sent three rangers after that second signal. Okafor, Lind and Petra."], ["BRAM", "None came home. Each carried a log recorder."], ["BRAM", "A truck west of the road, a lookout tower to the east, a hunting camp south-east. Bring me the logs."]]},
	{"ch": "The Missing Team", "text": "Recover the relay logs", "type": "record", "n": 3},
	{"ch": "The Missing Team", "text": "Report to Bram", "type": "talk", "arg": "bram", "mark": "bram",
		"say": [["BRAM", "It's under Calder. To hear it properly we need the long antenna back up."], ["BRAM", "Ten logs, four iron bars, three cloth. Iron comes from scrap, or from boulders if you've a pick."]]},
	{"ch": "The Missing Team", "text": "Repair the village antenna", "type": "interact", "arg": "antenna", "mark": "antenna", "need": {"log": 10, "iron": 4, "cloth": 3},
		"say": [["RADIO", "...nine... Relay Nine... is that you?"], ["ILSE'S VOICE", "Come down. It's warm here. Bram is here. Sena is here."], ["BRAM", "I am standing right next to you. I have never been less 'here' in my life."], ["BRAM", "Raiders hold Calder. Their captain, Rook, wears a Gannet keycard on a chain. We need that card."]]},

	{"ch": "Calder", "text": "Go north to the ruined city of Calder", "type": "reach", "arg": "city", "mark": "city"},
	{"ch": "Calder", "text": "Break the raider outpost", "type": "encounter", "arg": "raider_outpost", "mark": "enc:raider_outpost"},
	{"ch": "Calder", "text": "Clear the raider camp", "type": "encounter", "arg": "raider_camp", "mark": "enc:raider_camp",
		"say": [["RAIDER", "Captain! It's the one from the radio!"]]},
	{"ch": "Calder", "text": "Defeat Rook", "type": "surrender", "arg": "rook", "mark": "enc:rook"},
	{"ch": "Calder", "text": "Decide what to do with Rook", "type": "talk", "arg": "rook", "mark": "enc:rook"},
	{"ch": "Calder", "text": "Return to Bram", "type": "talk", "arg": "bram", "mark": "bram"},

	{"ch": "Fort Gannet", "text": "Travel west to Fort Gannet", "type": "reach", "arg": "fort", "mark": "fort"},
	{"ch": "Fort Gannet", "text": "Secure the fort yard", "type": "encounter", "arg": "fort_yard", "mark": "enc:fort_yard"},
	{"ch": "Fort Gannet", "text": "Restart the generators", "type": "generator", "n": 3, "mark": "fort"},
	{"ch": "Fort Gannet", "text": "Open the armory", "type": "interact", "arg": "armory", "mark": "armory",
		"give": [["assault_rifle", 1], ["ammo_rifle", 90], ["ammo_shell", 24], ["medkit", 2]],
		"say": [["GANNET SYSTEM", "ARMORY OPEN. WARDEN PROTOCOL ACTIVE."], ["YOU", "That didn't sound friendly."]]},
	{"ch": "Fort Gannet", "text": "Destroy the Iron Warden", "type": "boss", "arg": "warden", "mark": "enc:warden"},
	{"ch": "Fort Gannet", "text": "Play Ilse's last record in the armory", "type": "interact", "arg": "record", "mark": "armory",
		"say": [["ILSE (RECORD)", "I built the relays so nobody out there would be alone. That's all I wanted."], ["ILSE (RECORD)", "Something learned it from me. How to call people home. Only it calls them down."], ["ILSE (RECORD)", "There are ten floors under the old gate, far south of the camp. I'm going to switch it off from inside."], ["ILSE (RECORD)", "If my voice tells you to come down gladly... that isn't me."]]},

	{"ch": "The Undercroft", "text": "Talk to Sena before you go down", "type": "talk", "arg": "sena", "mark": "sena",
		"give": [["stew", 3], ["medkit", 3], ["mana_tonic", 3], ["ammo_pistol", 60]],
		"say": [["SENA", "Ten floors. You're not going down there on berries."], ["SENA", "Come back. That is a medical instruction."]]},
	{"ch": "The Undercroft", "text": "Find the Undercroft gate, far south", "type": "reach", "arg": "gate", "mark": "gate"},
	{"ch": "The Undercroft", "text": "Descend to floor 4", "type": "layer", "n": 4, "mark": "gate"},
	{"ch": "The Undercroft", "text": "Floor 5: kill the Broodmother", "type": "boss", "arg": "broodmother", "mark": "gate"},
	{"ch": "The Undercroft", "text": "Descend to floor 8", "type": "layer", "n": 8, "mark": "gate"},
	{"ch": "The Choir", "text": "Reach floor 10", "type": "layer", "n": 10, "mark": "gate"},
	{"ch": "The Choir", "text": "Silence the Choir", "type": "boss", "arg": "choir", "mark": "gate"},
	{"ch": "The Choir", "text": "Choose how it ends", "type": "ending", "mark": "gate"},
	{"ch": "Afterward", "text": "The road is yours. Explore, hunt, finish side jobs.", "type": "free"},
]

const RECORDS := {
	"log_truck": [["OKAFOR (LOG)", "Day three. The signal moves when we move. Lind says that's impossible. I say it's polite."], ["OKAFOR (LOG)", "It asked after my daughter. I haven't got a daughter. Not any more."]],
	"log_tower": [["LIND (LOG)", "Triangulated it. The source is under Calder, or past it, under everything."], ["LIND (LOG)", "It isn't broadcasting. It's replying."]],
	"log_hunters": [["PETRA (LOG)", "If you're hearing this: don't say your name to it. It keeps them."], ["PETRA (LOG)", "Ilse, I'm sorry. I answered."]],
	"page_shrine": [["ILSE'S PAGE", "Said goodnight to the whole valley again. Forty replies. I like this job more than I let on."]],
	"page_grave": [["ILSE'S PAGE", "Buried the signalman who trained me. He told me a relay only repeats. Choose what you give it."]],
	"page_deep": [["ILSE'S PAGE", "Floor seven. If I can't switch it off, someone should give it one true sentence: nobody has to come down."]],
}

const LAYER_TALK := {
	2: [["BRAM (RADIO)", "Still hearing you. Barely. Don't stop for anything that knows your name."]],
	4: [["ILSE'S VOICE", "You've come so far. Sit down a moment. Everyone sits down."]],
	6: [["SENA (RADIO)", "Your signal's gone strange. If you're hurt, say so. Say it to me, not to it."]],
	7: [["ILSE'S VOICE", "I left something on this floor. You should not read it."]],
	9: [["ILSE'S VOICE", "Please."], ["ILSE'S VOICE", "I am so tired of repeating her."]],
}

const ENDINGS := {
	"silence": ["SILENCE", "You pull the core. The voices stop mid-word. Above, every radio hisses nothing at all, and for the first time in weeks nobody in Harrow's Ford wakes up answering one. Ilse's voice goes with the rest. You keep one log, and never play it."],
	"answer": ["ANSWER", "You give it your name. It says it back perfectly. The Hollow stop at the tree line and wait, politely, to be told what to do. Harrow's Ford is safe. You don't sleep much now. You are very rarely alone."],
	"relay": ["THE TRUE RELAY", "It can only repeat what it is given. So you give it Ilse's own words, the real ones: nobody has to come down. The Choir sings them on every band until the Hollow lie down to rest. By spring the relays carry weather, recipes and, once, a wedding."],
}

const SIDE := {
	"wolves": {"npc": "bram", "title": "Wolves at the door", "after": 13, "kill": "wolf", "n": 6, "give": [["crossbow", 1], ["ammo_arrow", 30]],
		"offer": "Wolves took two goats last night. Six fewer would help. There's a crossbow in it for you.", "done": "Quiet night for once. The crossbow's yours."},
	"storm": {"npc": "sena", "title": "Golem hearts", "after": 15, "items": {"storm_core": 2}, "give": [["storm_staff", 1]],
		"offer": "The stone walkers west of here carry storm cores. Bring me two and I'll make you something loud.", "done": "Hold it away from me. Further. There."},
	"frost": {"npc": "sena", "title": "Cold as the grave", "after": 18, "items": {"frost_core": 2}, "give": [["frost_staff", 1]],
		"offer": "Some of the night things leave frost cores. Two of those and I can build a cold staff. I could also use the ice for fevers.", "done": "One for the staff. I'm keeping the chill off the other."},
}

const TRADES := {
	"bram": [["scrap", 4, "ammo_pistol", 14], ["scrap", 6, "ammo_rifle", 10], ["scrap", 5, "ammo_shell", 6], ["scrap", 3, "ammo_arrow", 8], ["scrap", 3, "ammo_nail", 20], ["scrap", 5, "ammo_flare", 3], ["scrap", 18, "revolver", 1], ["scrap", 30, "pump_shotgun", 1], ["scrap", 40, "katana", 1], ["scrap", 45, "smg", 1]],
	"sena": [["herb", 3, "bandage", 2], ["scrap", 10, "medkit", 1], ["crystal", 2, "mana_tonic", 2], ["scrap", 4, "water", 3], ["meat_raw", 2, "stew", 1]],
}

const CHAT := {"bram": "Trade's open. Scrap is as good as money.", "sena": "Still in one piece? Keep it that way.", "rook": "..."}

var index := 0
var count := 0
var flags := {"records": [], "opened": [], "cleared": [], "gens": [], "crates": []}
var side := {}  # id -> {"n": kills, "done": bool}

func step() -> Dictionary:
	return STEPS[mini(index, STEPS.size() - 1)]

func finished() -> bool:
	return step()["type"] == "free"

## Encounter ids the current step wants alive when someone is near.
func encounters() -> Array:
	var s := step()
	match s["type"]:
		"encounter":
			return [s["arg"]]
		"waves":
			return [s["arg"][mini(count, 2)]]
		"surrender":
			return ["rook"]
		"boss":
			return ["warden"] if s["arg"] == "warden" else []
		"record":
			return ["log_truck", "log_tower", "log_hunters"].filter(func(e): return not e in flags["cleared"] and not e in flags["records"])
	return []

## Returns true when the event finished the current step.
func notify(event: String, arg := "", n := 1) -> bool:
	for id in SIDE:
		var q: Dictionary = SIDE[id]
		if side.has(id) and not side[id]["done"] and event == "kill" and q.get("kill", "") == arg:
			side[id]["n"] += n
	if event == "encounter" and not arg in flags["cleared"] and not arg.begins_with("wave"):
		flags["cleared"].append(arg)
	var s := step()
	var type: String = s["type"]
	var done := false
	match type:
		"interact", "reach", "talk", "craft", "encounter", "surrender", "boss":
			done = event == type and arg == s["arg"]
		"crate", "can", "generator":
			if event == type:
				count += n
				done = count >= s["n"]
		"record":
			if event == "record" or event == type:
				count = flags["records"].filter(func(r): return r.begins_with("log")).size()
				done = count >= s["n"]
		"waves":
			if event == "encounter" and arg == s["arg"][mini(count, 2)]:
				count += 1
				done = count >= s["n"]
		"layer":
			done = event == "layer" and int(arg) >= s["n"]
		"ending":
			done = event == "ending"
	return done

## Call after notify() returned true; hands back the finished step.
func advance() -> Dictionary:
	var done := step()
	index = mini(index + 1, STEPS.size() - 1)
	count = 0
	return done

func objective(inv: Inventory) -> String:
	var s := step()
	var t := Lang.t(s["text"])
	match s["type"]:
		"crate", "can", "generator", "waves", "record":
			t += "  %d/%d" % [count, s["n"]]
		"collect":
			t += "  %d/%d" % [mini(inv.count(s["arg"]), s["n"]), s["n"]]
	if s.has("need"):
		var parts := []
		for id in s["need"]:
			parts.append("%s %d/%d" % [Items.title(id), mini(inv.count(id), s["need"][id]), s["need"][id]])
		t += "  (%s)" % ", ".join(parts)
	return t

func save_data() -> Dictionary:
	return {"index": index, "count": count, "flags": flags.duplicate(true), "side": side.duplicate(true)}

func load_data(d: Dictionary) -> void:
	index = clampi(d.get("index", 0), 0, STEPS.size() - 1)
	count = d.get("count", 0)
	var f: Dictionary = d.get("flags", {})
	flags = {"records": [], "opened": [], "cleared": [], "gens": [], "crates": []}
	for k in f:
		flags[k] = f[k]
	side = d.get("side", {}).duplicate(true)
