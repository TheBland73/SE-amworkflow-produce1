extends Node
## Automated acceptance harness for the run-and-gun gameplay loop.
## Run headless with the real engine:
##   godot --headless --path . --fixed-fps 60 res://tests/verify.tscn
## Exit code 0 = all checks passed, 1 = at least one check failed.
## Expected domain-log codes during the run:
##   E_ILLEGAL_TRANSITION (deliberate illegal Title->Result probe)
##   E_SKILL_ON_COOLDOWN (deliberate K press during cooldown)
##   E_RESULT_INPUT_LOCKED (deliberate input probe in Result)
##   E_PICKUP_ALREADY_CONSUMED (deliberate repeated pickup trigger)

var passed: int = 0
var failed: int = 0


func check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("[PASS] %s%s" % [label, (" | " + detail) if detail != "" else ""])
	else:
		failed += 1
		print("[FAIL] %s%s" % [label, (" | " + detail) if detail != "" else ""])


func frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func physics_frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func wait_scene(target_name: String, max_frames: int = 360) -> bool:
	for i in range(max_frames):
		await get_tree().process_frame
		var cs = get_tree().current_scene
		if cs != null and str(cs.name) == target_name:
			await get_tree().process_frame
			await get_tree().process_frame
			return true
	return false


func count_projectiles(lvl: Node, team: String, kind: String = "") -> int:
	var n: int = 0
	for c in lvl._entities.get_children():
		if c.get("team") == null:
			continue
		if str(c.get("team")) != team:
			continue
		if kind != "" and str(c.get("kind")) != kind:
			continue
		if bool(c.get("dead")) or c.is_queued_for_deletion():
			continue
		n += 1
	return n


