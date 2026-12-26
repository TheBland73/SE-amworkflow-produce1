extends Node
## Global log service: every record is one line written to
## user://logs/game.log and mirrored to stdout in headless mode.

const LOG_DIR := "user://logs"
const LOG_PATH := "user://logs/game.log"

var last_error_code: String = ""
var last_error_detail: String = ""


func info(message: String) -> void:
	_write("[INFO] " + message)


func warn(code: String, detail: String = "") -> void:
	_write(_format("WARN", code, detail))


func error(code: String, detail: String = "") -> void:
	last_error_code = code
	last_error_detail = detail
	_write(_format("ERROR", code, detail))


func _format(level: String, code: String, detail: String) -> String:
	var line := "[%s] %s" % [level, code]
	if detail != "":
		line += " " + detail
	return line


func _ensure_dir() -> void:
	if not DirAccess.dir_exists_absolute(LOG_DIR):
		DirAccess.make_dir_recursive_absolute(LOG_DIR)


func _write(line: String) -> void:
	_ensure_dir()
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line(line)
		file.flush()
		file.close()
	if _is_headless():
		print(line)


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless" or OS.has_feature("headless")
