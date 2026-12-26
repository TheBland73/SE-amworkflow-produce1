extends SceneTree
## Windowed companion capture pass. Drives the real EMBERLINE runtime through
## title, action, pause, all three boss phases, victory and game over, then
## saves the rendered root viewport (not a synthetic/offline image).
## Framing positions for the Act I/II beauty shots are staged through the
## public runtime state; no rendered pixel is painted by this script.

const ACTIONS := ["move_left", "move_right", "aim_up", "aim_down", "jump", "shoot", "pause", "confirm", "restart"]
var main = null
var out_dir := ""
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func process_frames(count: int) -> void:
	for i in range(count):
		await process_frame

func release_actions() -> void:
	for action_name in ACTIONS:
		Input.action_release(action_name)

func tap_key(keycode: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.physical_keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	await process_frames(2)
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	await process_frames(2)

func snapshot(label: String, filename: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path := out_dir.path_join(filename)
	var err: Error = img.save_png(path)
	if err != OK:
		failures += 1
		print("[SHOT-ERROR] %s err=%d" % [filename, err])
		return
	var g = main.game
	var p = g.player
	var telemetry := "state=%s lives=%d score=%d section=%d player=(%.1f,%.1f) camera=(%.1f,%.1f) player_shots=%d enemy_bullets=%d" % [main.state, g.lives, g.score, g.section, p.global_position.x, p.global_position.y, g.camera.position.x, g.camera.position.y, p.total_shots, _enemy_bullet_count()]
	if g.boss != null and is_instance_valid(g.boss):
		telemetry += " boss=(phase=%d hp=%d volleys=%d rings=%d spirals=%d)" % [g.boss.phase, g.boss.hp, g.boss.volley_count, g.boss.ring_count, g.boss.spiral_count]
	print("[SHOT] %s %dx%d bytes=%d %s | %s" % [filename, img.get_width(), img.get_height(), FileAccess.get_file_as_bytes(path).size(), label, telemetry])

func _enemy_bullet_count() -> int:
	var count := 0
	for b in main.game.projectiles:
		if is_instance_valid(b) and b.team == "enemy":
			count += 1
	return count

func spawn_hits(target, count: int) -> void:
	for i in range(count):
		var b = main.game.spawn_player_bullet(target.global_position, Vector2.RIGHT, 1, 800.0, 1.0)
		if b == null:
			failures += 1
			print("[SHOT-ERROR] could not create staging hit %d" % i)
			return
	await frames(3)

func _run() -> void:
	out_dir = ProjectSettings.globalize_path("res://").path_join("../../screenshots").simplify_path()
	var mk := DirAccess.make_dir_recursive_absolute(out_dir)
	print("== EMBERLINE windowed capture pass ==")
	print("engine=%s display=%s renderer=%s output=%s mkdir=%d" % [Engine.get_version_info()["string"], DisplayServer.get_name(), RenderingServer.get_video_adapter_name(), out_dir, mk])
	root.size = Vector2i(1280, 720)
	await process_frames(2)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frames(16)
	await snapshot("title screen", "01_title.png")

	await tap_key(KEY_ENTER)
	await frames(6)
	# Act I: actual right+jump+shoot inputs from a fresh run.
	Input.action_press("move_right")
	Input.action_press("shoot")
	await frames(26)
	Input.action_press("jump")
	await frames(12)
	Input.action_release("jump")
	await snapshot("Act I live input: right + jump + shoot", "02_act1_action.png")
	release_actions()
	await frames(4)
	# Same run, staged viewing position on the ground near turret and diver.
	var player = main.game.player
	player.invulnerable = 999.0
	player.global_position = Vector2(690.0, 580.0)
	player.velocity = Vector2.ZERO
	await frames(30)
	Input.action_press("move_right")
	Input.action_press("shoot")
	Input.action_press("aim_up")
	await frames(24)
	await snapshot("Act I staged framing: diagonal fire toward turret/diver", "03_act1_aimed.png")
	release_actions()
	await frames(2)

	# Act II: same runtime, staged at the Foundry Deep checkpoint.
	player.invulnerable = 999.0
	player.global_position = Vector2(2760.0, 560.0)
	player.velocity = Vector2.ZERO
	await frames(34)
	Input.action_press("move_right")
	Input.action_press("shoot")
	await frames(30)
	await snapshot("Act II Foundry Deep: running fire near patrol/turret", "04_act2_foundry.png")
	release_actions()
	await frames(4)
	await tap_key(KEY_P)
	await process_frames(10)
	await snapshot("pause card over frozen Foundry scene", "05_paused.png")
	await tap_key(KEY_P)
	await frames(5)

	# Boss arena from a clean run; real J shots damage the real boss.
	release_actions()
	main.start_run()
	await frames(6)
	player = main.game.player
	player.invulnerable = 999.0
	player.global_position = Vector2(4500.0, 580.0)
	player.velocity = Vector2.ZERO
	await frames(8)
	player.global_position = Vector2(4700.0, 580.0)
	player.velocity = Vector2.ZERO
	await frames(5)
	Input.action_press("shoot")
	await frames(96)
	await snapshot("Furnace Warden phase 1: live shots + ash fan", "06_boss_phase1.png")
	Input.action_release("shoot")
	var boss = main.game.boss
	if boss != null and is_instance_valid(boss):
		await spawn_hits(boss, boss.hp)
		await frames(92)
	Input.action_press("shoot")
	await frames(60)
	await snapshot("Furnace Warden phase 2: aimed pairs + prism ring", "07_boss_phase2.png")
	Input.action_release("shoot")
	if boss != null and is_instance_valid(boss):
		await spawn_hits(boss, boss.hp)
		await frames(92)
	Input.action_press("shoot")
	await frames(82)
	await snapshot("Furnace Warden phase 3: overdrive fan + spirals", "08_boss_phase3.png")
	Input.action_release("shoot")
	if boss != null and is_instance_valid(boss):
		await spawn_hits(boss, boss.hp)
	await process_frames(30)
	await snapshot("victory report card", "09_victory.png")
	release_actions()

	# Defeat card from a fresh Enter-started run through the real hit path.
	await tap_key(KEY_ENTER)
	await frames(8)
	player = main.game.player
	for i in range(3):
		await frames(3)
		player.invulnerable = 0.0
		player.take_hit(player.global_position + Vector2(0.0, -20.0))
		await process_frames(4)
	await process_frames(20)
	await snapshot("game over card after three real hits", "10_game_over.png")
	release_actions()
	main.game.shutdown_audio()
	main.queue_free()
	await process_frames(12)
	OS.delay_msec(250)
	await process_frames(4)
	print("== CAPTURE RESULT failures=%d ==" % failures)
	quit(1 if failures > 0 else 0)
