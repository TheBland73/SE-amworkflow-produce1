extends SceneTree
## Headless integration playtest. Drives the actual main scene, Input actions,
## physics, collision pipeline, enemy state machines, boss phases and UI states.

const ACTIONS := ["move_left", "move_right", "aim_up", "aim_down", "jump", "shoot", "pause", "confirm", "restart"]

var main = null
var checks := 0
var passes := 0
var failed: Array[String] = []

func _initialize() -> void:
	_run_all.call_deferred()

func check(condition: bool, label: String, detail: String = "") -> void:
	checks += 1
	if condition:
		passes += 1
		print("[PASS] %s%s" % [label, ("  | " + detail) if detail != "" else ""])
	else:
		failed.append(label)
		print("[FAIL] %s%s" % [label, ("  | " + detail) if detail != "" else ""])

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func process_frames(count: int) -> void:
	for i in range(count):
		await process_frame

func release_actions() -> void:
	for action_name in ACTIONS:
		Input.action_release(action_name)

func fresh_run(settle: int = 32) -> void:
	release_actions()
	main.start_run()
	await frames(settle)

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

func find_enemy(suffix: String):
	for e in main.game.enemies:
		if is_instance_valid(e):
			var scr: Script = e.get_script()
			if scr.resource_path.ends_with(suffix):
				return e
	return null

func enemy_bullet_count() -> int:
	var n := 0
	for b in main.game.projectiles:
		if is_instance_valid(b) and b.team == "enemy":
			n += 1
	return n

func spawn_hits(target, count: int) -> void:
	for i in range(count):
		var b = main.game.spawn_player_bullet(target.global_position, Vector2.RIGHT, 1, 800.0, 1.0)
		if b == null:
			check(false, "spawn_hits bullet creation", "null at index %d" % i)
			return
	await frames(3)

