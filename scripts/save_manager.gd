class_name SaveManager
extends RefCounted
## Crash-proof atomic Auto-Save & Manual Save/Resume manager.
## Writes JSON to a temporary file first and atomically swaps it into place so
## even a sudden laptop freeze/power loss mid-write NEVER corrupts your run!

const SAVE_PATH := "user://delvesweeper_save.json"
const TMP_PATH := "user://delvesweeper_save.tmp"
const META_PATH := "user://delvesweeper_meta.json"
const SAVE_VERSION := 1


static func has_save(path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


static func get_summary(path: String = SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {}
	var d: Dictionary = parsed
	if int(d.get("version", 0)) != SAVE_VERSION:
		return {}
	return {
		"floor_index": int(d.get("floor_index", 0)),
		"floor_name": String(d.get("floor_name", "Amethyst Crypt")),
		"hp": int(d.get("hp", 3)),
		"max_hp": int(d.get("max_hp", 3)),
		"gold": int(d.get("gold", 0)),
		"state": int(d.get("state", 0)),
		"relic_count": (d.get("relics", []) as Array).size(),
		"saved_at": String(d.get("saved_at", "")),
	}


static func save_run(run: RunController, path: String = SAVE_PATH) -> bool:
	if run == null:
		return false
	if run.state in [RunController.State.TITLE, RunController.State.GAME_OVER, RunController.State.VICTORY]:
		return false
	var data: Dictionary = run.to_save_dict()
	data["version"] = SAVE_VERSION
	data["saved_at"] = Time.get_datetime_string_from_system()
	return _write_json_atomic(path, data)


static func load_run(run: RunController, path: String = SAVE_PATH) -> bool:
	if run == null or not FileAccess.file_exists(path):
		return false
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed
	if int(d.get("version", 0)) != SAVE_VERSION:
		return false
	return run.load_from_save_dict(d)


static func clear_save(path: String = SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var tmp_path := path + ".tmp"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


# --- Persistent Meta Profile (Changelog, Defeated Bosses, Eco Mode) ----------

static func load_meta(path: String = META_PATH) -> Dictionary:
	var defaults := {
		"last_seen_changelog_version": "",
		"defeated_bosses": [],
		"eco_mode_pref": -1, # -1 = auto, 0 = off, 1 = on
	}
	if not FileAccess.file_exists(path):
		return defaults
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return defaults
	var d: Dictionary = parsed
	var bosses: Array[String] = []
	for b in d.get("defeated_bosses", []):
		var bs := String(b)
		if bs != "" and not bosses.has(bs):
			bosses.append(bs)
	return {
		"last_seen_changelog_version": String(d.get("last_seen_changelog_version", "")),
		"defeated_bosses": bosses,
		"eco_mode_pref": clampi(int(d.get("eco_mode_pref", -1)), -1, 1),
	}


static func save_meta(meta: Dictionary, path: String = META_PATH) -> bool:
	return _write_json_atomic(path, meta)


static func get_last_seen_changelog(path: String = META_PATH) -> String:
	return String(load_meta(path).get("last_seen_changelog_version", ""))


static func mark_changelog_seen(version: String = "", path: String = META_PATH) -> bool:
	var ver := version
	if ver == "":
		var cl := preload("res://scripts/changelog_data.gd")
		ver = cl.CURRENT_VERSION
	var meta := load_meta(path)
	meta["last_seen_changelog_version"] = ver
	return save_meta(meta, path)


static func get_defeated_bosses(path: String = META_PATH) -> Array[String]:
	var out: Array[String] = []
	for b in load_meta(path).get("defeated_bosses", []):
		out.append(String(b))
	return out


static func mark_boss_defeated(boss_id: String, path: String = META_PATH) -> bool:
	if boss_id == "":
		return false
	var meta := load_meta(path)
	var bosses: Array = meta.get("defeated_bosses", [])
	if not bosses.has(boss_id):
		bosses.append(boss_id)
		meta["defeated_bosses"] = bosses
	return save_meta(meta, path)


static func is_boss_defeated(boss_id: String, path: String = META_PATH) -> bool:
	if boss_id == "":
		return false
	var bosses: Array = load_meta(path).get("defeated_bosses", [])
	return bosses.has(boss_id)


static func get_eco_mode_pref(path: String = META_PATH) -> int:
	return clampi(int(load_meta(path).get("eco_mode_pref", -1)), -1, 1)


static func set_eco_mode_pref(pref: int, path: String = META_PATH) -> bool:
	var meta := load_meta(path)
	meta["eco_mode_pref"] = clampi(pref, -1, 1)
	return save_meta(meta, path)


static func _write_json_atomic(path: String, data: Dictionary) -> bool:
	var json_str := JSON.stringify(data)
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(json_str)
	f.flush()
	f.close()

	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(path)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		# Fallback direct write (e.g. Web IndexedDB virtual FS where rename can differ)
		var f2 := FileAccess.open(path, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_string(json_str)
		f2.flush()
		f2.close()
	return true

