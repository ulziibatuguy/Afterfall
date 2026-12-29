class_name SaveSystem
extends RefCounted
## One save slot written atomically: temp file, checksum, previous copy kept as .bak.

const PATH := "user://save_slot1.dat"
const SLOTS := 3
const VERSION := 1

static func slot_path(slot: int) -> String:
	return "user://save_slot%d.dat" % slot

## The slot saved most recently, or 0 when there is none.
static func latest() -> int:
	var best := 0
	var when := -1.0
	for i in range(1, SLOTS + 1):
		var d := read(slot_path(i))
		if not d.is_empty() and float(d.get("saved_at", 0.0)) > when:
			when = float(d.get("saved_at", 0.0))
			best = i
	return best

static func write(data: Dictionary, path: String = PATH) -> bool:
	var body := var_to_str(data)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_line("AFTERFALL %d %s" % [VERSION, body.sha256_text()])
	f.store_string(body)
	f.close()
	if _read_one(tmp).is_empty():
		return false
	if not _read_one(path).is_empty():
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK

static func read(path: String = PATH) -> Dictionary:
	var d := _read_one(path)
	if d.is_empty():
		d = _read_one(path + ".bak")
	return d

static func _read_one(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var head := f.get_line().split(" ")
	var body := f.get_as_text().substr(f.get_position())
	if head.size() != 3 or head[0] != "AFTERFALL" or int(head[1]) != VERSION or body.sha256_text() != head[2]:
		return {}
	var v = str_to_var(body)
	return v if v is Dictionary else {}
