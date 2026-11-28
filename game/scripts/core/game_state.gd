extends Node
## Progress across the five nights (autoload "GameState"). Saving to disk arrives in Phase 9;
## for now it survives scene reloads between days.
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
