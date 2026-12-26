extends Node
## Bootstrap for the acceptance harness.
## verifies run as the current scene, which is replaced when Flow switches to
## Title. The actual test logic lives in runner.gd and is attached directly to
## the SceneTree root so it survives every scene change (Title/Level/Result).


func _ready() -> void:
	var runner: Node = load("res://tests/runner.gd").new()
	runner.name = "HarnessRunner"
	get_tree().root.add_child.call_deferred(runner)
