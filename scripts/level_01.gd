extends Node2D
## Level 01 — single-arena run-and-gun ("孤胆突围").
## All gameplay values are read from res://config/tuning.json through the Tuning
## autoload (never hard-coded here): enemy attacks, player HP/skill cooldown,
## pickup_consumed / pickup_radius, and the hit feedback (hitstop / flash /
## shake / sfx) executed by the Feedback autoload. Range validation in Tuning
## raises E_TUNING_OUT_OF_RANGE and blocks Title -> Playing.
##
## Flow: spawn player, 2 MeleeCharger (charge) + 2 RangedShooter (aimed shots),
## 2 heal pickups. Goal portal is only passable after every enemy is dead.

const TUNING_FILE := "res://config/tuning.json"
const PlayerScript := preload("res://scripts/entities/player.gd")
const MeleeChargerScript := preload("res://scripts/entities/melee_charger.gd")
const RangedShooterScript := preload("res://scripts/entities/ranged_shooter.gd")
const HealPickupScript := preload("res://scripts/entities/heal_pickup.gd")
const ProjectileScript := preload("res://scripts/entities/projectile.gd")

const WORLD_WIDTH := 2560.0
const VIEW_W := 960.0
const VIEW_H := 540.0
const GROUND_Y := 468.0
const PLAYER_SPAWN := Vector2(120.0, 468.0)
const GOAL_RECT := Rect2(2350.0, 300.0, 120.0, 168.0)
const GOAL_CENTER_X := 2410.0

## Terrain: one-way platforms, Rect2(x, top_y, width, thickness).
const SOLIDS: Array = [
	Rect2(0.0, 468.0, 2560.0, 72.0),
	Rect2(360.0, 372.0, 190.0, 18.0),
	Rect2(680.0, 300.0, 200.0, 18.0),
	Rect2(1060.0, 372.0, 180.0, 18.0),
	Rect2(1520.0, 340.0, 190.0, 18.0),
]

const MELEE_SPAWNS: Array = [Vector2(680.0, 468.0), Vector2(1730.0, 468.0)]
const RANGED_SPAWNS: Array = [Vector2(800.0, 300.0), Vector2(1600.0, 340.0)]
const PICKUP_SPAWNS: Array = [Vector2(1250.0, 446.0), Vector2(2130.0, 446.0)]

const HINT_ALL_CLEAR := "敌人已清，前往终点"
const HINT_GOAL_LOCKED := "清空敌人后通关"

# Status fields (spec 1.9): flow, enemy_alive_count, kill_count, total_enemy_count,
# player_hp, elapsed_ms, hint_text.
var enemy_alive_count: int = 0
var kill_count: int = 0
var total_enemy_count: int = 0
var elapsed_ms: int = 0
var hint_text: String = ""
var player_in_goal_zone: bool = false

var player: Node2D = null
var enemies: Array = []
var melee_enemies: Array = []
var ranged_enemies: Array = []
var pickups: Array = []
var toast_text: String = ""
var toast_ms: float = 0.0
var toast_total_ms: float = 1.0

var _finished: bool = false
var _elapsed_accum_ms: float = 0.0
var _goal_block_logged: bool = false
var _popups: Array = []
var _anim: float = 0.0
var _camera: Camera2D = null
var _backdrop: Control = null
var _hud: Control = null
var _entities: Node2D = null


func _ready() -> void:
	add_to_group("level")
	Feedback.reset()
	# Normal entries (Title -> Playing, Result retry) already have Flow.state set
	# to Playing by the time this scene's _ready runs. If this scene is launched
	# directly as the main scene, Flow is still in Boot: hand control back to the
	# title on a deferred call so the SceneTree is not asked to swap scenes from
	# inside another scene's _ready (which logs a remove_child-busy engine error).
	if Flow.state == Flow.FlowState.Boot:
		Flow.request.call_deferred(Flow.FlowState.Title)
		return
	if Flow.state == Flow.FlowState.Title:
		Flow.request(Flow.FlowState.Playing)
	if Flow.state != Flow.FlowState.Playing:
		return
	_entities = get_node("Entities")
	_camera = get_node("Camera2D")
	_backdrop = get_node("BackdropLayer/Backdrop")
	_hud = get_node("HUDLayer/HUD")
	_hud.level = self
	_camera.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	_camera.enabled = true
	_camera.make_current()
	if not _camera.is_in_group("shake_camera"):
		_camera.add_to_group("shake_camera")

	_spawn_player()
	_spawn_enemies()
	_spawn_pickups()
	total_enemy_count = enemies.size()
	enemy_alive_count = total_enemy_count
	kill_count = 0
	elapsed_ms = 0
	hint_text = ""
	Log.info("Level ready enemies=%d (melee=%d ranged=%d) pickups=%d player_hp=%d" % [
		total_enemy_count, melee_enemies.size(), ranged_enemies.size(), pickups.size(),
		int(player.hp) if player != null else 0])
	queue_redraw()


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.level = self
	player.position = PLAYER_SPAWN
	_entities.add_child(player)


