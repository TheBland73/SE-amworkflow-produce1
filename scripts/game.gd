extends Node2D
## EMBERLINE runtime: world assembly, combat arbitration, bullet lifecycle,
## camera, audio dispatch, scoring and the three-phase Furnace Warden encounter.

signal defeat
signal victory
signal score_changed(value: int)
signal lives_changed(value: int)
signal boss_started(which)
signal boss_phase_changed(phase: int)
signal banner_changed(text: String)

const InputSetup = preload("res://scripts/input_setup.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const PROJECTILE_SCENE := preload("res://scenes/projectile.tscn")
const PATROL_SCENE := preload("res://scenes/enemies/patrol.tscn")
const TURRET_SCENE := preload("res://scenes/enemies/turret.tscn")
const DIVER_SCENE := preload("res://scenes/enemies/diver.tscn")
const BOSS_SCENE := preload("res://scenes/enemies/boss.tscn")
const FX_BURST := preload("res://scripts/fx_burst.gd")

const WORLD_LEFT := 0.0
const WORLD_RIGHT := 5360.0
const VIEW_CENTER_Y := 360.0
const ARENA_LEFT := 4400.0
const ARENA_ROAM_RIGHT := 5000.0
const ARENA_TRIGGER_X := 4480.0
const SECTION_2_X := 2175.0
const TOTAL_BOSS_HP := 72
const MAX_LIVES := 3
const CHECKPOINTS: Array[Vector2] = [
	Vector2(140.0, 560.0),
	Vector2(1270.0, 560.0),
	Vector2(2298.0, 560.0),
	Vector2(3440.0, 560.0),
	Vector2(4480.0, 560.0),
]
const SFX_FILES := {
	"shoot": "res://assets/audio/shoot.wav",
	"jump": "res://assets/audio/jump.wav",
	"hit": "res://assets/audio/hit.wav",
	"explode": "res://assets/audio/explode.wav",
	"boss_phase": "res://assets/audio/boss_phase.wav",
	"start": "res://assets/audio/start.wav",
	"player_down": "res://assets/audio/player_down.wav",
	"victory": "res://assets/audio/victory.wav",
	"pause": "res://assets/audio/pause.wav",
}

var state := "title"
var backdrop = null
var level = null
var camera: Camera2D
var entities: Node2D
var fx_layer: Node2D
var player = null
var projectiles: Array = []
var enemies: Array = []
var boss = null
var lives := MAX_LIVES
var score := 0
var section := 1
var checkpoint_index := 0
var arena_active := false
var play_time := 0.0
var total_spawned := 0
var total_killed := 0
var damage_taken := 0
var last_player_bullet = null
var last_enemy_bullet = null
var banner_text := ""
var banner_timer := 0.0
var shake_time := 0.0
var shake_strength := 0.0
var sfx_players: Dictionary = {}
var sfx_events: Dictionary = {}

func _ready() -> void:
	InputSetup.ensure()
	backdrop = $Backdrop
	level = $Level
	entities = Node2D.new()
	entities.name = "Entities"
	add_child(entities)
	fx_layer = Node2D.new()
	fx_layer.name = "FX"
	fx_layer.z_index = 20
	add_child(fx_layer)
	camera = Camera2D.new()
	camera.name = "Camera"
	camera.position = Vector2(640.0, VIEW_CENTER_Y)
	camera.position_smoothing_enabled = false
	camera.limit_left = int(WORLD_LEFT)
	camera.limit_right = int(WORLD_RIGHT)
	camera.limit_top = 0
	camera.limit_bottom = 720
	add_child(camera)
	camera.make_current()
	backdrop.camera = camera
	_create_audio_players()
	reset()

func _create_audio_players() -> void:
	for key in SFX_FILES:
		var stream_player := AudioStreamPlayer.new()
		stream_player.name = "Sfx_" + str(key)
		stream_player.stream = load(SFX_FILES[key])
		stream_player.volume_db = -6.0
		add_child(stream_player)
		sfx_players[key] = stream_player
		sfx_events[key] = 0

func play_sfx(key: String) -> void:
	if not sfx_events.has(key):
		return
	sfx_events[key] = int(sfx_events[key]) + 1
	var stream_player: AudioStreamPlayer = sfx_players.get(key)
	if stream_player != null:
		stream_player.stop()
		stream_player.play()

func shutdown_audio() -> void:
	# Release active playbacks and streams before the scene tree exits so the
	# test runners leave no sound resources held by the audio server.
	for player in sfx_players.values():
		if player != null and is_instance_valid(player):
			player.stop()
			player.stream = null
	sfx_players.clear()

func reset() -> void:
	for child in entities.get_children():
		entities.remove_child(child)
		child.queue_free()
	for child in fx_layer.get_children():
		fx_layer.remove_child(child)
		child.queue_free()
	projectiles.clear()
	enemies.clear()
	boss = null
	last_player_bullet = null
	last_enemy_bullet = null
	lives = MAX_LIVES
	score = 0
	section = 1
	checkpoint_index = 0
	arena_active = false
	play_time = 0.0
	total_spawned = 0
	total_killed = 0
	damage_taken = 0
	banner_text = ""
	banner_timer = 0.0
	shake_time = 0.0
	shake_strength = 0.0
	var title_music_started := int(sfx_events.get("start", 0))
	camera.position = Vector2(640.0, VIEW_CENTER_Y)
	camera.offset = Vector2.ZERO
	player = PLAYER_SCENE.instantiate()
	player.name = "Player"
	player.game = self
	entities.add_child(player)
	player.reset_state(CHECKPOINTS[0])
	_spawn_regulars()
	score_changed.emit(score)
	lives_changed.emit(lives)
	banner_changed.emit("")

func _spawn_patrol(pos: Vector2, min_x: float, max_x: float, index: int) -> void:
	var enemy = PATROL_SCENE.instantiate()
	enemy.name = "Patrol_%d" % index
	enemy.game = self
	enemy.min_x = min_x
	enemy.max_x = max_x
	enemy.position = pos
	entities.add_child(enemy)
	enemy.reset_motion()
	enemies.append(enemy)
	total_spawned += 1

func _spawn_turret(pos: Vector2, index: int) -> void:
	var enemy = TURRET_SCENE.instantiate()
	enemy.name = "Turret_%d" % index
	enemy.game = self
	enemy.position = pos
	entities.add_child(enemy)
	enemy.reset_emplacement()
	enemies.append(enemy)
	total_spawned += 1

func _spawn_diver(pos: Vector2, index: int) -> void:
	var enemy = DIVER_SCENE.instantiate()
	enemy.name = "Diver_%d" % index
	enemy.game = self
	enemy.home = pos
	enemy.position = pos
	entities.add_child(enemy)
	enemy.reset_motion()
	enemies.append(enemy)
	total_spawned += 1

func _spawn_regulars() -> void:
	# Act I - Moss Shore (the final stretch before the chasm is ground only).
	_spawn_patrol(Vector2(520.0, 576.0), 430.0, 780.0, 1)
	_spawn_turret(Vector2(870.0, 576.0), 1)
	_spawn_diver(Vector2(820.0, 290.0), 1)
	_spawn_patrol(Vector2(1070.0, 402.0), 960.0, 1170.0, 2)
	_spawn_patrol(Vector2(1500.0, 576.0), 1390.0, 1630.0, 3)
	_spawn_turret(Vector2(1700.0, 576.0), 2)
	_spawn_diver(Vector2(1570.0, 250.0), 2)
	_spawn_patrol(Vector2(1870.0, 392.0), 1810.0, 1950.0, 4)
	# Act II - Foundry Deep.
	_spawn_patrol(Vector2(2500.0, 472.0), 2360.0, 2670.0, 5)
	_spawn_turret(Vector2(2520.0, 576.0), 3)
	_spawn_diver(Vector2(2520.0, 285.0), 3)
	_spawn_patrol(Vector2(3040.0, 576.0), 2910.0, 3280.0, 6)
	_spawn_turret(Vector2(3070.0, 402.0), 4)
	_spawn_diver(Vector2(3440.0, 275.0), 4)
	_spawn_patrol(Vector2(3660.0, 472.0), 3540.0, 3800.0, 7)
	_spawn_turret(Vector2(3960.0, 576.0), 5)
	_spawn_diver(Vector2(3860.0, 305.0), 5)
	_spawn_patrol(Vector2(4240.0, 576.0), 4180.0, 4340.0, 8)

func is_playing() -> bool:
	return state == "playing"

func max_player_x() -> float:
	return ARENA_ROAM_RIGHT if arena_active else WORLD_RIGHT

func get_player_center() -> Vector2:
	if player == null or not is_instance_valid(player):
		return Vector2.ZERO
	return player.global_position

func _physics_process(delta: float) -> void:
	if state != "playing":
		return
	play_time += delta
	if banner_timer > 0.0:
		banner_timer = maxf(0.0, banner_timer - delta)
		if banner_timer <= 0.0:
			banner_text = ""
			banner_changed.emit("")
	if player == null or not is_instance_valid(player):
		return
	_update_player_progress()
	_update_camera(delta)
	_update_collisions()
	_cleanup_projectiles()

func _update_player_progress() -> void:
	if not player.alive:
		return
	var px: float = player.global_position.x
	if section == 1 and px >= SECTION_2_X:
		section = 2
		show_banner("02 // FOUNDRY DEEP", 2.0)
	if player.is_on_floor():
		for i in range(CHECKPOINTS.size() - 1, -1, -1):
			if i > checkpoint_index and px >= CHECKPOINTS[i].x:
				checkpoint_index = i
				break
	if not arena_active and px >= ARENA_TRIGGER_X:
		_start_boss()

func _start_boss() -> void:
	if arena_active:
		return
	arena_active = true
	boss = BOSS_SCENE.instantiate()
	boss.name = "FurnaceWarden"
	boss.game = self
	boss.position = Vector2(4980.0, 468.0)
	entities.add_child(boss)
	boss.reset_boss()
	enemies.append(boss)
	total_spawned += 1
	show_banner("WARNING // FURNACE WARDEN", 2.4)
	play_sfx("boss_phase")
	boss_started.emit(boss)

func _update_camera(delta: float) -> void:
	var target_x := clampf(player.global_position.x + float(player.facing) * 72.0, 640.0, WORLD_RIGHT - 640.0)
	if arena_active:
		target_x = WORLD_RIGHT - 640.0
	var weight := 1.0 - exp(-5.5 * delta)
	camera.position.x = lerpf(camera.position.x, target_x, weight)
	camera.position.y = VIEW_CENTER_Y
	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - delta)
		var decay := clampf(shake_time / 0.25, 0.0, 1.0)
		camera.offset = Vector2(sin(play_time * 92.0) * shake_strength * decay, cos(play_time * 71.0) * shake_strength * decay * 0.6)
	else:
		camera.offset = Vector2.ZERO

