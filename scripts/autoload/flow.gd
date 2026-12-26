extends Node
## Flow state machine: Boot -> Title -> Playing -> Result.
## Every transition goes through request(); an illegal transition is logged
## with E_ILLEGAL_TRANSITION and leaves the state unchanged. Result holds the
## global input lock and rejects combat input with E_RESULT_INPUT_LOCKED.

signal state_changed(from_state: int, to_state: int)

enum FlowState { Boot, Title, Playing, Result }

const ALLOWED := {
	FlowState.Boot: [FlowState.Title],
	FlowState.Title: [FlowState.Playing],
	FlowState.Playing: [FlowState.Result],
	FlowState.Result: [FlowState.Title, FlowState.Playing],
}

const STATE_NAMES := {
	FlowState.Boot: "Boot",
	FlowState.Title: "Title",
	FlowState.Playing: "Playing",
	FlowState.Result: "Result",
}

const SCENE_PATHS := {
	FlowState.Title: "res://scenes/title.tscn",
	FlowState.Playing: "res://scenes/level_01.tscn",
	FlowState.Result: "res://scenes/result.tscn",
}

const E_ILLEGAL_TRANSITION := "E_ILLEGAL_TRANSITION"
const E_SCENE_LOAD_FAIL := "E_SCENE_LOAD_FAIL"
const E_TUNING_OUT_OF_RANGE := "E_TUNING_OUT_OF_RANGE"
const E_RESULT_INPUT_LOCKED := "E_RESULT_INPUT_LOCKED"

var state: int = FlowState.Boot
var input_locked: bool = false
## Snapshot written by the level before entering Result (victory, kills, time...).
var run_stats: Dictionary = {}


func _ready() -> void:
	Log.info("Flow=" + state_name(state))


func state_name(value: int = state) -> String:
	return str(STATE_NAMES.get(value, "Unknown"))


func is_input_locked() -> bool:
	return input_locked


func lock_input(enabled: bool = true) -> void:
	input_locked = enabled


func block_locked_input(action: String) -> bool:
	if not input_locked:
		return false
	Log.error(E_RESULT_INPUT_LOCKED, action)
	return true


func request(target: int) -> bool:
	if not STATE_NAMES.has(target):
		Log.error(E_ILLEGAL_TRANSITION, "%s -> %s" % [state_name(state), str(target)])
		return false
	var allowed: Array = ALLOWED.get(state, [])
	if not allowed.has(target):
		Log.error(E_ILLEGAL_TRANSITION, "%s -> %s" % [state_name(state), state_name(target)])
		return false
	if target == FlowState.Playing and not Tuning.is_valid():
		Log.error(E_TUNING_OUT_OF_RANGE, "配置校验失败：%s" % Tuning.first_invalid_key())
		return false
	var previous := state
	if previous != target and not _switch_scene(target):
		return false
	state = target
	input_locked = target == FlowState.Result
	Log.info("Flow=" + state_name(state))
	if previous != target:
		state_changed.emit(previous, target)
	return true


func _switch_scene(target: int) -> bool:
	var path: String = str(SCENE_PATHS.get(target, ""))
	if path == "":
		return true
	var current := get_tree().current_scene
	if current != null and current.scene_file_path == path:
		return true
	if target == FlowState.Title and state == FlowState.Boot:
		# Boot has no scene of its own. When the title is the main scene the
		# path check above already returned; when the engine is still entering
		# it current_scene may be null (or not yet bound to a file). Any other
		# entry scene (e.g. tests/verify.tscn) falls through and loads Title.
		if current == null or current.scene_file_path == "":
			return true
	if current == null and target == FlowState.Title:
		# The title scene is the main scene and is already being entered.
		return true
	if not FileAccess.file_exists(path):
		Log.error(E_SCENE_LOAD_FAIL, path)
		return false
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		Log.error(E_SCENE_LOAD_FAIL, "%s (error %d)" % [path, int(err)])
		return false
	return true
