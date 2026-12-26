extends Node
## Application shell: owns the title/playing/paused/game-over/victory machine,
## routes confirm / pause / restart input and presents HUD + overlay.

const InputSetup = preload("res://scripts/input_setup.gd")
const GAME_SCENE := preload("res://scenes/game.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const OVERLAY_SCENE := preload("res://scenes/ui/overlay.tscn")

var state := "title"
var game = null
var hud = null
var overlay = null
var ui_layer: CanvasLayer
var best_score := 0

func _ready() -> void:
	InputSetup.ensure()
	game = GAME_SCENE.instantiate()
	game.name = "Game"
	add_child(game)
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	ui_layer.layer = 10
	add_child(ui_layer)
	hud = HUD_SCENE.instantiate()
	hud.name = "HUD"
	hud.game = game
	hud.best_score = best_score
	ui_layer.add_child(hud)
	overlay = OVERLAY_SCENE.instantiate()
	overlay.name = "Overlay"
	overlay.game = game
	ui_layer.add_child(overlay)
	game.defeat.connect(_on_defeat)
	game.victory.connect(_on_victory)
	game.score_changed.connect(_on_score_changed)
	_set_state("title")

func _set_state(new_state: String) -> void:
	state = new_state
	if game != null:
		game.state = new_state
		if new_state == "title":
			game.reset()
		if new_state == "game_over" or new_state == "victory":
			best_score = maxi(best_score, game.score)
	if hud != null:
		hud.best_score = best_score
		hud.queue_redraw()
	if overlay != null:
		overlay.set_screen(new_state)

func start_run() -> void:
	game.reset()
	_set_state("playing")
	game.play_sfx("start")

func _on_defeat() -> void:
	_set_state("game_over")

func _on_victory() -> void:
	_set_state("victory")

func _on_score_changed(value: int) -> void:
	if value > best_score:
		best_score = value
		if hud != null:
			hud.best_score = best_score

func _handle_confirm() -> void:
	match state:
		"title", "game_over", "victory":
			start_run()
		"paused":
			_set_state("playing")
			game.play_sfx("pause")

func _handle_pause() -> void:
	match state:
		"playing":
			_set_state("paused")
			game.play_sfx("pause")
		"paused":
			_set_state("playing")
			game.play_sfx("pause")
		"game_over", "victory":
			_set_state("title")
			game.play_sfx("pause")

func _handle_restart() -> void:
	if state == "paused" or state == "game_over" or state == "victory":
		start_run()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	if not event.pressed or event.echo:
		return
	if event.is_action_pressed("pause"):
		_handle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm"):
		_handle_confirm()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart"):
		_handle_restart()
		get_viewport().set_input_as_handled()