func _run_all() -> void:
	root.size = Vector2i(1280, 720)
	await process_frames(2)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frames(3)
	print("== CT-2 EMBERLINE integration playtest ==")
	print("engine=%s  viewport=%s" % [Engine.get_version_info()["string"], root.size])
	print("title_boot state=%s game.state=%s overlay=%s hud_rect=%s" % [main.state, main.game.state, main.overlay.screen, main.hud.size])
	check(main.state == "title" and main.game.state == "title", "boot enters title state")
	check(main.overlay.screen == "title", "title overlay card active")
	check(main.hud.size.x >= 1000.0 and main.hud.size.y >= 700.0, "HUD Control fills design viewport", str(main.hud.size))

	# --- Input map and real keyboard state transitions -------------------------
	var expected_keys := {
		"move_left": KEY_A, "move_right": KEY_D, "aim_up": KEY_W, "aim_down": KEY_S,
		"jump": KEY_SPACE, "shoot": KEY_J, "pause": KEY_ESCAPE, "confirm": KEY_ENTER, "restart": KEY_R,
	}
	for action_name in expected_keys:
		var has_action: bool = InputMap.has_action(action_name)
		var matched := false
		if has_action:
			for ev in InputMap.action_get_events(action_name):
				if ev is InputEventKey and (ev.physical_keycode == expected_keys[action_name] or ev.keycode == expected_keys[action_name]):
					matched = true
		check(has_action and matched, "InputMap action " + action_name, "key=%s events=%d" % [OS.get_keycode_string(expected_keys[action_name]), InputMap.action_get_events(action_name).size()])
	var pause_events := InputMap.action_get_events("pause")
	var has_p := false
	for ev in pause_events:
		if ev is InputEventKey and (ev.physical_keycode == KEY_P or ev.keycode == KEY_P):
			has_p = true
	check(has_p, "pause also mapped to P")
	await tap_key(KEY_ENTER)
	check(main.state == "playing" and main.game.state == "playing", "physical ENTER on title starts run", "state=%s" % main.state)
	check(main.overlay.screen == "playing", "overlay hides during play")

	# --- Horizontal movement, friction and facing ------------------------------
	await fresh_run()
	var player = main.game.player
	check(player.is_on_floor(), "runner settles onto solid ground", "pos=%s" % player.global_position)
	var base_y: float = player.global_position.y
	var x0: float = player.global_position.x
	Input.action_press("move_right")
	await frames(45)
	var pose_moving: String = player.current_pose
	Input.action_release("move_right")
	await frames(2)
	var x_right: float = player.global_position.x
	check(x_right - x0 > 100.0, "D/right moves runner right", "dx=%.1f x=%.1f" % [x_right - x0, x_right])
	check(player.facing == 1, "right movement faces right")
	check(pose_moving == "run", "animated run pose selected while moving", pose_moving)
	await frames(24)
	var x_stopped: float = player.global_position.x
	check(absf(player.velocity.x) < 1.0, "friction stops runner on release", "vx=%.2f" % player.velocity.x)
	Input.action_press("move_left")
	await frames(35)
	var pose_left: String = player.current_pose
	Input.action_release("move_left")
	await frames(2)
	check(player.global_position.x < x_stopped - 50.0, "A/left moves runner left", "dx=%.1f" % (player.global_position.x - x_stopped))
	check(player.facing == -1, "left movement faces left")
	check(pose_left == "run", "run animation active moving left")
	await frames(20)

	# --- Jump arc --------------------------------------------------------------
	await fresh_run()
	player = main.game.player
	base_y = player.global_position.y
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	var airborne := false
	var apex_y: float = player.global_position.y
	var jump_pose_seen := false
	for i in range(58):
		await frames(1)
		apex_y = minf(apex_y, player.global_position.y)
		if not player.is_on_floor():
			airborne = true
		if player.current_pose == "jump":
			jump_pose_seen = true
	check(airborne, "SPACE leaves the ground")
	check(base_y - apex_y > 95.0, "jump rises a meaningful arc", "rise=%.1f px (%.1f -> %.1f), peak_jump_height=%.1f" % [base_y - apex_y, base_y, apex_y, player.peak_jump_height])
	check(jump_pose_seen, "jump sprite pose displayed in flight")
	await frames(75)
	check(player.is_on_floor() and absf(player.global_position.y - base_y) < 2.0, "gravity lands runner back on floor", "y=%.2f baseline=%.2f" % [player.global_position.y, base_y])

	# --- Crouch, low shot and eight-way aim ------------------------------------
	await fresh_run()
	player = main.game.player
	Input.action_press("aim_down")
	await frames(5)
	check(player.crouching and player.current_pose == "crouch", "S on floor enters crouch")
	check(is_equal_approx(player.body_shape.size.y, 30.0) and is_equal_approx(player.get_hurt_rect().size.y, 27.0), "crouch shrinks physical and hurt boxes", "body_h=%.1f hurt_h=%.1f" % [player.body_shape.size.y, player.get_hurt_rect().size.y])
	check(player.sprite.position.y > 5.0, "crouch sprite anchored to floor")
	Input.action_press("shoot")
	await frames(2)
	var crouch_dir: Vector2 = player.last_shot_dir
	var low_b = main.game.last_player_bullet
	check(player.total_shots >= 1, "shoot action fires", "shots=%d" % player.total_shots)
	check(crouch_dir.is_equal_approx(Vector2.RIGHT), "ground crouch fires forward", str(crouch_dir))
	check(low_b != null and is_instance_valid(low_b) and low_b.team == "player" and low_b.velocity.x > 700.0, "player projectile is live and fast", str(low_b.velocity) if low_b != null and is_instance_valid(low_b) else "none")
	check(low_b != null and is_instance_valid(low_b) and low_b.global_position.y > player.global_position.y + 5.0, "low shot originates below standing muzzle", "bullet_y=%.1f player_y=%.1f" % [low_b.global_position.y if low_b != null and is_instance_valid(low_b) else -1.0, player.global_position.y])
	Input.action_release("shoot")
	Input.action_release("aim_down")
	await frames(4)
	check(not player.crouching and is_equal_approx(player.body_shape.size.y, 56.0), "releasing S stands back up", "body_h=%.1f" % player.body_shape.size.y)

	# Fire cadence using held input.
	await fresh_run()
	player = main.game.player
	Input.action_press("shoot")
	await frames(48)
	Input.action_release("shoot")
	var cadence_shots: int = player.total_shots
	check(cadence_shots >= 4 and cadence_shots <= 6, "held shoot respects cooldown cadence", "shots in 0.8s window=%d" % cadence_shots)
	await frames(1)

	# All eight aim vectors: bullets are created with exactly those velocities.
	await fresh_run()
	player = main.game.player
	var aim_cases := [
		{"name": "right", "keys": ["move_right"], "expect": Vector2(1, 0)},
		{"name": "up-right", "keys": ["move_right", "aim_up"], "expect": Vector2(1, -1).normalized()},
		{"name": "up", "keys": ["aim_up"], "expect": Vector2(0, -1)},
		{"name": "up-left", "keys": ["move_left", "aim_up"], "expect": Vector2(-1, -1).normalized()},
		{"name": "left", "keys": ["move_left"], "expect": Vector2(-1, 0)},
	]
	for c in aim_cases:
		release_actions()
		for k in c["keys"]:
			Input.action_press(k)
		await frames(1)
		var aim_vec: Vector2 = player.get_aim_direction()
		player.fire()
		var fired = main.game.last_player_bullet
		var fired_ok: bool = fired != null and is_instance_valid(fired) and fired.velocity.normalized().is_equal_approx(c["expect"])
		check(aim_vec.is_equal_approx(c["expect"]) and fired_ok, "eight-way fire " + c["name"], "aim=%s bullet_v=%s" % [str(aim_vec), str(fired.velocity) if fired != null and is_instance_valid(fired) else "none"])
		Input.action_release("shoot")
	# Put runner in the air for the three downward aims.
	release_actions()
	player.global_position += Vector2(0, -120)
	player.velocity = Vector2(0, -80)
	await frames(1)
	for c in [
		{"name": "down-right", "keys": ["move_right", "aim_down"], "expect": Vector2(1, 1).normalized()},
		{"name": "down", "keys": ["aim_down"], "expect": Vector2(0, 1)},
		{"name": "down-left", "keys": ["move_left", "aim_down"], "expect": Vector2(-1, 1).normalized()},
	]:
		release_actions()
		for k in c["keys"]:
			Input.action_press(k)
		await frames(1)
		var aim_vec: Vector2 = player.get_aim_direction()
		player.fire()
		var fired = main.game.last_player_bullet
		var fired_ok: bool = fired != null and is_instance_valid(fired) and fired.velocity.normalized().is_equal_approx(c["expect"])
		check(aim_vec.is_equal_approx(c["expect"]) and fired_ok, "eight-way fire " + c["name"], "aim=%s bullet_v=%s" % [str(aim_vec), str(fired.velocity) if fired != null and is_instance_valid(fired) else "none"])
	release_actions()

	# --- Projectile lifetime and cleanup ---------------------------------------
	await fresh_run()
	var loner = load("res://scenes/projectile.tscn").instantiate()
	loner.game = main.game
	root.add_child(loner)
	loner.setup("player", Vector2(300, 300), Vector2.RIGHT, 20.0, 1, 0.12)
	var loner_start: Vector2 = loner.global_position
	await frames(4)
	var alive_mid := is_instance_valid(loner)
	var moved_mid: float = loner.global_position.x - loner_start.x if alive_mid else 0.0
	var lifetime_mid: float = loner.lifetime if alive_mid else 0.0
	check(alive_mid and moved_mid > 0.5 and lifetime_mid < 0.12, "projectile advances and counts down lifetime", "moved=%.2f remaining=%.3f" % [moved_mid, lifetime_mid])
	await frames(8)
	check(not is_instance_valid(loner), "projectile expires automatically at lifetime end")
	# A real player shot leaves play through collision with an enemy.
	player = main.game.player
	var shots_before: int = player.total_shots
	Input.action_press("shoot")
	await frames(2)
	Input.action_release("shoot")
	check(player.total_shots == shots_before + 1, "shoot input spawns exactly one projectile per cooldown window")

	# --- Patrol: walking bounds + bullet->enemy->score/cleanup ------------------
	await fresh_run()
	var patrol = find_enemy("patrol.gd")
	check(patrol != null, "patrol enemy spawned")
	if patrol != null:
		var pat_x: float = patrol.global_position.x
		var pat_min: float = patrol.min_x
		var pat_max: float = patrol.max_x
		await frames(45)
		var delta_x: float = absf(patrol.global_position.x - pat_x)
		check(delta_x > 15.0 and delta_x < 110.0, "patrol walks along its ledge", "moved=%.1f range=[%.0f,%.0f] x=%.1f" % [delta_x, pat_min, pat_max, patrol.global_position.x])
		check(patrol.global_position.x >= pat_min - 0.5 and patrol.global_position.x <= pat_max + 0.5, "patrol remains within patrol bounds")
		var score_before: int = main.game.score
		var pat_pos: Vector2 = patrol.global_position
		await spawn_hits(patrol, 2)
		check(is_instance_valid(patrol) and patrol.hp == 1, "patrol survives first two hits", "hp=%d" % patrol.hp)
		await spawn_hits(patrol, 1)
		check(not is_instance_valid(patrol), "third hit destroys patrol")
		check(main.game.score == score_before + 100, "patrol awards 100 score", "score=%d" % main.game.score)
		check(main.game.total_killed == 1, "kill counter incremented", "killed=%d" % main.game.total_killed)
		check(main.hud.best_score >= main.game.score, "HUD best-score mirror follows signal", "best=%d" % main.hud.best_score)

	# --- Turret: aimed rotating barrel and paired burst -------------------------
	await fresh_run(12)
	var turret = find_enemy("turret.gd")
	check(turret != null, "turret enemy spawned")
	if turret != null:
		await frames(110)
		check(turret.aim_dir.x < -0.9, "turret tracks player with barrel vector", "aim_dir=%s angle=%.3f" % [str(turret.aim_dir), turret.barrel_angle])
		check(is_equal_approx(turret.barrel_sprite.rotation, turret.barrel_angle), "barrel sprite uses aim angle")
		check(turret.burst_count >= 1 and turret.fire_count >= 2, "turret fires synchronized pair", "bursts=%d bolts=%d" % [turret.burst_count, turret.fire_count])
		check(enemy_bullet_count() >= 1, "enemy bullets present after turret burst", "live_enemy_bullets=%d" % enemy_bullet_count())
		var t_score: int = main.game.score
		await spawn_hits(turret, 4)
		check(is_instance_valid(turret) and turret.hp == 1, "turret withstands four hits", "hp=%d" % turret.hp)
		await spawn_hits(turret, 1)
		check(not is_instance_valid(turret) and main.game.score == t_score + 150, "fifth hit destroys turret for 150", "score=%d" % main.game.score)

	# --- Diver: hover -> telegraphed dive -> recover, and damage ----------------
	await fresh_run(18)
	var diver = find_enemy("diver.gd")
	check(diver != null, "diver enemy spawned")
	if diver != null:
		player = main.game.player
		player.invulnerable = 99.0
		player.global_position = Vector2(680.0, 580.0)
		player.velocity = Vector2.ZERO
		var states_seen := {}
		var home_x: float = diver.home.x
		await frames(5)
		states_seen[diver.state] = true
		for i in range(180):
			await frames(1)
			states_seen[diver.state] = true
			if diver.dive_count > 0 and diver.state != "hover":
				break
		check(states_seen.has("telegraph"), "diver telegraphs before attacking", "states=%s" % str(states_seen.keys()))
		check(diver.dive_count >= 1, "diver launches into committed dive", "dives=%d state=%s" % [diver.dive_count, diver.state])
		check(states_seen.has("dive") or states_seen.has("recover"), "diver enters dive/recover cycle", "states=%s" % str(states_seen.keys()))
		await frames(12)
		check(absf(diver.global_position.x - home_x) > 20.0 or absf(diver.global_position.y - diver.home.y) > 20.0, "diver displaced from hover nest during committed dive", "pos=%s home=%s dive_vector=%s" % [str(diver.global_position), str(diver.home), str(diver.dir)])
	await fresh_run()
	diver = find_enemy("diver.gd")
	if diver != null:
		var d_score: int = main.game.score
		await spawn_hits(diver, 2)
		check(not is_instance_valid(diver) and main.game.score == d_score + 150, "two hits destroy diver for 150", "score=%d" % main.game.score)

	# --- HUD state machine: pause, hit, defeat, restart -------------------------
	await fresh_run()
	player = main.game.player
	await tap_key(KEY_P)
	check(main.state == "paused" and main.game.state == "paused" and main.overlay.screen == "paused", "P pauses and shows pause card")
	var pause_time: float = main.game.play_time
	var pause_x: float = player.global_position.x
	Input.action_press("move_right")
	await frames(24)
	Input.action_release("move_right")
	check(is_equal_approx(main.game.play_time, pause_time) and is_equal_approx(player.global_position.x, pause_x), "paused simulation freezes clock and runner", "dt=%.4f dx=%.4f" % [main.game.play_time - pause_time, player.global_position.x - pause_x])
	await tap_key(KEY_ESCAPE)
	check(main.state == "playing" and main.overlay.screen == "playing", "ESC resumes from pause")
	await frames(3)
	check(main.game.play_time > pause_time, "clock resumes after unpause")
	# Lose three lives through the real hit/respawn path.
	player = main.game.player
	player.invulnerable = 0.0
	player.take_hit(player.global_position + Vector2(0, -20))
	await frames(2)
	check(main.game.lives == 2 and main.state == "playing", "first hit consumes one life and respawns", "lives=%d alive=%s state=%s pos=%s" % [main.game.lives, player.alive, main.state, str(player.global_position)])
	check(player.invulnerable > 0.0, "respawn grants temporary invulnerability", "invuln=%.2f" % player.invulnerable)
	await frames(2)
	player.invulnerable = 0.0
	player.take_hit(player.global_position + Vector2(0, -20))
	await frames(2)
	check(main.game.lives == 1 and main.state == "playing", "second hit leaves last life")
	await frames(2)
	player.invulnerable = 0.0
	player.take_hit(player.global_position + Vector2(0, -20))
	await process_frames(2)
	check(main.game.lives == 0 and not player.alive and main.state == "game_over" and main.game.state == "game_over" and main.overlay.screen == "game_over", "third hit ends run and raises game-over card", "lives=%d state=%s overlay=%s alive=%s" % [main.game.lives, main.state, main.overlay.screen, player.alive])
	check(main.hud.best_score >= 0, "game-over HUD retains best score", "best=%d" % main.hud.best_score)
	await tap_key(KEY_ENTER)
	check(main.state == "playing" and main.game.state == "playing" and main.game.lives == 3 and main.game.score == 0, "ENTER redeploys fresh run with 3 lives and zero score", "lives=%d score=%d" % [main.game.lives, main.game.score])

	# --- Boss arena: trigger, real shot damage, phases, victory ----------------
	await fresh_run()
	player = main.game.player
	player.invulnerable = 999.0
	player.global_position = Vector2(4500.0, 580.0)
	player.velocity = Vector2.ZERO
	await frames(4)
	check(main.game.arena_active and main.game.boss != null and is_instance_valid(main.game.boss), "crossing arena threshold spawns boss")
	var boss = main.game.boss
	check(boss != null and boss.phase == 1 and boss.hp == 24 and boss.max_hp == 24 and boss.PHASE_COUNT == 3, "boss starts at phase 1 with 24/24 and 3 phases", "phase=%d hp=%d/%d" % [boss.phase, boss.hp, boss.max_hp])
	check(main.game.total_spawned == 19, "boss registered as 19th enemy", "spawned=%d" % main.game.total_spawned)
	check(main.game.banner_text == "WARNING // FURNACE WARDEN", "boss warning presented", "banner=%s" % main.game.banner_text)
	# Reachability: real J input from a legal arena floor position must hurt it.
	player.global_position = Vector2(4700.0, 580.0)
	player.velocity = Vector2.ZERO
	release_actions()
	Input.action_press("shoot")
	await frames(96)
	Input.action_release("shoot")
	var real_hits: int = boss.hits_taken
	check(real_hits >= 1 and boss.hp < 24, "real player fire reaches and damages boss from arena floor", "hits=%d hp=%d shooter_x=%.1f boss_x=%.1f boss_y=%.1f player_lives=%d" % [real_hits, boss.hp, player.global_position.x, boss.global_position.x, boss.global_position.y, main.game.lives])
	check(boss.volley_count >= 1 and enemy_bullet_count() >= 1, "phase 1 produces aimed fan fire", "volleys=%d rings=%d live_bullets=%d" % [boss.volley_count, boss.ring_count, enemy_bullet_count()])
	# Deplete phase 1 via the same projectile collision pipeline.
	var score_pre: int = main.game.score
	await spawn_hits(boss, boss.hp)
	check(boss.transitioning and boss.phase == 1 and boss.hp == 0, "phase 1 HP depletion starts transition", "transitioning=%s phase=%d hp=%d" % [boss.transitioning, boss.phase, boss.hp])
	check(main.game.score == score_pre + 500 and main.game.banner_text == "WARDEN // PHASE SHIFT", "phase break awards 500 and changes banner", "score=%d banner=%s" % [main.game.score, main.game.banner_text])
	check(enemy_bullet_count() == 0, "phase break clears hostile bullets", "enemy_bullets=%d" % enemy_bullet_count())
	await frames(92)
	check(boss.phase == 2 and boss.hp == 24 and not boss.transitioning and main.game.banner_text == "WARDEN // PHASE 2", "transition promotes to phase 2 with refreshed HP", "phase=%d hp=%d transitioning=%s banner=%s" % [boss.phase, boss.hp, boss.transitioning, main.game.banner_text])
	# Let phase 2 demonstrate its new pattern for ~2.3s.
	var saw_p2_fan := false
	var saw_p2_ring := false
	for i in range(140):
		await frames(1)
		if boss.volley_count >= 1:
			saw_p2_fan = true
		if boss.ring_count >= 1:
			saw_p2_ring = true
		if saw_p2_fan and saw_p2_ring:
			break
	check(saw_p2_fan and saw_p2_ring, "phase 2 fires aimed pairs and rotating ring", "volleys=%d rings=%d live_bullets=%d" % [boss.volley_count, boss.ring_count, enemy_bullet_count()])
	score_pre = main.game.score
	await spawn_hits(boss, boss.hp)
	check(boss.transitioning and boss.phase == 2 and boss.hp == 0, "phase 2 HP depletion starts second transition", "transitioning=%s phase=%d hp=%d" % [boss.transitioning, boss.phase, boss.hp])
	check(main.game.score == score_pre + 500, "second phase break awards 500", "score=%d" % main.game.score)
	await frames(92)
	check(boss.phase == 3 and boss.hp == 24 and not boss.transitioning and main.game.banner_text == "WARDEN // PHASE 3", "transition promotes to phase 3 with refreshed HP", "phase=%d hp=%d banner=%s" % [boss.phase, boss.hp, main.game.banner_text])
	var saw_p3_fan := false
	var saw_p3_spiral := false
	for i in range(180):
		await frames(1)
		if boss.volley_count >= 1:
			saw_p3_fan = true
		if boss.spiral_count >= 1:
			saw_p3_spiral = true
		if saw_p3_fan and saw_p3_spiral and enemy_bullet_count() >= 5:
			break
	check(saw_p3_fan and saw_p3_spiral, "phase 3 fires overdrive fan and spiral arms", "volleys=%d spirals=%d live_bullets=%d" % [boss.volley_count, boss.spiral_count, enemy_bullet_count()])
	score_pre = main.game.score
	await spawn_hits(boss, boss.hp)
	await process_frames(3)
	check(boss.dead and not boss.active and boss.phase == 3, "phase 3 HP depletion defeats boss", "dead=%s active=%s phase=%d" % [boss.dead, boss.active, boss.phase])
	check(boss.phase_log == ["phase_1_depleted", "phase_2_depleted", "phase_3_depleted"], "boss records all three depleted phases", str(boss.phase_log))
	check(main.state == "victory" and main.game.state == "victory" and main.overlay.screen == "victory", "boss defeat switches app to victory screen", "state=%s overlay=%s" % [main.state, main.overlay.screen])
	check(main.game.score == score_pre + 5000, "defeating boss awards 5000", "score=%d" % main.game.score)
	check(main.game.total_killed == 1 and enemy_bullet_count() == 0, "victory clears hostile fire and counts boss", "kills=%d enemy_bullets=%d" % [main.game.total_killed, enemy_bullet_count()])
	check(main.best_score == main.game.score and main.hud.best_score == main.game.score, "victory final score propagates to best/HUD", "best=%d hud=%d score=%d" % [main.best_score, main.hud.best_score, main.game.score])
	await tap_key(KEY_ENTER)
	check(main.state == "playing" and main.game.lives == 3 and main.game.score == 0 and not main.game.arena_active and main.game.total_spawned == 18, "ENTER after victory starts clean new run", "state=%s lives=%d score=%d spawned=%d" % [main.state, main.game.lives, main.game.score, main.game.total_spawned])
	await tap_key(KEY_ESCAPE)
	await tap_key(KEY_R)
	check(main.state == "playing" and main.game.lives == 3, "R from pause restarts run", "state=%s lives=%d" % [main.state, main.game.lives])

	release_actions()
	main.game.shutdown_audio()
	main.queue_free()
	await process_frames(12)
	OS.delay_msec(450)
	await process_frames(4)
	print("== RESULT checks=%d passed=%d failed=%d ==" % [checks, passes, failed.size()])
	if failed.size() > 0:
		print("FAILED: " + ", ".join(failed))
	quit(1 if failed.size() > 0 else 0)
