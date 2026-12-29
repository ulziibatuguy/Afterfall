class_name Inventory
extends RefCounted
## 9 hotbar slots plus 27 pack slots. A slot is {} or {"id", "n", optional "mag"}.

signal changed

const HOTBAR := 9
const SIZE := 36

var slots: Array = []
var selected := 0
var armor := ""

func _init() -> void:
	clear()

func clear() -> void:
	slots = []
	for i in SIZE:
		slots.append({})
	selected = 0
	armor = ""

func held() -> Dictionary:
	return slots[selected]

func count(id: String) -> int:
	var n := 0
	for s in slots:
		if s.get("id", "") == id:
			n += s["n"]
	return n

## Returns how many did not fit.
func add(id: String, n := 1, extra := {}) -> int:
	if not Items.exists(id):
		return n
	var cap := Items.stack_size(id)
	if cap > 1:
		for s in slots:
			if n > 0 and s.get("id", "") == id and s["n"] < cap:
				var take := mini(n, cap - s["n"])
				s["n"] += take
				n -= take
	for i in SIZE:
		if n <= 0:
			break
		if slots[i].is_empty():
			var take := mini(n, cap)
			var s := {"id": id, "n": take}
			if Items.is_weapon(id) and Items.WEAPONS[id].has("mag"):
				s["mag"] = extra.get("mag", Items.WEAPONS[id]["mag"])
			slots[i] = s
			n -= take
	changed.emit()
	return n

func remove(id: String, n := 1) -> bool:
	if count(id) < n:
		return false
	for i in range(SIZE - 1, -1, -1):
		if n <= 0:
			break
		var s: Dictionary = slots[i]
		if s.get("id", "") == id:
			var take := mini(n, s["n"])
			s["n"] -= take
			n -= take
			if s["n"] <= 0:
				slots[i] = {}
	changed.emit()
	return true

func has_all(needs: Dictionary) -> bool:
	for id in needs:
		if count(id) < needs[id]:
			return false
	return true

func weapon_slots() -> Array:
	var out := []
	for i in HOTBAR:
		if Items.is_weapon(slots[i].get("id", "")):
			out.append(i)
	return out

## Moves to the next weapon on the hotbar.
func cycle() -> void:
	var w := weapon_slots()
	if w.is_empty():
		return
	for i in w:
		if i > selected:
			selected = i
			changed.emit()
			return
	selected = w[0]
	changed.emit()

func armor_block() -> float:
	return Items.ARMOR[armor][1] if Items.ARMOR.has(armor) else 0.0

func save_data() -> Dictionary:
	return {"slots": slots.duplicate(true), "selected": selected, "armor": armor}

func load_data(d: Dictionary) -> void:
	clear()
	var src: Array = d.get("slots", [])
	for i in mini(src.size(), SIZE):
		var s: Dictionary = src[i]
		if Items.exists(s.get("id", "")):
			slots[i] = s.duplicate()
	selected = clampi(d.get("selected", 0), 0, HOTBAR - 1)
	armor = d.get("armor", "")
	changed.emit()