func _update_collisions() -> void:
	var active_enemies: Array = []
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and not enemy.dead:
			active_enemies.append(enemy)
	for bullet in projectiles:
		if state != "playing":
			break
		if not is_instance_valid(bullet) or bullet.is_queued_for_deletion():
			continue
		if not is_instance_valid(player) or not player.alive:
			break
		var bullet_rect: Rect2 = bullet.get_rect()
		if bullet.team == "player":
			for enemy in active_enemies:
				if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.dead:
					continue
				if enemy.get_hurt_rect().intersects(bullet_rect):
					var hit_pos: Vector2 = bullet.global_position
					bullet.queue_free()
					enemy.take_damage(bullet.damage, bullet.velocity)
					spawn_burst(hit_pos, Color("#FFF4D6"), 4, 135.0, int(hit_pos.x) + total_killed)
					break
				if state != "playing":
					break
		else:
			if player.invulnerable <= 0.0 and player.get_hurt_rect().intersects(bullet_rect):
				var impact: Vector2 = bullet.global_position
				bullet.queue_free()
				if player.take_hit(impact):
					spawn_burst(start_player_position_snapshot(), Color("#FF8A4C"), 8, 190.0, 4)
				if state != "playing":
					break
	if state == "playing" and is_instance_valid(player) and player.alive and player.invulnerable <= 0.0:
		for enemy in active_enemies:
			if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.dead:
				continue
			if enemy.get_contact_rect().intersects(player.get_hurt_rect()):
				var hit_origin: Vector2 = enemy.global_position
				if player.take_hit(hit_origin):
					spawn_burst(start_player_position_snapshot(), Color("#FFAE3D"), 9, 200.0, 7)
				break