func find_newest_projectile(lvl: Node, team: String, kind: String = "") -> Node:
	var found: Node = null
	for c in lvl._entities.get_children():
		if c.get("team") == null or str(c.get("team")) != team:
			continue
		if kind != "" and str(c.get("kind")) != kind:
			continue
		if bool(c.get("dead")):
			continue
		found = c
	return found


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var vi: Dictionary = Engine.get_version_info()
	print("=== VERIFY START engine=%s ===" % str(vi.get("string", "?")))
	await frames(2)

	# ---------------- T0: engine + Boot -> Title ----------------
	check(int(vi.get("major", 0)) == 4 and int(vi.get("minor", 0)) == 7, "Engine is Godot 4.7.x", str(vi.get("string", "?")))
	check(Flow.state == Flow.FlowState.Boot, "Harness boot state is Boot", "state=%s" % Flow.state_name())
	check(Flow.request(Flow.FlowState.Playing) == false and Flow.state == Flow.FlowState.Boot, "Illegal Boot->Playing rejected (E_ILLEGAL_TRANSITION)")
	check(Flow.request(Flow.FlowState.Result) == false and Flow.state == Flow.FlowState.Boot, "Illegal Boot->Result rejected")
	check(Flow.request(Flow.FlowState.Title) == true, "Boot->Title accepted", "state=%s" % Flow.state_name())
	var ok_boot_title: bool = await wait_scene("Title")
	check(ok_boot_title and Flow.state == Flow.FlowState.Title, "Boot->Title loads Title scene", "state=%s" % Flow.state_name())
	var title = get_tree().current_scene
	check(title != null and str(title.name) == "Title" and title.has_node("btn_start"), "Title scene with start button loaded")
	check(Flow.request(Flow.FlowState.Result) == false and Flow.state == Flow.FlowState.Title, "Illegal Title->Result rejected (E_ILLEGAL_TRANSITION)")
	check(Flow.request(Flow.FlowState.Boot) == false and Flow.state == Flow.FlowState.Title, "Illegal Title->Boot rejected")

	# ---------------- T1: Title button -> Playing ----------------
	title.btn_start.pressed.emit()
	check(Flow.state == Flow.FlowState.Playing, "Start button requests Playing", "state=%s" % Flow.state_name())
	var ok_play: bool = await wait_scene("Level01")
	check(ok_play, "Title start button loads Level01 scene")
	await frames(3)
	var lvl = get_tree().current_scene
	if lvl == null or str(lvl.name) != "Level01":
		print("[FATAL] level not loaded, abort")
		get_tree().quit(1)
		return
	var player = lvl.player
	check(lvl.total_enemy_count == 4 and lvl.enemy_alive_count == 4, "Level spawns 4 enemies (alive 4)", "total=%d alive=%d" % [lvl.total_enemy_count, lvl.enemy_alive_count])
	check(lvl.melee_enemies.size() == 2 and lvl.ranged_enemies.size() == 2, "2 MeleeCharger + 2 RangedShooter", "melee=%d ranged=%d" % [lvl.melee_enemies.size(), lvl.ranged_enemies.size()])
	check(get_tree().get_nodes_in_group("melee_chargers").size() == 2 and get_tree().get_nodes_in_group("ranged_shooters").size() == 2, "Enemy groups populated")
	check(player != null and str(player.get_script().resource_path) == "res://scripts/entities/player.gd", "Player spawned")
	check(player.max_hp == int(Tuning.get_value("player_max_hp", 5)) and player.hp == player.max_hp, "Player HP from Tuning", "hp=%d/%d" % [player.hp, player.max_hp])
	check(player.speed == float(Tuning.get_value("player_speed", 180.0)), "Player speed from Tuning", "speed=%.1f" % player.speed)
	var st0: Dictionary = lvl.get_status()
	check(str(st0.get("flow", "")) == "Playing" and int(st0.get("kill_count", -1)) == 0 and str(st0.get("hint_text", "x")) == "" and int(st0.get("elapsed_ms", -1)) >= 0, "get_status() Playing with zero kills and empty hint", str(st0))
	check(lvl.pickups.size() == 2 and lvl.pickups[0].heal_amount == int(Tuning.get_value("pickup_heal_amount", 2)) and lvl.pickups[0].pickup_radius == float(Tuning.get_value("pickup_radius", 28.0)) and lvl.pickups[0].pickup_type == str(Tuning.get_value("pickup_type", "heal")), "2 heal pickups configured from Tuning", "amount=%d radius=%.1f" % [lvl.pickups[0].heal_amount, lvl.pickups[0].pickup_radius])

	# ---------------- T2: check_clear rules (external state probes) ----------------
	lvl.enemy_alive_count = 1
	lvl.player_in_goal_zone = false
	var r1: int = lvl.check_clear()
	check(r1 == Flow.FlowState.Playing and lvl.hint_text == "", "check_clear: enemies + not in goal -> Playing, hint empty", "hint='%s'" % lvl.hint_text)
	lvl.enemy_alive_count = 1
	lvl.player_in_goal_zone = true
	var r2: int = lvl.check_clear()
	check(r2 == Flow.FlowState.Playing and lvl.hint_text == "清空敌人后通关", "check_clear: enemies + in goal -> blocked, hint locked", "state=%d hint='%s'" % [r2, lvl.hint_text])
	lvl.enemy_alive_count = 0
	lvl.player_in_goal_zone = false
	var r3: int = lvl.check_clear()
	check(r3 == Flow.FlowState.Playing and lvl.hint_text == "敌人已清，前往终点", "check_clear: cleared + not in goal -> Playing, hint go", "state=%d hint='%s'" % [r3, lvl.hint_text])
	check(lvl.enemy_alive_count == 0, "enemy_alive_count never negative at 0")
	lvl.enemy_alive_count = 4
	lvl.player_in_goal_zone = false
	lvl.check_clear()
	check(lvl.hint_text == "", "hint resets when enemies restored and away from goal", "alive=%d" % lvl.enemy_alive_count)

	# ---------------- T3: movement / gravity / collision via real Input actions ----------------
	await physics_frames(2)
	check(player.on_floor and absf(player.position.y - 468.0) < 0.6, "Spawn rests on ground y=468", "pos=(%.1f,%.1f) on_floor=%s" % [player.position.x, player.position.y, str(player.on_floor)])
	Input.action_press("jump")
	await physics_frames(12)
	Input.action_release("jump")
	var min_y: float = player.position.y
	for i in range(24):
		await physics_frames(1)
		min_y = minf(min_y, player.position.y)
	check(min_y < 380.0, "Space jump rises (gravity arc)", "min_y=%.1f (start 468)" % min_y)
	await physics_frames(100)
	check(player.on_floor and absf(player.position.y - 468.0) < 0.6, "Player lands back on ground after jump", "pos=(%.1f,%.1f)" % [player.position.x, player.position.y])
	var x0: float = player.position.x
	Input.action_press("move_right")
	await physics_frames(25)
	Input.action_release("move_right")
	await physics_frames(2)
	var walked: float = player.position.x - x0
	check(walked > 40.0, "D/move_right walks right", "dx=%.1f px in 25 physics frames" % walked)
	# Drop onto the floating platform at x=1100, top y=372.
	player.position = Vector2(1100.0, 250.0)
	player.vel = Vector2.ZERO
	player.on_floor = false
	var landed_platform: bool = false
	for i in range(36):
		await physics_frames(1)
		if player.on_floor and absf(player.position.y - 372.0) < 0.8:
			landed_platform = true
			break
	check(landed_platform, "Gravity + one-way platform collision lands at top y=372", "pos=(%.1f,%.1f) on_floor=%s" % [player.position.x, player.position.y, str(player.on_floor)])
	player.position = Vector2(120.0, 468.0)
	player.vel = Vector2.ZERO
	player.on_floor = true
	await physics_frames(2)

	# ---------------- T4: ranged enemy aims & fires projectile at player ----------------
	var ranged_ready: bool = false
	for i in range(220):
		await physics_frames(1)
		if int(lvl.ranged_enemies[0].state) == 0 and int(lvl.ranged_enemies[1].state) == 0:
			ranged_ready = true
			break
	check(ranged_ready, "RangedShooters return to Aim state")
	var enemy_before: int = count_projectiles(lvl, "enemy")
	player.position = Vector2(1120.0, 468.0)
	player.vel = Vector2.ZERO
	var saw_ranged_windup: bool = false
	var new_enemy_bullet: Node = null
	for i in range(120):
		await physics_frames(1)
		for s in lvl.ranged_enemies:
			if is_instance_valid(s) and int(s.state) == 1:
				saw_ranged_windup = true
		for c in lvl._entities.get_children():
			if c.get("team") != null and str(c.get("team")) == "enemy" and float(c.get("age")) < 0.25:
				new_enemy_bullet = c
				break
		if new_enemy_bullet != null:
			break
	player.position = Vector2(120.0, 468.0)
	player.vel = Vector2.ZERO
	await physics_frames(1)
	check(saw_ranged_windup, "RangedShooter telegraphs with Windup before firing")
	check(new_enemy_bullet != null and count_projectiles(lvl, "enemy") > enemy_before, "RangedShooter fires an enemy projectile", "enemy_bullets_before=%d" % enemy_before)
	if new_enemy_bullet != null:
		var exp_speed: float = float(Tuning.get_value("projectile_speed", 320.0))
		check(absf(new_enemy_bullet.velocity.length() - exp_speed) < 1.0 and new_enemy_bullet.damage == int(Tuning.get_value("ranged_damage", 1)), "Enemy projectile speed/damage come from Tuning", "speed=%.1f dmg=%d" % [new_enemy_bullet.velocity.length(), new_enemy_bullet.damage])
		check(new_enemy_bullet.velocity.y > 0.0, "Enemy projectile is aimed downward at player's position (player below shooter)", "vel=(%.1f,%.1f)" % [new_enemy_bullet.velocity.x, new_enemy_bullet.velocity.y])
	check(player.hp == player.max_hp, "Player untouched while away from enemy projectiles", "hp=%d" % player.hp)

	# Kill both ranged enemies (direct lethal damage) so melee tests run without cross-fire.
	var hits_before_kills: int = int(Feedback.counts.get("hit", 0))
	for s in lvl.ranged_enemies:
		if is_instance_valid(s) and not s.dead:
			s.take_damage(99)
			await frames(5)
	check(lvl.kill_count == 2 and lvl.enemy_alive_count == 2, "Two RangedShooters killed: kill_count=2 alive=2", "kills=%d alive=%d" % [lvl.kill_count, lvl.enemy_alive_count])
	check(int(Feedback.counts.get("hit", 0)) == hits_before_kills + 2 and str(Feedback.last_payload.get("kind", "")) == "hit", "Kill hits recorded by Feedback (kind=hit)", "hit_events=%d" % (int(Feedback.counts.get("hit", 0)) - hits_before_kills))
	check(str(Feedback.last_payload.get("sound", "")) == "hit" and bool(Feedback.last_payload.get("sfx_played", false)) == true, "Hit SFX requested from AudioBank and played", "sfx=%s played=%s" % [str(Feedback.last_payload.get("sound", "")), str(Feedback.last_payload.get("sfx_played", false))])

	# ---------------- T5: MeleeCharger telegraph -> charge -> contact damage ----------------
	var melee_a = lvl.melee_enemies[0]
	var melee_b = lvl.melee_enemies[1]
	check(melee_a.charge_speed == float(Tuning.get_value("melee_charge_speed", 260.0)) and melee_a.charge_damage == int(Tuning.get_value("melee_damage", 1)) and melee_a.recover_ms == float(Tuning.get_value("melee_recover_ms", 800.0)), "MeleeCharger params from Tuning", "speed=%.1f dmg=%d recover=%.0f" % [melee_a.charge_speed, melee_a.charge_damage, melee_a.recover_ms])
	player.position = Vector2(480.0, 468.0)
	player.vel = Vector2.ZERO
	player.on_floor = true
	var saw_windup: bool = false
	var windup_x: float = 0.0
	var charge_start_x: float = 0.0
	var saw_charge: bool = false
	for i in range(90):
		await physics_frames(1)
		if int(melee_a.state) == 1 and not saw_windup:
			saw_windup = true
			windup_x = melee_a.position.x
		if int(melee_a.state) == 2:
			saw_charge = true
			charge_start_x = melee_a.position.x
			break
	check(saw_windup and saw_charge, "MeleeCharger telegraphs (Windup) then enters Charge", "saw_windup=%s saw_charge=%s" % [str(saw_windup), str(saw_charge)])
	check(absf(charge_start_x - windup_x) < 1.5, "MeleeCharger stays put during its windup telegraph", "windup_x=%.1f charge_start_x=%.1f" % [windup_x, charge_start_x])
	var frames_in_charge: int = 0
	for i in range(80):
		await physics_frames(1)
		if int(melee_a.state) == 2:
			frames_in_charge += 1
		else:
			break
	var charged_dist: float = charge_start_x - melee_a.position.x
	check(charged_dist > 80.0, "MeleeCharger dashes toward player (leftward)", "distance=%.1fpx over %d physics frames" % [charged_dist, frames_in_charge])
	check(int(melee_a.state) == 3 or int(melee_a.state) == 0, "MeleeCharger enters Recover/Idle after charge", "state=%d" % int(melee_a.state))
	player.position = Vector2(120.0, 468.0)
	player.vel = Vector2.ZERO
	# Wait until the charger has fully recovered.
	for i in range(160):
		await physics_frames(1)
		if int(melee_a.state) == 0:
			break
	check(int(melee_a.state) == 0, "MeleeCharger returns to Idle after Recover", "state=%d" % int(melee_a.state))
	# Stand in its path to verify charge collision actually damages the player.
	var hp_before_melee: int = player.hp
	var hurt_before_melee: int = player.hurt_count
	var feedback_hurt_before: int = int(Feedback.counts.get("hurt", 0))
	player.position = Vector2(melee_a.position.x - 64.0, 468.0)
	player.vel = Vector2.ZERO
	player.on_floor = true
	var got_melee_hit: bool = false
	for i in range(200):
		await frames(1)
		if player.hp < hp_before_melee:
			got_melee_hit = true
			break
	player.position = Vector2(120.0, 468.0)
	player.vel = Vector2.ZERO
	player.on_floor = true
	check(got_melee_hit, "MeleeCharger collision damages the player", "hp %d -> %d, hurt_count %d -> %d" % [hp_before_melee, player.hp, hurt_before_melee, player.hurt_count])
	check(player.hp == hp_before_melee - int(Tuning.get_value("melee_damage", 1)) and player.hurt_count == hurt_before_melee + 1, "Melee damage equals Tuning melee_damage", "hp=%d hurt_count=%d" % [player.hp, player.hurt_count])
	check(player.invuln_ms > 0.0 and int(Feedback.counts.get("hurt", 0)) == feedback_hurt_before + 1, "Hurt applies invulnerability frames and Feedback hurt event", "invuln_ms=%.0f hurt_events+%d" % [player.invuln_ms, int(Feedback.counts.get("hurt", 0)) - feedback_hurt_before])
	check(get_tree().paused and str(Feedback.last_payload.get("kind", "")) == "hurt" and bool(Feedback.last_payload.get("sfx_played", false)), "Hurt triggers hitstop pause + hurt SFX played", "paused=%s payload=%s" % [str(get_tree().paused), str(Feedback.last_payload)])
	check(int(Feedback.last_payload.get("hitstop_frames", 0)) == int(Tuning.get_value("hitstop_frames", 3)) and int(Feedback.last_payload.get("flash_duration_ms", 0)) == int(Tuning.get_value("flash_duration_ms", 100)) and is_equal_approx(float(Feedback.last_payload.get("shake_amplitude", 0.0)), float(Tuning.get_value("shake_amplitude", 4.0))) and int(Feedback.last_payload.get("shake_duration_ms", 0)) == int(Tuning.get_value("shake_duration_ms", 120)), "Hitstop/flash/shake values match Tuning", str(Feedback.last_payload))
	var hp_after_hit: int = player.hp
	var second_hit: bool = player.take_damage(1, player.position.x - 20.0)
	check(second_hit == false and player.hp == hp_after_hit, "Invulnerability frames reject an immediate second hit", "hp stays %d" % player.hp)
	# Let hitstop / flash / shake finish, then verify clean restore.
	await frames(8)
	check(not get_tree().paused and Feedback.hitstop_frames_left == 0, "Hitstop auto-releases; tree unpaused", "paused=%s left=%d" % [str(get_tree().paused), Feedback.hitstop_frames_left])
	check(is_zero_approx(lvl._camera.offset.x) and is_zero_approx(lvl._camera.offset.y) and absf(player.flash_amount) < 0.001, "Camera offset and hurt flash restored after timers", "cam_offset=%s player.flash=%.2f" % [str(lvl._camera.offset), player.flash_amount])

	# ---------------- T6: heal pickup (one-shot, feedback, no hitstop) ----------------
	var pk = lvl.pickups[0]
	var hp_before_heal: int = player.hp
	var expected_heal: int = mini(hp_before_heal + int(Tuning.get_value("pickup_heal_amount", 2)), player.max_hp)
	var pickup_fb_before: int = int(Feedback.counts.get("pickup", 0))
	player.position = Vector2(1250.0, 468.0)
	player.vel = Vector2.ZERO
	var first_pickup: bool = pk.try_pickup(player)
	check(first_pickup == true and pk.pickup_consumed == true, "Heal pickup consumed on first trigger", "hp %d -> %d (expected %d)" % [hp_before_heal, player.hp, expected_heal])
	check(player.hp == expected_heal and player.hp <= player.max_hp, "Heal amount from Tuning, clamped to max HP", "hp=%d/%d" % [player.hp, player.max_hp])
	var hp_after_pickup: int = player.hp
	var repeat_pickup: bool = pk.try_pickup(player)
	check(repeat_pickup == false and player.hp == hp_after_pickup, "Repeated pickup trigger is ignored (E_PICKUP_ALREADY_CONSUMED)", "hp stays %d" % player.hp)
	check(int(Feedback.counts.get("pickup", 0)) == pickup_fb_before + 1 and str(Feedback.last_payload.get("kind", "")) == "pickup" and bool(Feedback.last_payload.get("sfx_played", false)) and not get_tree().paused, "Pickup feedback: flash + SFX, no hitstop", str(Feedback.last_payload))
	check(lvl.toast_text.find("治疗") != -1 and lvl.toast_ms > 0.0 and lvl.toast_total_ms > 0.0, "Pickup HUD toast text + timer armed", "toast='%s' (%.0f ms)" % [lvl.toast_text, lvl.toast_ms])
	player.position = Vector2(120.0, 468.0)
	player.vel = Vector2.ZERO
	await frames(3)
	check(not is_instance_valid(pk), "Consumed pickup node freed after deferred cleanup")
	check(get_tree().get_nodes_in_group("pickups").size() == 0 or lvl.pickups[1].pickup_consumed == false, "Second pickup remains available")

	# ---------------- T7: player normal attack (J) & skill (K) ----------------
	player.position = Vector2(1200.0, 468.0)
	player.vel = Vector2.ZERO
	player.on_floor = true
	player.facing = 1
	await physics_frames(2)
	var hp_b: int = player.hp
	check(hp_b > 0 and player.alive, "Player alive before attack tests", "hp=%d" % hp_b)
	var normal_before: int = count_projectiles(lvl, "player", "normal")
	Input.action_press("attack_normal")
	await physics_frames(3)
	Input.action_release("attack_normal")
	await physics_frames(1)
	var normal_after: int = count_projectiles(lvl, "player", "normal")
	check(normal_after == normal_before + 1, "J spawns exactly one normal projectile", "count %d -> %d" % [normal_before, normal_after])
	var nb = find_newest_projectile(lvl, "player", "normal")
	check(nb != null and nb.damage == int(Tuning.get_value("normal_attack_damage", 2)) and nb.velocity.x > 0.0 and nb.pierce == false, "Normal shot: Tuning damage, flies toward facing, non-piercing", "dmg=%s vel=%s" % [str(nb.damage), str(nb.velocity)] if nb != null else "no bullet")
	check(player.normal_cd_ms > 0.0, "Normal attack enters cooldown", "cd=%.0fms" % player.normal_cd_ms)
	Input.action_press("attack_normal")
	await physics_frames(3)
	Input.action_release("attack_normal")
	await physics_frames(1)
	check(count_projectiles(lvl, "player", "normal") == normal_after, "J during cooldown spawns no extra bullet")
	var skill_cd_ms: float = float(Tuning.get_value("skill_cooldown_ms", 3000))
	check(player.skill_cd_ms <= 0.0, "Skill starts ready (K cooldown 0)")
	Input.action_press("attack_skill")
	await physics_frames(3)
	Input.action_release("attack_skill")
	await physics_frames(1)
	var skill_after: int = count_projectiles(lvl, "player", "skill")
	var sb = find_newest_projectile(lvl, "player", "skill")
	check(skill_after == 1 and sb != null, "K spawns one skill projectile", "count=%d" % skill_after)
	if sb != null:
		check(sb.damage == int(Tuning.get_value("skill_damage", 4)) and sb.pierce == true, "Skill is high-damage piercing shot", "dmg=%d pierce=%s" % [sb.damage, str(sb.pierce)])
		check(is_equal_approx(sb.velocity.length(), float(Tuning.get_value("skill_projectile_speed", 520.0))), "Skill projectile speed from Tuning", "speed=%.1f" % sb.velocity.length())
	check(player.skill_cd_ms > skill_cd_ms - 200.0 and player.skill_cooldown_ms_total == int(skill_cd_ms), "Skill starts Tuning cooldown", "cd=%.0fms left=%d" % [player.skill_cd_ms, player.skill_cooldown_left_ms])
	Input.action_press("attack_skill")
	await physics_frames(3)
	Input.action_release("attack_skill")
	await physics_frames(1)
	check(count_projectiles(lvl, "player", "skill") == skill_after and player.skill_cd_ms > 0.0, "K during cooldown is rejected (E_SKILL_ON_COOLDOWN logged)", "cd=%.0fms" % player.skill_cd_ms)
	# Sample early: the faster normal shot lands first, the piercing skill shot arrives later.
	# 90 frames is too late to attribute the damage to one shot, so sample each impact separately.
	var hit_fb_before: int = int(Feedback.counts.get("hit", 0))
	var melee_b_hp_before: int = melee_b.hp
	var normal_dmg: int = int(Tuning.get_value("normal_attack_damage", 2))
	var skill_dmg: int = int(Tuning.get_value("skill_damage", 4))
	await frames(26)
	if is_instance_valid(melee_b):
		var after_normal_hp: int = melee_b.hp
		check(after_normal_hp == melee_b_hp_before - normal_dmg and int(Feedback.counts.get("hit", 0)) == hit_fb_before + 1, "Normal shot hits MeleeCharger_2 for Tuning damage + Feedback hit", "hp %d -> %d hit_events+%d" % [melee_b_hp_before, after_normal_hp, int(Feedback.counts.get("hit", 0)) - hit_fb_before])
		check(after_normal_hp == 6, "MeleeCharger_2 at 6/8 HP after normal shot", "hp=%d" % after_normal_hp)
	else:
		check(false, "MeleeCharger_2 unexpectedly died from a normal shot")
	await frames(50)
	if is_instance_valid(melee_b):
		var after_skill_hp: int = melee_b.hp
		check(after_skill_hp == melee_b_hp_before - normal_dmg - skill_dmg and int(Feedback.counts.get("hit", 0)) == hit_fb_before + 2, "Skill shot pierced MeleeCharger_2 for Tuning skill damage", "hp %d -> %d hit_events+%d" % [melee_b_hp_before, after_skill_hp, int(Feedback.counts.get("hit", 0)) - hit_fb_before])
		check(after_skill_hp == 2, "MeleeCharger_2 at 2/8 HP after normal + skill (8 -> 6 -> 2)", "hp=%d" % after_skill_hp)
	else:
		check(false, "MeleeCharger_2 died before both shots were sampled")
	await frames(120)
	check(player.skill_cd_ms <= 0.0 and player.normal_cd_ms <= 0.0, "Skill & normal cooldowns recover to 0", "skill_cd=%.1f normal_cd=%.1f" % [player.skill_cd_ms, player.normal_cd_ms])
	Input.action_press("attack_skill")
	await physics_frames(3)
	Input.action_release("attack_skill")
	await physics_frames(2)
	check(player.skill_cd_ms > 0.0 and count_projectiles(lvl, "player", "skill") >= 1, "K is usable again after cooldown", "cd=%.0fms" % player.skill_cd_ms)
	await frames(75)
	check(not is_instance_valid(melee_b) and lvl.kill_count == 3 and lvl.enemy_alive_count == 1, "Second skill shot kills MeleeCharger_2: kill_count=3 alive=1", "kills=%d alive=%d" % [lvl.kill_count, lvl.enemy_alive_count])
	check(int(Feedback.counts.get("hit", 0)) >= hit_fb_before + 3, "Every landed shot produced a Feedback hit event", "hit_events+%d" % (int(Feedback.counts.get("hit", 0)) - hit_fb_before))
	check(lvl.hint_text == "", "Enemies remain: hint stays empty while away from goal", "hint='%s'" % lvl.hint_text)

	# ---------------- T8: goal stays blocked while one enemy lives ----------------
	player.position = Vector2(2410.0, 468.0)
	player.vel = Vector2.ZERO
	player.on_floor = true
	await frames(6)
	check(Flow.state == Flow.FlowState.Playing and lvl.player_in_goal_zone == true, "Standing in goal portal with 1 enemy alive does NOT win", "state=%s in_goal=%s" % [Flow.state_name(), str(lvl.player_in_goal_zone)])
	check(lvl.hint_text == "清空敌人后通关", "Goal-blocked hint shown in HUD while enemies live", "hint='%s'" % lvl.hint_text)
	check(lvl.elapsed_ms > 0, "Run timer accumulates", "elapsed_ms=%d" % lvl.elapsed_ms)

	# ---------------- T9: kill last enemy while at goal -> victory Result ----------------
	# The Result transition frees Level01, so snapshot everything we assert on BEFORE awaiting it.
	var max_hp_saved: int = player.max_hp
	var hurt_saved: int = player.hurt_count
	var cleared_alive: int = -1
	var cleared_kills: int = -1
	var final_status: Dictionary = {}
	if is_instance_valid(melee_a):
		melee_a.take_damage(99)
		cleared_alive = lvl.enemy_alive_count
		cleared_kills = lvl.kill_count
		final_status = lvl.get_status()
	else:
		check(false, "MeleeCharger_1 still valid before final kill")
	await frames(2)
	check(cleared_alive == 0 and cleared_kills == 4, "All 4 enemies dead: alive=0 kill_count=4 (never negative)", "alive=%d kills=%d" % [cleared_alive, cleared_kills])
	var got_result: bool = await wait_scene("Result")
	check(got_result and Flow.state == Flow.FlowState.Result, "Cleared + in goal -> Flow Result screen", "state=%s" % Flow.state_name())
	# NOTE: the kill-time snapshot is taken before the deferred Result transition runs, so its
	# transient flow/hint fields still read Playing/old hint; the authoritative final state is
	# asserted through Flow.state, Flow.run_stats and the Result screen below.
	check(cleared_alive == 0 and cleared_kills == 4 and int(final_status.get("enemy_alive_count", -1)) == 0 and int(final_status.get("kill_count", -1)) == 4, "Level counters at final kill are zeroed/sane (alive=0, kills=4)", "snapshot=%s" % str(final_status))
	var stats: Dictionary = Flow.run_stats
	check(bool(stats.get("victory", false)) == true and int(stats.get("kill_count", 0)) == 4 and int(stats.get("total_enemy_count", 0)) == 4 and int(stats.get("elapsed_ms", 0)) > 0 and int(stats.get("player_hp", 0)) == max_hp_saved and int(stats.get("hurt_count", 0)) == hurt_saved and str(stats.get("hint_text", "x")) == "", "Victory run_stats snapshot correct", str(stats))
	var res = get_tree().current_scene
	check(str(res.label_title.text) == "突围成功!", "Victory title label", res.label_title.text)
	check(str(res.label_kills.text).find("4 / 4") != -1 and str(res.label_kills.text).find("击杀数") != -1, "Result kills label shows 4 / 4", res.label_kills.text)
	check(str(res.label_time.text).begins_with("用时"), "Result time label populated", res.label_time.text)
	check(str(res.label_hp.text).find("%d / %d" % [max_hp_saved, max_hp_saved]) != -1, "Result HP label populated", res.label_hp.text)
	check(str(res.btn_retry.text) == "重试" and res.btn_retry.visible and str(res.btn_back_title.text) == "返回标题" and res.btn_back_title.visible, "Result panel shows 重试 and 返回标题 buttons")

	# ---------------- T10: Result input lock + retry button restarts ----------------
	# block_locked_input() returns true when the input WAS blocked (and logs E_RESULT_INPUT_LOCKED).
	check(Flow.input_locked == true and Flow.block_locked_input("attack_normal") == true, "Result holds input lock; attack blocked (E_RESULT_INPUT_LOCKED)")
	res.btn_retry.pressed.emit()
	check(Flow.state == Flow.FlowState.Playing, "btn_retry requests Playing", "state=%s" % Flow.state_name())
	var ok_retry: bool = await wait_scene("Level01")
	check(ok_retry, "btn_retry reloads Level01")
	await frames(3)
	lvl = get_tree().current_scene
	player = lvl.player
	check(lvl.enemy_alive_count == 4 and lvl.kill_count == 0 and lvl.total_enemy_count == 4 and player.hp == player.max_hp and lvl.hint_text == "" and Flow.run_stats.is_empty() and not get_tree().paused, "Retry starts a clean run (4 enemies, hp full, stats cleared, unpaused)", "alive=%d kills=%d hp=%d" % [lvl.enemy_alive_count, lvl.kill_count, player.hp])
	check(Flow.input_locked == false, "Playing releases input lock")

	# ---------------- T11: player death -> defeat Result ----------------
	player.take_damage(99, player.position.x - 20.0)
	check(player.hp == 0 and player.alive == false, "Lethal damage drops player to 0 HP", "hp=%d alive=%s" % [player.hp, str(player.alive)])
	var got_defeat: bool = await wait_scene("Result")
	check(got_defeat and Flow.state == Flow.FlowState.Result, "Player death -> Result screen", "state=%s" % Flow.state_name())
	var dstats: Dictionary = Flow.run_stats
	check(bool(dstats.get("victory", true)) == false and int(dstats.get("kill_count", -1)) == 0 and int(dstats.get("player_hp", -1)) == 0 and str(dstats.get("hint_text", "")) == "生命耗尽，突围失败", "Defeat run_stats snapshot correct", str(dstats))
	res = get_tree().current_scene
	check(str(res.label_title.text) == "突围失败" and str(res.label_kills.text).find("0 / 4") != -1 and str(res.label_hp.text).find("0 / %d" % int(Tuning.get_value("player_max_hp", 5))) != -1, "Defeat panel shows 突围失败, 0 / 4 kills, 0 HP", "%s | %s | %s" % [res.label_title.text, res.label_kills.text, res.label_hp.text])
	check(str(res.label_subtitle.text).find("生命耗尽") != -1 and Flow.input_locked == true, "Defeat subtitle + input lock active", res.label_subtitle.text)

	# ---------------- T12: 返回标题 button -> Title -> start again ----------------
	res.btn_back_title.pressed.emit()
	check(Flow.state == Flow.FlowState.Title, "btn_back_title requests Title", "state=%s" % Flow.state_name())
	var ok_title: bool = await wait_scene("Title")
	check(ok_title and Flow.state == Flow.FlowState.Title, "btn_back_title loads Title scene")
	await frames(2)
	title = get_tree().current_scene
	check(title.has_node("btn_start") and title.has_node("label_title"), "Title UI restored")
	title.btn_start.pressed.emit()
	var ok_again: bool = await wait_scene("Level01")
	await frames(3)
	check(ok_again and Flow.state == Flow.FlowState.Playing, "Title start works again after returning from Result")
	lvl = get_tree().current_scene
	check(lvl != null and lvl.enemy_alive_count == 4 and lvl.player.hp == lvl.player.max_hp and lvl.kill_count == 0, "Third run is fresh and playable (4 enemies, full HP)")
	check(Feedback.history.size() > 0, "Feedback history recorded during session", "events=%d counts=%s" % [Feedback.history.size(), str(Feedback.counts)])

	# ---------------- summary ----------------
	print("=== VERIFY SUMMARY passed=%d failed=%d ===" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)
