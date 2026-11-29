extends Node
## Progress across the five nights (autoload "GameState").
## Saved at the start of every night (checkpoint) to user://save.json; endings seen are kept in
## user://endings.json and survive new games (엔딩 기록 on the title screen).
##   day     : 1~5
##   history : per-day results (stars, takings, late, …)
##   flags   : story facts the endings will read (clues read, 27번에 라면을 놓았는지, 노크에 대답했는지 …)

const LAST_DAY := 5
var day := 1
var history: Array = []
var flags: Dictionary = {}
var skip_title := false          ## next scene load goes straight to the day card


func reset() -> void:
	day = 1
	history.clear()
	flags.clear()
	skip_title = false


func set_flag(k: String, v: Variant = true) -> void:
	flags[k] = v


func flag(k: String, default: Variant = false) -> Variant:
	return flags.get(k, default)


func clues_found() -> int:
	return ["clue_old_notebook", "clue_documents", "clue_old_photo", "clue_hard_disk"].filter(func(c): return flags.get(c, false)).size()


## Called after a day's summary: [다음 날로].
func next_day(stats: Dictionary) -> void:
	history.append(stats.merged({"day": day}))
	day += 1
	skip_title = true


# ------------------------------------------------------------------ save / load
const SAVE_PATH := "user://save.json"
const ENDINGS_PATH := "user://endings.json"
const SAVE_VERSION := 1
var save_path := SAVE_PATH            ## tests point this elsewhere
var endings_path := ENDINGS_PATH


func save_game() -> bool:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": SAVE_VERSION, "day": day, "history": history, "flags": flags,
		"saved_at": Time.get_datetime_string_from_system()}, "  "))
	return true


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func peek_save() -> Dictionary:
	if not has_save():
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	return d if d is Dictionary else {}


func load_game() -> bool:
	var d := peek_save()
	if d.is_empty() or int(d.get("version", 0)) != SAVE_VERSION:
		return false
	day = clampi(int(d.get("day", 1)), 1, LAST_DAY)
	history = d.get("history", [])
	flags = d.get("flags", {})
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path) if save_path.begins_with("user://") else save_path)


# ------------------------------------------------------------------ endings
func endings_seen() -> Array:
	if not FileAccess.file_exists(endings_path):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(endings_path))
	return d if d is Array else []


func record_ending(code: String) -> void:
	var seen := endings_seen()
	if not code in seen:
		seen.append(code)
	var f := FileAccess.open(endings_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(seen))


## Which ending the night's choices lead to (at the emergency door).
##   true_open : opened, and you know what happened (3+ clues and the CCTV recording)
##   escape    : opened without the truth
##   stay      : you turned back from the door
func ending_for(opened: bool) -> String:
	if not opened:
		return "stay"
	if clues_found() >= 3 and flag("watched_recording"):
		return "true_open"
	return "escape"