func start_player_position_snapshot() -> Vector2:
	if player != null and is_instance_valid(player):
		return player.global_position + Vector2(0.0, -6.0)
	return Vector2.ZERO

func _cleanup_projectiles() -> void:
	var kept: Array = []
	for bullet in projectiles:
		if is_instance_valid(bullet) and not bullet.is_queued_for_deletion():
			kept.append(bullet)
	projectiles = kept

func spawn_player_bullet(pos: Vector2, dir: Vector2, damage: int = 1, bullet_speed: float = 800.0, lifetime: float = 1.05):
	var bullet = PROJECTILE_SCENE.instantiate()
	bullet.name = "PlayerBolt"
	bullet.game = self
	fx_layer.add_child(bullet)
	bullet.setup("player", pos, dir, bullet_speed, damage, lifetime)
	projectiles.append(bullet)
	last_player_bullet = bullet
	return bullet

func spawn_enemy_bullet(pos: Vector2, dir: Vector2, bullet_speed: float = 300.0, damage: int = 1, lifetime: float = 3.5):
	if state != "playing":
		return null
	var bullet = PROJECTILE_SCENE.instantiate()
	bullet.name = "HostileBolt"
	bullet.game = self
	fx_layer.add_child(bullet)
	bullet.setup("enemy", pos, dir, bullet_speed, damage, lifetime)
	projectiles.append(bullet)
	last_enemy_bullet = bullet
	return bullet

func spawn_burst(pos: Vector2, color: Color, count: int = 6, power: float = 160.0, seed_value: int = 1) -> void:
	if not is_instance_valid(fx_layer):
		return
	var burst := Node2D.new()
	burst.set_script(FX_BURST)
	burst.name = "Burst"
	burst.game = self
	fx_layer.add_child(burst)
	burst.setup(pos, color, count, power, seed_value)

