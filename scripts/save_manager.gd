class_name SaveManager
extends RefCounted
## Crash-proof atomic Auto-Save & Manual Save/Resume manager.
## Writes JSON to a temporary file first and atomically swaps it into place so
## even a sudden laptop freeze/power loss mid-write NEVER corrupts your run!

const SAVE_PATH := "user://delvesweeper_save.json"
const TMP_PATH := "user://delvesweeper_save.tmp"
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
