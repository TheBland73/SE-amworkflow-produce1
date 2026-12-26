extends Node
## Single source of truth for gameplay tuning values (res://config/tuning.json).
## Validates the six impact keys against spec 1.8 ranges and exposes the
## documented key set through get_value().

const CONFIG_PATH := "res://config/tuning.json"
const E_TUNING_MISSING_KEY := "E_TUNING_MISSING_KEY"
const E_TUNING_OUT_OF_RANGE := "E_TUNING_OUT_OF_RANGE"

## key -> [type, default]
const SPEC := {
	"hitstop_frames": ["int", 3],
	"flash_duration_ms": ["int", 100],
	"shake_amplitude": ["float", 4.0],
	"shake_duration_ms": ["int", 120],
	"sfx_hit_gain_db": ["float", -3.0],
	"sfx_hurt_gain_db": ["float", -4.0],
	"player_max_hp": ["int", 5],
	"player_speed": ["float", 180.0],
	"skill_cooldown_ms": ["int", 3000],
	"skill_projectile_speed": ["float", 520.0],
	"normal_attack_damage": ["int", 2],
	"skill_damage": ["int", 4],
	"normal_attack_cooldown_ms": ["int", 350],
	"melee_charge_speed": ["float", 260.0],
	"melee_damage": ["int", 1],
	"melee_recover_ms": ["int", 800],
	"range_windup_ms": ["int", 400],
	"range_cooldown_ms": ["int", 1500],
	"projectile_speed": ["float", 320.0],
	"ranged_damage": ["int", 1],
	"pickup_type": ["string", "heal"],
	"pickup_radius": ["float", 28.0],
	"pickup_heal_amount": ["int", 2],
	"pickup_buff_ms": ["int", 0],
}

## Required impact keys: key -> [min, max]; null min means no lower bound,
## null max means no upper bound.
const REQUIRED_RANGES := {
	"hitstop_frames": [2, 6],
	"flash_duration_ms": [60, 200],
	"shake_amplitude": [2.0, 8.0],
	"shake_duration_ms": [80, 200],
	"sfx_hit_gain_db": [null, 0.0],
	"sfx_hurt_gain_db": [null, 0.0],
}

var values: Dictionary = {}
var valid: bool = false
var invalid_keys: Array[String] = []
var missing_keys: Array[String] = []


func _ready() -> void:
	reload()


func reload() -> bool:
	values.clear()
	invalid_keys.clear()
	missing_keys.clear()
	valid = true
	for key in SPEC.keys():
		values[key] = SPEC[key][1]
	var parsed: Variant = _read_config()
	if typeof(parsed) != TYPE_DICTIONARY:
		_mark_invalid("tuning.json")
		Log.error(E_TUNING_OUT_OF_RANGE, "res://config/tuning.json 不是合法的 JSON 对象，使用默认值")
		valid = false
		return valid
	var data: Dictionary = parsed
	for key in SPEC.keys():
		var kind: String = SPEC[key][0]
		if not data.has(key):
			missing_keys.append(key)
			Log.warn(E_TUNING_MISSING_KEY, "%s 使用默认值" % key)
			if REQUIRED_RANGES.has(key):
				_mark_invalid(key)
				Log.error(E_TUNING_OUT_OF_RANGE, "配置缺失：%s" % key)
			continue
		var normalized: Variant = _normalize(kind, data[key])
		if normalized == null:
			Log.error(E_TUNING_OUT_OF_RANGE, "%s=%s 不满足类型或范围约束" % [key, str(data[key])])
			_mark_invalid(key)
			continue
		if REQUIRED_RANGES.has(key) and not _in_range(key, normalized):
			Log.error(E_TUNING_OUT_OF_RANGE, "%s=%s 不满足类型或范围约束" % [key, str(normalized)])
			_mark_invalid(key)
			continue
		values[key] = normalized
	if not invalid_keys.is_empty():
		valid = false
	return valid


func is_valid() -> bool:
	return valid


func has_key(key: String) -> bool:
	return values.has(key)


func get_value(key: String, default_value: Variant = null) -> Variant:
	if values.has(key):
		return values[key]
	return default_value


func first_invalid_key() -> String:
	if invalid_keys.is_empty():
		return ""
	return invalid_keys[0]


func get_all() -> Dictionary:
	return values.duplicate(true)


func _read_config() -> Variant:
	if not FileAccess.file_exists(CONFIG_PATH):
		return null
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	if text.strip_edges() == "":
		return null
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return null
	return parser.data


func _normalize(kind: String, raw: Variant) -> Variant:
	match kind:
		"int":
			if typeof(raw) == TYPE_INT:
				return int(raw)
			if typeof(raw) == TYPE_FLOAT:
				var number: float = float(raw)
				if is_finite(number) and is_equal_approx(number, round(number)):
					return int(round(number))
			return null
		"float":
			if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
				return float(raw)
			return null
		"string":
			if typeof(raw) == TYPE_STRING:
				return String(raw)
			return null
	return null


func _in_range(key: String, value: Variant) -> bool:
	var bounds: Array = REQUIRED_RANGES[key]
	var low: Variant = bounds[0]
	var high: Variant = bounds[1]
	var number: float = float(value)
	if low != null and number < float(low):
		return false
	if high != null and number > float(high):
		return false
	return true


func _mark_invalid(key: String) -> void:
	if not invalid_keys.has(key):
		invalid_keys.append(key)
