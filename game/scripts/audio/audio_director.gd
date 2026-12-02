extends Node
## Audio system (autoload "AudioDirector").
##
## Buses     : Master → Ambience, Foley, Cooking, UI, Horror, Music (+ per-room reverb buses)
## SoundBank : id → variants (id_1, id_2 ... auto-discovered), bus, volume/pitch jitter,
##             minimum re-trigger interval, "never the same variant twice in a row".
## Layers    : crowd murmur / typing / headset leak follow the customer count.
## Snapshots : "normal", "silence" (scene A/B: every keyboard stops at once), "chase".
## Ducking   : ambience −6 dB while dialogue is open (never fully removed).
## Placeholder WAVs live in res://assets/audio/placeholder (replace with recorded audio).

const SOUND_DIR := "res://assets/audio/placeholder/"
const BUSES := ["Ambience", "Foley", "Cooking", "UI", "Horror", "Music"]
const REVERBS := {  # zone → (room_size, damping, wet)
	"toilet": [0.35, 0.2, 0.28], "corridor": [0.7, 0.4, 0.3], "stairs": [0.55, 0.3, 0.32],
	"storage": [0.45, 0.6, 0.18], "electrical_room": [0.4, 0.5, 0.2], "kitchen": [0.3, 0.3, 0.15],
}