func _spawn_enemies() -> void:
	for i in range(MELEE_SPAWNS.size()):
		var e = MeleeChargerScript.new()
		e.name = "MeleeCharger_%d" % (i + 1)
		e.level = self
		e.position = MELEE_SPAWNS[i]
		_entities.add_child(e)
		e.add_to_group("melee_chargers")
		e.died.connect(on_enemy_died)
		melee_enemies.append(e)
		enemies.append(e)
	for i in range(RANGED_SPAWNS.size()):
		var s = RangedShooterScript.new()
		s.name = "RangedShooter_%d" % (i + 1)
		s.level = self
		s.position = RANGED_SPAWNS[i]
		_entities.add_child(s)
		s.add_to_group("ranged_shooters")
		s.died.connect(on_enemy_died)
		ranged_enemies.append(s)
		enemies.append(s)


func _spawn_pickups() -> void:
	for i in range(PICKUP_SPAWNS.size()):
		var p = HealPickupScript.new()
		p.name = "HealPickup_%d" % (i + 1)
		p.level = self
		p.position = PICKUP_SPAWNS[i]
		_entities.add_child(p)
		pickups.append(p)


func get_enemies() -> Array:
	return enemies


func get_player() -> Node2D:
	return player


func get_hud() -> Control:
	return _hud


func spawn_projectile(config: Dictionary) -> Node2D:
	var p = ProjectileScript.new()
	p.level = self
	p.team = str(config.get("team", "player"))
	p.kind = str(config.get("kind", "normal"))
	p.position = config.get("position", Vector2.ZERO)
	p.velocity = config.get("velocity", Vector2.ZERO)
	p.damage = int(config.get("damage", 1))
	p.lifetime = float(config.get("lifetime", 1.2))
	p.half_size = config.get("half_size", Vector2(8.0, 5.0))
	p.pierce = bool(config.get("pierce", false))
	_entities.add_child(p)
	return p


func add_popup(world_pos: Vector2, text: String, color: Color) -> void:
	_popups.append({"pos": world_pos, "text": text, "color": color, "age": 0.0, "life": 0.85})


func on_pickup_used(pickup: Node, healed: int) -> void:
	toast_text = "拾取治疗道具  +%d 生命" % healed
	toast_total_ms = 1500.0
	toast_ms = toast_total_ms
	add_popup(pickup.position + Vector2(0.0, -26.0), "+%d HP" % healed, Color("#86efac"))


func on_enemy_died(enemy: Node) -> void:
	if _finished or Flow.state != Flow.FlowState.Playing:
		return
	if not enemies.has(enemy):
		return
	if enemy_alive_count <= 0:
		return
	# Atomic accounting: decrement + kill increment in the same function.
	enemy_alive_count -= 1
	kill_count += 1
	var pos: Vector2 = enemy.position if is_instance_valid(enemy) else Vector2.ZERO
	add_popup(pos + Vector2(0.0, -26.0), "击破!", Color("#fda4af"))
	Log.info("Enemy down kill_count=%d/%d alive=%d" % [kill_count, total_enemy_count, enemy_alive_count])


func on_player_died() -> void:
	if _finished:
		return
	Log.info("Player down hp=0")
	_finish_run(false)