func spawn_muzzle_flash(pos: Vector2, dir: Vector2) -> void:
	spawn_burst(pos + dir * 8.0, Color("#FFE08A"), 2, 85.0, total_spawned + player.total_shots)

func spawn_explosion(pos: Vector2, palette: Array) -> void:
	for i in range(palette.size()):
		var angle := TAU * float(i) / float(palette.size()) + 0.4
		var offset := Vector2(cos(angle), sin(angle)) * (10.0 + float(i) * 4.0)
		spawn_burst(pos + offset, palette[i], 9 + i * 2, 215.0 + float(i) * 40.0, i * 13 + int(absf(pos.x)) + total_killed * 3)

func add_shake(duration: float, strength: float) -> void:
	shake_time = maxf(shake_time, duration)
	shake_strength = maxf(shake_strength, strength)

func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)

func show_banner(text: String, duration: float) -> void:
	banner_text = text
	banner_timer = duration
	banner_changed.emit(text)

func on_enemy_defeated(enemy) -> void:
	if enemy == null:
		return
	add_score(int(enemy.score_value))
	total_killed += 1
	play_sfx("explode")
	var palette: Array = [Color("#FFD166"), Color("#FF8A4C"), Color("#FF4F7B")]
	match enemy.enemy_type:
		"turret":
			palette = [Color("#FF4F7B"), Color("#A17AD6"), Color("#FFD166")]
			add_shake(0.16, 4.0)
		"diver":
			palette = [Color("#B7F55D"), Color("#52E5E0"), Color("#A17AD6")]
		_:
			add_shake(0.10, 2.5)
	spawn_explosion(enemy.global_position, palette)

func clear_enemy_bullets() -> void:
	for bullet in projectiles:
		if is_instance_valid(bullet) and not bullet.is_queued_for_deletion() and bullet.team == "enemy":
			bullet.queue_free()

func clear_player_bullets() -> void:
	for bullet in projectiles:
		if is_instance_valid(bullet) and not bullet.is_queued_for_deletion() and bullet.team == "player":
			bullet.queue_free()

func clear_all_bullets() -> void:
	for bullet in projectiles:
		if is_instance_valid(bullet) and not bullet.is_queued_for_deletion():
			bullet.queue_free()
	_cleanup_projectiles()

func on_boss_phase_break(old_phase: int) -> void:
	clear_enemy_bullets()
	add_score(500)
	play_sfx("boss_phase")
	add_shake(0.5, 6.0)
	show_banner("WARDEN // PHASE SHIFT", 1.25)
	if boss != null and is_instance_valid(boss):
		var palette: Array = [Color("#FFF4D6"), _boss_break_color(old_phase), Color("#FF8A4C")]
		spawn_explosion(boss.global_position, palette)

func _boss_break_color(old_phase: int) -> Color:
	if old_phase == 1:
		return Color("#52F2DE")
	if old_phase == 2:
		return Color("#FFD166")
	return Color("#FF6B3D")

func on_boss_phase_started(new_phase: int) -> void:
	boss_phase_changed.emit(new_phase)
	show_banner("WARDEN // PHASE %d" % new_phase, 1.8)

func on_boss_defeated() -> void:
	if state != "playing":
		return
	clear_enemy_bullets()
	add_score(int(boss.score_value))
	total_killed += 1
	play_sfx("victory")
	add_shake(0.8, 10.0)
	show_banner("", 0.0)
	var origin: Vector2 = boss.global_position
	var flame_cols: Array = [Color("#FFF4D6"), Color("#FFD166"), Color("#FF8A4C"), Color("#FF4F7B"), Color("#52F2DE")]
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var pos := origin + Vector2(cos(angle) * 62.0, sin(angle) * 44.0)
		spawn_explosion(pos, flame_cols.slice(i % 2, i % 2 + 3))
	spawn_explosion(origin, flame_cols)
	victory.emit()

func on_player_hit(_origin: Vector2) -> void:
	if state != "playing":
		return
	lives -= 1
	damage_taken += 1
	lives_changed.emit(lives)
	play_sfx("hit")
	if lives <= 0:
		player.alive = false
		player.velocity = Vector2.ZERO
		play_sfx("player_down")
		show_banner("", 0.0)
		defeat.emit()
		return
	var respawn: Vector2 = CHECKPOINTS[checkpoint_index]
	player.velocity = Vector2.ZERO
	player.set_crouch(false)
	player.global_position = respawn
	player.invulnerable = 1.9
	spawn_burst(respawn, Color("#72F5DD"), 8, 170.0, checkpoint_index + 11)

func on_player_fell() -> void:
	if state != "playing" or not player.alive:
		return
	player.invulnerable = 0.0
	player.take_hit(player.global_position + Vector2(0.0, 120.0))