## id → settings. "bus", "vol" (dB), "vol_jitter", "pitch_jitter", "min_interval" (s), "loop"
var bank := {
	"step_vinyl": {"bus": "Foley", "vol": -10.0, "pitch_jitter": 0.06, "vol_jitter": 2.0},
	"step_tile": {"bus": "Foley", "vol": -9.0, "pitch_jitter": 0.06, "vol_jitter": 2.0},
	"step_concrete": {"bus": "Foley", "vol": -8.0, "pitch_jitter": 0.06, "vol_jitter": 2.0},
	"step_stairs": {"bus": "Foley", "vol": -7.0, "pitch_jitter": 0.05, "vol_jitter": 2.0},
	"pickup": {"bus": "Foley", "vol": -8.0, "pitch_jitter": 0.08},
	"pickup_metal": {"bus": "Foley", "vol": -9.0, "pitch_jitter": 0.05},
	"putdown": {"bus": "Foley", "vol": -6.0, "pitch_jitter": 0.08},
	"plastic_bag": {"bus": "Cooking", "vol": -8.0, "pitch_jitter": 0.1},
	"paper_flip": {"bus": "Foley", "vol": -10.0, "pitch_jitter": 0.08},
	"door_wood": {"bus": "Foley", "vol": -6.0, "pitch_jitter": 0.05},
	"door_metal": {"bus": "Foley", "vol": -5.0, "pitch_jitter": 0.05},
	"door_glass": {"bus": "Foley", "vol": -7.0, "pitch_jitter": 0.05},
	"door_bell": {"bus": "Foley", "vol": -6.0, "min_interval": 1.5},
	"ui_order_alert": {"bus": "UI", "vol": -6.0, "min_interval": 0.3},
	"ui_order_alert_distorted": {"bus": "Horror", "vol": -5.0},
	"ui_chat_alert": {"bus": "UI", "vol": -7.0, "min_interval": 0.3},
	"phone_ring": {"bus": "Foley", "vol": -4.0},
	"flashlight_click": {"bus": "Foley", "vol": -12.0},
	"clock_tick": {"bus": "Ambience", "vol": -16.0},
	"water_drip": {"bus": "Ambience", "vol": -14.0, "pitch_jitter": 0.1, "min_interval": 1.2},
	"knock": {"bus": "Horror", "vol": -4.0},
	"plate_break": {"bus": "Horror", "vol": -3.0},
	"hor_stinger": {"bus": "Horror", "vol": -2.0},
	"hor_drone": {"bus": "Horror", "vol": -10.0, "loop": true},
	"cook_boil": {"bus": "Cooking", "vol": -8.0, "loop": true},
	"cook_sizzle": {"bus": "Cooking", "vol": -9.0, "loop": true},
	"cook_fryer": {"bus": "Cooking", "vol": -11.0, "loop": true},
	"microwave_hum": {"bus": "Cooking", "vol": -14.0, "loop": true},
	"microwave_ding": {"bus": "Cooking", "vol": -6.0},
	"coffee_brew": {"bus": "Cooking", "vol": -8.0},
	"ice_cup": {"bus": "Cooking", "vol": -7.0, "pitch_jitter": 0.08},
	"egg_crack": {"bus": "Cooking", "vol": -6.0, "pitch_jitter": 0.06},
	"stir": {"bus": "Cooking", "vol": -10.0, "pitch_jitter": 0.1, "min_interval": 0.15},
	"pour_liquid": {"bus": "Cooking", "vol": -8.0},
	"water_fill": {"bus": "Cooking", "vol": -8.0},
	"tray_set": {"bus": "Foley", "vol": -7.0, "pitch_jitter": 0.06},
	"trash_dump": {"bus": "Foley", "vol": -8.0},
	"ui_click": {"bus": "UI", "vol": -14.0, "pitch_jitter": 0.04, "min_interval": 0.05},
	"keyboard_counter": {"bus": "Foley", "vol": -14.0, "pitch_jitter": 0.06, "min_interval": 0.08},
	"pc_power": {"bus": "Foley", "vol": -9.0},
	"pc_boot": {"bus": "Foley", "vol": -11.0},
	"rag_wipe": {"bus": "Foley", "vol": -8.0, "pitch_jitter": 0.08},
	"npc_hmm": {"bus": "Foley", "vol": -10.0, "pitch_jitter": 0.12, "min_interval": 0.4},
	"npc_cough": {"bus": "Foley", "vol": -9.0, "pitch_jitter": 0.1, "min_interval": 2.0},
	"npc_sigh": {"bus": "Foley", "vol": -10.0, "pitch_jitter": 0.1, "min_interval": 2.0},
	"chair_creak": {"bus": "Foley", "vol": -12.0, "pitch_jitter": 0.15, "min_interval": 1.0},
	"mouse_click": {"bus": "Foley", "vol": -16.0, "pitch_jitter": 0.1, "min_interval": 0.3},
	# ---- horror (DAY 2~5)
	"glass_tap": {"bus": "Horror", "vol": -6.0, "pitch_jitter": 0.05},
	"whisper": {"bus": "Horror", "vol": -10.0, "pitch_jitter": 0.05, "min_interval": 1.0},
	"giggle": {"bus": "Horror", "vol": -9.0, "pitch_jitter": 0.12, "max_distance": 24.0},
	"breath_close": {"bus": "Horror", "vol": -9.0},
	"scream_distant": {"bus": "Horror", "vol": -8.0},
	"fire_crackle": {"bus": "Horror", "vol": -10.0, "loop": true},
	"fire_alarm": {"bus": "Horror", "vol": -12.0, "loop": true},
	"metal_door_bang": {"bus": "Horror", "vol": -2.0, "pitch_jitter": 0.06},
	"heartbeat": {"bus": "Horror", "vol": -8.0, "loop": true},
	"power_down": {"bus": "Horror", "vol": -3.0},
	"power_up": {"bus": "Foley", "vol": -6.0},
	"cctv_static": {"bus": "UI", "vol": -14.0, "loop": true},
	"headset_breath": {"bus": "Horror", "vol": -10.0},
	"typing_ghost": {"bus": "Horror", "vol": -8.0, "loop": true},
	"panting": {"bus": "Foley", "vol": -10.0, "loop": true},
	"chase_step": {"bus": "Horror", "vol": -3.0, "pitch_jitter": 0.06},
	"door_handle": {"bus": "Horror", "vol": -5.0},
	"shelf_fall": {"bus": "Foley", "vol": -2.0},
	"phone_static": {"bus": "UI", "vol": -10.0, "loop": true},
	"amb_fridge_hum": {"bus": "Ambience", "vol": -14.0, "loop": true},
	"amb_fluorescent_buzz": {"bus": "Ambience", "vol": -26.0, "loop": true},
	"amb_aircon": {"bus": "Ambience", "vol": -15.0, "loop": true},
	"amb_exhaust_fan": {"bus": "Ambience", "vol": -13.0, "loop": true},
	"amb_hood_fan": {"bus": "Ambience", "vol": -16.0, "loop": true},
	"amb_electric_hum": {"bus": "Ambience", "vol": -14.0, "loop": true},
	"amb_rain": {"bus": "Ambience", "vol": -9.0, "loop": true},
	"amb_rain_muffled": {"bus": "Ambience", "vol": -12.0, "loop": true},
	"amb_traffic": {"bus": "Ambience", "vol": -14.0, "loop": true},
	"amb_crowd_murmur": {"bus": "Ambience", "vol": -16.0, "loop": true},
	"amb_typing_bed": {"bus": "Ambience", "vol": -14.0, "loop": true},
	"amb_game_leak": {"bus": "Ambience", "vol": -22.0, "loop": true},
}