func _finish_run(victory: bool) -> void:
	if _finished:
		return
	_finished = true
	hint_text = "" if victory else "生命耗尽，突围失败"
	var stats := {
		"victory": victory,
		"kill_count": kill_count,
		"total_enemy_count": total_enemy_count,
		"elapsed_ms": elapsed_ms,
		"player_hp": int(player.hp) if player != null and is_instance_valid(player) else 0,
		"player_max_hp": int(player.max_hp) if player != null and is_instance_valid(player) else 0,
		"hurt_count": int(player.hurt_count) if player != null and is_instance_valid(player) else 0,
		"hint_text": hint_text,
	}
	Flow.run_stats = stats.duplicate(true)
	Log.info("Run finished victory=%s kills=%d/%d elapsed_ms=%d hp=%d hurt=%d" % [
		str(victory), kill_count, total_enemy_count, elapsed_ms, stats["player_hp"], stats["hurt_count"]])
	Flow.request(Flow.FlowState.Result)


func _physics_process(delta: float) -> void:
	if _finished or Flow.state != Flow.FlowState.Playing:
		return
	_elapsed_accum_ms += delta * 1000.0
	elapsed_ms = int(_elapsed_accum_ms)
	_update_goal_zone()
	check_clear()
	if _finished:
		return
	_update_camera(delta)


func _process(delta: float) -> void:
	_anim += delta
	if toast_ms > 0.0:
		toast_ms = maxf(0.0, toast_ms - delta * 1000.0)
	var i: int = _popups.size() - 1
	while i >= 0:
		_popups[i]["age"] = float(_popups[i]["age"]) + delta
		if float(_popups[i]["age"]) >= float(_popups[i]["life"]):
			_popups.remove_at(i)
		i -= 1
	queue_redraw()


func _update_goal_zone() -> void:
	if player != null and is_instance_valid(player) and player.alive:
		player_in_goal_zone = player.get_hurt_rect().intersects(GOAL_RECT)
	else:
		player_in_goal_zone = false


## Evaluates the clear condition every physics frame (and callable directly).
## Returns the resulting/retained Flow state. Hint text rules (spec 1.7):
##   cleared + in goal      -> Result, hint ""
##   cleared + not in goal  -> Playing, hint "敌人已清，前往终点"
##   enemies + in goal      -> Playing, hint "清空敌人后通关"
##   enemies + not in goal  -> Playing, hint ""
func check_clear() -> int:
	if Flow.state != Flow.FlowState.Playing:
		return Flow.state
	if enemy_alive_count <= 0:
		enemy_alive_count = 0
		if player_in_goal_zone:
			hint_text = ""
			_finish_run(true)
			return Flow.FlowState.Result
		hint_text = HINT_ALL_CLEAR
		_goal_block_logged = false
		return Flow.FlowState.Playing
	if player_in_goal_zone:
		hint_text = HINT_GOAL_LOCKED
		if not _goal_block_logged:
			_goal_block_logged = true
			Log.warn("E_GOAL_BLOCKED", "敌人未清空，%d 个敌人仍存活" % enemy_alive_count)
		return Flow.FlowState.Playing
	hint_text = ""
	_goal_block_logged = false
	return Flow.FlowState.Playing


func get_status() -> Dictionary:
	var hp: int = 0
	if player != null and is_instance_valid(player):
		hp = int(player.hp)
	return {
		"flow": Flow.state_name(),
		"enemy_alive_count": maxi(0, enemy_alive_count),
		"kill_count": kill_count,
		"total_enemy_count": total_enemy_count,
		"player_hp": hp,
		"elapsed_ms": elapsed_ms,
		"hint_text": hint_text,
	}


func _update_camera(delta: float) -> void:
	if _camera == null or player == null or not is_instance_valid(player):
		return
	var target_x: float = clampf(player.position.x, VIEW_W * 0.5, WORLD_WIDTH - VIEW_W * 0.5)
	_camera.position = Vector2(lerpf(_camera.position.x, target_x, clampf(delta * 8.0, 0.0, 1.0)), VIEW_H * 0.5)
	if _backdrop != null:
		_backdrop.scroll_x = clampf(_camera.position.x - VIEW_W * 0.5, 0.0, WORLD_WIDTH - VIEW_W)


# ----------------------------------------------------------------------------
# Procedural world drawing
# ----------------------------------------------------------------------------

func _draw() -> void:
	if Flow.state != Flow.FlowState.Playing and not _finished:
		return
	_draw_terrain()
	_draw_goal_portal(_anim)
	_draw_popups()


