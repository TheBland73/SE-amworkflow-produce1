extends Node
## Feedback executor: hitstop, white flash, camera shake and SFX in one call.
## Every numeric value and gain is read from Tuning (config/tuning.json).
## Registered as autoload "Feedback" after Flow.

signal feedback_applied(payload: Dictionary)

const KINDS_WITH_IMPACT := ["hit", "hurt"]

var hitstop_frames_left: int = 0
var history: Array = []
var last_payload: Dictionary = {}
var counts: Dictionary = {"hit": 0, "hurt": 0, "pickup": 0}

var _flash_entries: Array = []
var _shake_left_ms: float = 0.0
var _shake_total_ms: float = 1.0
var _shake_amp: float = 0.0
var _shake_camera: Camera2D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Flow.state_changed.is_connected(_on_flow_state_changed):
		Flow.state_changed.connect(_on_flow_state_changed)


func _on_flow_state_changed(_from_state: int, _to_state: int) -> void:
	# Scene changes must never inherit a paused tree or a stale flash/shake.
	reset()


func reset() -> void:
	hitstop_frames_left = 0
	if is_inside_tree() and get_tree().paused:
		get_tree().paused = false
	for entry in _flash_entries:
		_restore_flash_entry(entry)
	_flash_entries.clear()
	_shake_left_ms = 0.0
	if _shake_camera != null and is_instance_valid(_shake_camera):
		_shake_camera.offset = Vector2.ZERO
	_shake_camera = null


## payload: { "target": Node2D, "kind": "hit"|"hurt"|"pickup", "sound": String }
## Returns the recorded event (also appended to history).
func apply(payload: Dictionary) -> Dictionary:
	var kind: String = str(payload.get("kind", "hit"))
	var target: Variant = payload.get("target", null)
	var sound: String = str(payload.get("sound", kind))
	var impact: bool = KINDS_WITH_IMPACT.has(kind)

	var stop_frames: int = 0
	var flash_ms: int = int(Tuning.get_value("flash_duration_ms", 100))
	var shake_amp: float = float(Tuning.get_value("shake_amplitude", 4.0))
	var shake_ms: int = int(Tuning.get_value("shake_duration_ms", 120))

	if impact:
		stop_frames = int(Tuning.get_value("hitstop_frames", 3))
		hitstop_frames_left = maxi(hitstop_frames_left, stop_frames)
		if not get_tree().paused:
			get_tree().paused = true
		_start_shake(shake_amp, shake_ms, target)
	if flash_ms > 0 and target != null:
		_start_flash(target, flash_ms)

	var played: bool = AudioBank.play(sound)
	var record := {
		"kind": kind,
		"sound": sound,
		"hitstop_frames": stop_frames,
		"flash_duration_ms": flash_ms,
		"shake_amplitude": shake_amp if impact else 0.0,
		"shake_duration_ms": shake_ms if impact else 0,
		"sfx_played": played,
	}
	last_payload = record
	history.append(record)
	counts[kind] = int(counts.get(kind, 0)) + 1
	if impact:
		Log.info("Feedback %s hitstop=%d flash=%dms shake=%.1f/%.0fms sfx=%s played=%s" % [
			kind, stop_frames, flash_ms, shake_amp, float(shake_ms), sound, str(played)])
	else:
		Log.info("Feedback %s flash=%dms sfx=%s played=%s" % [kind, flash_ms, sound, str(played)])
	feedback_applied.emit(record)
	return record


func _start_flash(target: Variant, duration_ms: int) -> void:
	for entry in _flash_entries:
		if entry["target"] == target:
			entry["left_ms"] = float(duration_ms)
			_apply_flash_visual(entry)
			return
	var saved_modulate := Color.WHITE
	if target is CanvasItem:
		saved_modulate = (target as CanvasItem).modulate
	var entry := {
		"target": target,
		"left_ms": float(duration_ms),
		"saved_modulate": saved_modulate,
	}
	_flash_entries.append(entry)
	_apply_flash_visual(entry)


func _apply_flash_visual(entry: Dictionary) -> void:
	var target: Variant = entry["target"]
	if target == null or not is_instance_valid(target):
		return
	if target is CanvasItem:
		(target as CanvasItem).modulate = Color.WHITE
	if "flash_amount" in target:
		target.set("flash_amount", 1.0)
	if target.has_method("queue_redraw"):
		target.call("queue_redraw")


func _restore_flash_entry(entry: Dictionary) -> void:
	var target: Variant = entry["target"]
	if target == null or not is_instance_valid(target):
		return
	if "flash_amount" in target:
		target.set("flash_amount", 0.0)
	if target is CanvasItem:
		(target as CanvasItem).modulate = entry["saved_modulate"]
	if target.has_method("queue_redraw"):
		target.call("queue_redraw")


func _start_shake(amplitude: float, duration_ms: int, target: Variant) -> void:
	var cam: Camera2D = null
	if target != null and target is Node and is_instance_valid(target):
		var vp: Viewport = (target as Node).get_viewport()
		if vp != null:
			cam = vp.get_camera_2d()
	if cam == null and is_inside_tree():
		var found := get_tree().get_first_node_in_group("shake_camera")
		if found is Camera2D:
			cam = found as Camera2D
	if _shake_camera != null and is_instance_valid(_shake_camera) and _shake_camera != cam:
		_shake_camera.offset = Vector2.ZERO
	_shake_camera = cam
	_shake_amp = amplitude
	_shake_total_ms = float(maxi(duration_ms, 1))
	_shake_left_ms = _shake_total_ms


func _process(delta: float) -> void:
	var dt_ms: float = delta * 1000.0
	# Flash timers
	var i: int = _flash_entries.size() - 1
	while i >= 0:
		var entry: Dictionary = _flash_entries[i]
		entry["left_ms"] = float(entry["left_ms"]) - dt_ms
		if float(entry["left_ms"]) <= 0.0:
			_restore_flash_entry(entry)
			_flash_entries.remove_at(i)
		i -= 1
	# Camera shake (visual offset only, never touches logical positions)
	if _shake_left_ms > 0.0:
		_shake_left_ms = maxf(0.0, _shake_left_ms - dt_ms)
		if _shake_camera != null and is_instance_valid(_shake_camera):
			if _shake_left_ms <= 0.0:
				_shake_camera.offset = Vector2.ZERO
				_shake_camera = null
			else:
				var falloff: float = _shake_left_ms / _shake_total_ms
				_shake_camera.offset = Vector2(
					randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_amp * falloff
	# Hitstop: hold the tree paused for the configured number of frames,
	# while this autoload keeps processing (PROCESS_MODE_ALWAYS).
	if hitstop_frames_left > 0:
		hitstop_frames_left -= 1
		if hitstop_frames_left <= 0:
			hitstop_frames_left = 0
			if get_tree().paused:
				get_tree().paused = false


func is_hitstopping() -> bool:
	return hitstop_frames_left > 0