## SND_* marker kind → loop id (one-shots like drip/clock are scheduled instead)
const EMITTER_LOOPS := {
	"fridge_hum": "amb_fridge_hum", "aircon": "amb_aircon", "exhaust_fan": "amb_exhaust_fan",
	"hood_fan": "amb_hood_fan", "electric_hum": "amb_electric_hum", "rain": "amb_rain",
	"rain_muffled": "amb_rain_muffled", "traffic": "amb_traffic",
}

var variants: Dictionary = {}        ## id → Array[AudioStream]
var _last_variant: Dictionary = {}   ## id → index
var _last_time: Dictionary = {}      ## id → msec
var crowd_count := 0
var snapshot := "normal"
var ducked := false
var _layers: Dictionary = {}         ## crowd layers: id → AudioStreamPlayer
var _scheduled: Array = []           ## [{id, node, min, max, t}]
var _loops3d: Array[AudioStreamPlayer3D] = []
var play_log: Array = []             ## last played ids (tests / debugging)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_scan_sounds()
	for id in ["amb_crowd_murmur", "amb_typing_bed", "amb_game_leak"]:
		var p := AudioStreamPlayer.new()
		p.stream = get_stream(id)
		p.bus = "Ambience"
		p.volume_db = -80.0
		add_child(p)
		_layers[id] = p
	set_crowd(0)


# ------------------------------------------------------------------ setup
func _setup_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	for zone in REVERBS:
		var name: String = "Reverb_" + String(zone)
		if AudioServer.get_bus_index(name) != -1:
			continue
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, name)
		AudioServer.set_bus_send(i, "Master")
		var rv := AudioEffectReverb.new()
		rv.room_size = REVERBS[zone][0]
		rv.damping = REVERBS[zone][1]
		rv.wet = REVERBS[zone][2]
		rv.dry = 1.0
		AudioServer.add_bus_effect(i, rv)


func _scan_sounds() -> void:
	var dir := DirAccess.open(SOUND_DIR)
	if dir == null:
		push_warning("AudioDirector: no sound folder")
		return
	var files: Array = []
	for f: String in dir.get_files():
		if f.ends_with(".wav") or f.ends_with(".wav.import") or f.ends_with(".ogg") or f.ends_with(".ogg.import"):
			files.append(f.trim_suffix(".import"))
	files.sort()
	for f in files:
		var base: String = String(f).get_basename()
		var id: String = base
		var parts: PackedStringArray = base.rsplit("_", true, 1)
		if parts.size() == 2 and parts[1].is_valid_int():
			id = parts[0]
		var s: AudioStream = load(SOUND_DIR + f)
		if s == null or (variants.has(id) and variants[id].has(s)):
			continue
		if bank.get(id, {}).get("loop", false) and s is AudioStreamWAV:
			var w := s as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		variants.get_or_add(id, []).append(s)


func get_stream(id: String) -> AudioStream:
	var v: Array = variants.get(id, [])
	return v[0] if not v.is_empty() else null


# ------------------------------------------------------------------ playback
## Pick a variant that differs from the previous one.
func _pick(id: String) -> AudioStream:
	var v: Array = variants.get(id, [])
	if v.is_empty():
		return null
	var i := randi() % v.size()
	if v.size() > 1 and i == _last_variant.get(id, -1):
		i = (i + 1 + randi() % (v.size() - 1)) % v.size()
	_last_variant[id] = i
	return v[i]