func _draw_terrain() -> void:
	# Ground slab.
	var ground: Rect2 = SOLIDS[0]
	draw_rect(ground, Color("#0b1322"))
	draw_rect(Rect2(ground.position.x, ground.position.y, ground.size.x, 28.0), Color("#111d33"))
	draw_line(Vector2(0.0, ground.position.y + 28.0), Vector2(WORLD_WIDTH, ground.position.y + 28.0), Color(0.22, 0.4, 0.6, 0.35), 1.5)
	draw_line(Vector2(0.0, ground.position.y + 52.0), Vector2(WORLD_WIDTH, ground.position.y + 52.0), Color(0.22, 0.4, 0.6, 0.22), 1.5)
	for x in range(0, int(WORLD_WIDTH) + 1, 64):
		draw_line(Vector2(float(x), ground.position.y + 4.0), Vector2(float(x), 540.0), Color(0.2, 0.45, 0.7, 0.10), 1.0)
		draw_rect(Rect2(float(x) + 8.0, ground.position.y + 9.0, 26.0, 5.0), Color(0.35, 0.55, 0.75, 0.15))
	draw_line(Vector2(0.0, ground.position.y), Vector2(WORLD_WIDTH, ground.position.y), Color("#67e8f9"), 3.0)
	draw_line(Vector2(0.0, ground.position.y - 2.0), Vector2(WORLD_WIDTH, ground.position.y - 2.0), Color(0.39, 0.91, 1.0, 0.28), 5.0)
	# Hanging neon cables every so often for depth.
	for x in [230.0, 900.0, 1350.0, 1980.0]:
		draw_line(Vector2(x, ground.position.y + 30.0), Vector2(x + 30.0, ground.position.y + 42.0), Color(0.99, 0.75, 0.25, 0.22), 2.0, true)
		draw_circle(Vector2(x + 30.0, ground.position.y + 42.0), 3.0, Color("#fbbf24"))
	# Floating platforms.
	for idx in range(1, SOLIDS.size()):
		var rect: Rect2 = SOLIDS[idx]
		draw_rect(Rect2(rect.position.x + 6.0, rect.end.y, rect.size.x - 12.0, 10.0), Color(0.01, 0.03, 0.08, 0.55))
		draw_rect(rect, Color("#17233d"))
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 6.0), Color("#1e3a5f"))
		draw_line(Vector2(rect.position.x + 4.0, rect.position.y), Vector2(rect.end.x - 4.0, rect.position.y), Color("#5eead4"), 3.0)
		draw_line(Vector2(rect.position.x + 4.0, rect.position.y - 2.0), Vector2(rect.end.x - 4.0, rect.position.y - 2.0), Color(0.37, 0.92, 0.83, 0.25), 5.0)
		draw_rect(Rect2(rect.position.x + 8.0, rect.end.y - 5.0, 22.0, 5.0), Color("#f59e0b"))
		draw_rect(Rect2(rect.end.x - 30.0, rect.end.y - 5.0, 22.0, 5.0), Color("#f59e0b"))
		for i in range(3):
			var px: float = rect.position.x + rect.size.x * (0.3 + float(i) * 0.2)
			draw_circle(Vector2(px, rect.position.y + 12.0), 2.0, Color(0.56, 0.89, 0.98, 0.55))


