extends RefCounted
## Registers every gameplay action at boot. Keeping this in code makes the
## bindings independent of editor-generated input metadata and easy to probe.

const ACTIONS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"aim_up": [KEY_W, KEY_UP],
	"aim_down": [KEY_S, KEY_DOWN],
	"jump": [KEY_SPACE, KEY_K],
	"shoot": [KEY_J, KEY_X],
	"pause": [KEY_ESCAPE, KEY_P],
	"confirm": [KEY_ENTER, KEY_SPACE],
	"restart": [KEY_R],
}

static func ensure() -> void:
	for action_name in ACTIONS:
		if InputMap.has_action(action_name):
			InputMap.erase_action(action_name)
		InputMap.add_action(action_name, 0.2)
		for keycode in ACTIONS[action_name]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			InputMap.action_add_event(action_name, event)