## Play a one-shot. `at` = world position (3D, positional) or null (2D/UI).
## Returns the player node, or null when throttled / unknown / muted by snapshot.
func play(id: String, at = null, vol_offset := 0.0) -> Node:
	var cfg: Dictionary = bank.get(id, {})
	var now := Time.get_ticks_msec()
	var min_iv: float = cfg.get("min_interval", 0.0)
	if min_iv > 0.0 and now - int(_last_time.get(id, -100000)) < int(min_iv * 1000.0):
		return null
	var stream := _pick(id)
	if stream == null:
		return null
	_last_time[id] = now
	var vol: float = cfg.get("vol", -8.0) + vol_offset + randf_range(-1.0, 1.0) * cfg.get("vol_jitter", 1.0)
	var pitch: float = 1.0 + randf_range(-1.0, 1.0) * cfg.get("pitch_jitter", 0.03)
	var bus: String = cfg.get("bus", "Foley")
	var p: Node
	if at is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.volume_db = vol
		p3.pitch_scale = pitch
		p3.bus = bus
		p3.unit_size = 3.0
		p3.max_distance = 30.0
		p3.attenuation_filter_cutoff_hz = 6000.0
		var host: Node = get_tree().current_scene if get_tree().current_scene else self
		host.add_child(p3)
		p3.global_position = at
		p3.finished.connect(p3.queue_free)
		p3.play()
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = stream
		p2.volume_db = vol
		p2.pitch_scale = pitch
		p2.bus = bus
		add_child(p2)
		p2.finished.connect(p2.queue_free)
		p2.play()
		p = p2
	play_log.append(id)
	if play_log.size() > 64:
		play_log.pop_front()
	return p


## Looping positional emitter attached to `parent` (fridge, fan, fluorescent tube ...).
func add_loop(id: String, parent: Node, pos: Vector3, max_distance := 12.0, vol_offset := 0.0) -> AudioStreamPlayer3D:
	var stream := get_stream(id)
	if stream == null:
		return null
	var cfg: Dictionary = bank.get(id, {})
	var p := AudioStreamPlayer3D.new()
	p.name = "SFX_" + id
	p.stream = stream
	p.bus = cfg.get("bus", "Ambience")
	p.volume_db = cfg.get("vol", -12.0) + vol_offset
	p.unit_size = 2.0
	p.max_distance = max_distance
	p.autoplay = true
	parent.add_child(p)
	p.global_position = pos
	_loops3d.append(p)
	return p


## Random-interval one-shots at a position (clock tick, water drip ...).
func schedule(id: String, pos: Vector3, min_s: float, max_s: float) -> void:
	_scheduled.append({"id": id, "pos": pos, "min": min_s, "max": max_s, "t": randf_range(min_s, max_s)})


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	for s in _scheduled:
		s["t"] -= delta
		if s["t"] <= 0.0:
			s["t"] = randf_range(s["min"], s["max"])
			if snapshot != "silence" or s["id"] == "clock_tick":
				play(s["id"], s["pos"])


# ------------------------------------------------------------------ mix control
## Customer count drives murmur / typing / leaked game audio. 0 = silent room.
func set_crowd(count: int) -> void:
	crowd_count = maxi(count, 0)
	_apply_layers()


func _layer_db(base: float, count: int) -> float:
	if count <= 0:
		return -80.0
	return base + 10.0 * log(minf(count, 20) / 10.0) / log(10.0) * 1.6   # ~ +/-5 dB around 10 people


func _apply_layers() -> void:
	if _layers.is_empty():
		return
	var silent := snapshot == "silence"
	for id in _layers:
		var p: AudioStreamPlayer = _layers[id]
		var target := -80.0 if silent else _layer_db(bank[id]["vol"], crowd_count)
		p.volume_db = target
		if target > -79.0 and not p.playing:
			p.play()
		elif target <= -79.0 and p.playing:
			p.stop()


## "silence": every keyboard/murmur stops at once (only fridge & clock remain).
## "chase": ambience pulled down, horror bus up.  "normal": back to everyday mix.
func set_snapshot(name: String) -> void:
	snapshot = name
	_apply_layers()
	var amb := AudioServer.get_bus_index("Ambience")
	var hor := AudioServer.get_bus_index("Horror")
	match name:
		"silence":
			AudioServer.set_bus_volume_db(amb, -4.0 + (-6.0 if ducked else 0.0))
		"chase":
			AudioServer.set_bus_volume_db(amb, -14.0)
			AudioServer.set_bus_volume_db(hor, 2.0)
		_:
			AudioServer.set_bus_volume_db(amb, -6.0 if ducked else 0.0)
			AudioServer.set_bus_volume_db(hor, 0.0)


## Dialogue ducking: lower, never remove.
func duck(on: bool) -> void:
	ducked = on
	set_snapshot(snapshot)


func bus_db(name: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(name))


func layer_db(id: String) -> float:
	return (_layers[id] as AudioStreamPlayer).volume_db if _layers.has(id) else -80.0


func reset() -> void:
	for p in _loops3d:
		if is_instance_valid(p):
			p.queue_free()
	_loops3d.clear()
	_scheduled.clear()
	ducked = false
	set_snapshot("normal")
	set_crowd(0)