func _draw_goal_portal(t: float) -> void:
	var unlocked: bool = enemy_alive_count <= 0
	var base_x: float = GOAL_CENTER_X
	var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
	var main_col: Color = Color("#34d399") if unlocked else Color("#818cf8")
	var core_col: Color = Color("#bbf7d0") if unlocked else Color("#c7d2fe")
	# Ground pad and outer glow.
	draw_rect(Rect2(base_x - 66.0, 458.0, 132.0, 10.0), Color("#0f2a2a") if unlocked else Color("#1e1b4b"))
	draw_rect(Rect2(base_x - 62.0, 458.0, 124.0, 4.0), main_col)
	draw_circle(Vector2(base_x, 360.0), 108.0 + pulse * 6.0, Color(main_col.r, main_col.g, main_col.b, 0.06 + 0.04 * pulse))
	# Portal interior.
	var inner := Rect2(base_x - 42.0, 264.0, 84.0, 196.0)
	draw_rect(inner, Color(main_col.r, main_col.g, main_col.b, 0.14))
	for i in range(7):
		var band_h: float = 196.0 / 7.0
		var shift: float = fmod(t * (60.0 if unlocked else 16.0), band_h)
		var y: float = inner.end.y - float(i) * band_h - shift
		var a: float = (0.10 + 0.10 * pulse) * (1.0 - float(i) / 9.0)
		draw_rect(Rect2(inner.position.x, maxf(y, inner.position.y), inner.size.x, minf(band_h - 4.0, maxf(y + band_h - 4.0 - inner.position.y, 0.0))), Color(core_col.r, core_col.g, core_col.b, a))
	# Spinning rings inside the gate.
	for i in range(3):
		var rr: float = 22.0 + float(i) * 13.0 + 3.0 * sin(t * 3.0 + float(i))
		draw_arc(Vector2(base_x, 362.0), rr, t * (1.4 if unlocked else 0.4) + float(i), t * (1.4 if unlocked else 0.4) + float(i) + PI * 1.35, 22, Color(core_col.r, core_col.g, core_col.b, 0.55), 3.0, true)
	# Rising chevrons when unlocked; padlock when locked.
	if unlocked:
		for i in range(3):
			var cy: float = 420.0 - fmod(t * 46.0 + float(i) * 32.0, 96.0)
			var alpha_c: float = clampf((cy - 320.0) / 84.0, 0.0, 1.0)
			draw_polyline(PackedVector2Array([
				Vector2(base_x - 14.0, cy + 8.0), Vector2(base_x, cy - 4.0), Vector2(base_x + 14.0, cy + 8.0)]), Color(0.86, 1.0, 0.9, alpha_c), 4.0, true)
	else:
		# Padlock.
		draw_rect(Rect2(base_x - 13.0, 356.0, 26.0, 22.0), Color("#e0e7ff"))
		draw_arc(Vector2(base_x, 356.0), 9.0, PI, TAU, 14, Color("#e0e7ff"), 4.0, true)
		draw_circle(Vector2(base_x, 366.0), 3.5, Color("#312e81"))
	# Pillars.
	for side in [-1.0, 1.0]:
		var px: float = base_x + side * 48.0
		draw_rect(Rect2(px - 8.0, 258.0, 16.0, 204.0), Color("#1e293b"))
		draw_rect(Rect2(px - 8.0, 258.0, 16.0, 204.0), main_col, false, 2.0)
		for k in range(5):
			var ly: float = 280.0 + float(k) * 38.0
			var lit: float = 0.45 + 0.5 * (0.5 + 0.5 * sin(t * 5.0 + float(k) + side))
			draw_rect(Rect2(px - 4.0, ly, 8.0, 14.0), Color(core_col.r, core_col.g, core_col.b, lit))
		draw_rect(Rect2(px - 12.0, 250.0, 24.0, 10.0), main_col)
	# Arch.
	draw_rect(Rect2(base_x - 56.0, 248.0, 112.0, 12.0), Color("#1e293b"))
	draw_rect(Rect2(base_x - 56.0, 248.0, 112.0, 12.0), main_col, false, 2.0)
	draw_rect(Rect2(base_x - 16.0, 243.0, 32.0, 8.0), main_col)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(base_x - 70.0, 234.0), "终点 GOAL", HORIZONTAL_ALIGNMENT_CENTER, 140.0, 22, core_col)
		draw_string(font, Vector2(base_x - 90.0, 220.0), "传送门已开启" if unlocked else "清空敌人后开启", HORIZONTAL_ALIGNMENT_CENTER, 180.0, 14, Color(main_col.r, main_col.g, main_col.b, 0.9))


func _draw_popups() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	for p in _popups:
		var age: float = float(p["age"])
		var life: float = float(p["life"])
		var alpha: float = clampf(1.0 - age / life, 0.0, 1.0)
		var pos: Vector2 = p["pos"] + Vector2(0.0, -age * 42.0)
		var col: Color = p["color"]
		var text: String = str(p["text"])
		draw_string(font, pos + Vector2(-60.0 + 1.5, 1.5), text, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 19, Color(0.02, 0.03, 0.08, alpha * 0.9))
		draw_string(font, pos + Vector2(-60.0, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 19, Color(col.r, col.g, col.b, alpha))
