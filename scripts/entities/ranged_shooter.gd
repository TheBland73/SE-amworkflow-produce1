extends Node2D
## RangedShooter: Aim -> Windup (telegraph laser) -> Fire -> Cooldown -> Aim.
## Stationary perch gunner that leads a projectile at the player's current
## position. All attack numbers come from Tuning. Local origin = feet.

signal died(enemy)

enum State { Aim, Windup, Fire, Cooldown, Dead }

const DETECT_X := 620.0
const DETECT_Y := 235.0
const FIRE_RECOVER_MS := 180.0
const MAX_HP := 6

var level: Node = null
var state: int = State.Aim
var state_timer_ms: float = 0.0
var hp: int = MAX_HP
var max_hp: int = MAX_HP
var dead: bool = false
var facing: int = -1
var windup_ms: float = 400.0
var cooldown_ms: float = 1500.0
var shot_damage: int = 1
var shot_speed: float = 320.0
var flash_amount: float = 0.0
var _aim_point: Vector2 = Vector2.ZERO
var _anim: float = 0.0
var _muzzle_ms: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	z_index = 3
	windup_ms = float(Tuning.get_value("range_windup_ms", 400))
	cooldown_ms = float(Tuning.get_value("range_cooldown_ms", 1500))
	shot_damage = int(Tuning.get_value("ranged_damage", 1))
	shot_speed = float(Tuning.get_value("projectile_speed", 320.0))


func get_hurt_rect() -> Rect2:
	return Rect2(position.x - 19.0, position.y - 50.0, 38.0, 50.0)


func _muzzle() -> Vector2:
	return position + Vector2(float(facing) * 24.0, -34.0)


func _player_center(player: Node2D) -> Vector2:
	return player.position + Vector2(0.0, -22.0)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_anim += delta
	_muzzle_ms = maxf(0.0, _muzzle_ms - delta * 1000.0)
	if Flow.state != Flow.FlowState.Playing or Flow.is_input_locked():
		return
	var dt_ms: float = delta * 1000.0
	var player = level.player if level != null else null
	var can_target: bool = player != null and is_instance_valid(player) and player.alive
	match state:
		State.Aim:
			if can_target:
				var dx: float = player.position.x - position.x
				var dy: float = player.position.y - position.y
				if absf(dx) > 4.0:
					facing = 1 if dx >= 0.0 else -1
				if absf(dx) <= DETECT_X and absf(dy) <= DETECT_Y:
					state = State.Windup
					state_timer_ms = windup_ms
					_aim_point = _player_center(player)
		State.Windup:
			state_timer_ms -= dt_ms
			if can_target:
				if absf(player.position.x - position.x) > 4.0:
					facing = 1 if player.position.x > position.x else -1
				_aim_point = _player_center(player)
			if state_timer_ms <= 0.0:
				_fire()
				state = State.Fire
				state_timer_ms = FIRE_RECOVER_MS
		State.Fire:
			state_timer_ms -= dt_ms
			if state_timer_ms <= 0.0:
				state = State.Cooldown
				state_timer_ms = cooldown_ms
		State.Cooldown:
			state_timer_ms -= dt_ms
			if can_target and absf(player.position.x - position.x) > 4.0:
				facing = 1 if player.position.x > position.x else -1
			if state_timer_ms <= 0.0:
				state = State.Aim
	queue_redraw()


func _fire() -> void:
	var origin: Vector2 = _muzzle()
	var dir: Vector2 = (_aim_point - origin).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(float(facing), 0.0)
	_muzzle_ms = 160.0
	if level != null:
		level.spawn_projectile({
			"team": "enemy", "kind": "enemy", "position": origin,
			"velocity": dir * shot_speed, "damage": shot_damage,
			"lifetime": 4.5, "half_size": Vector2(8.0, 8.0), "pierce": false,
		})
	Log.info("RangedShooter fire dmg=%d speed=%.1f facing=%d" % [shot_damage, shot_speed, facing])


func take_damage(amount: int, source_dir: int = 0) -> void:
	if dead:
		return
	hp = maxi(0, hp - amount)
	Feedback.apply({"target": self, "kind": "hit", "sound": "hit"})
	if level != null:
		level.add_popup(position + Vector2(0.0, -62.0), "-%d" % amount, Color("#fde047"))
	Log.info("RangedShooter hit dmg=%d hp=%d/%d state=%d" % [amount, hp, max_hp, state])
	if hp <= 0:
		_die()
	queue_redraw()


func _die() -> void:
	if dead:
		return
	dead = true
	state = State.Dead
	died.emit(self)
	queue_free()


func _lc(col: Color) -> Color:
	return col.lerp(Color.WHITE, clampf(flash_amount, 0.0, 1.0))


func _draw() -> void:
	if dead:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Telegraph laser while winding up.
	if state == State.Windup:
		var m: Vector2 = Vector2(float(facing) * 24.0, -34.0)
		var aim_local: Vector2 = _aim_point - position
		var delta_v: Vector2 = aim_local - m
		var total: float = maxf(delta_v.length(), 1.0)
		var dir: Vector2 = delta_v / total
		var dash_on: float = 14.0
		var gap: float = 10.0
		var travelled: float = -fmod(_anim * 120.0, dash_on + gap)
		var alpha_pulse: float = 0.45 + 0.35 * sin(_anim * 26.0)
		while travelled < total:
			var s: float = maxf(travelled, 0.0)
			var e: float = minf(travelled + dash_on, total)
			if e > s:
				draw_line(m + dir * s, m + dir * e, Color(1.0, 0.45, 0.25, alpha_pulse), 2.0, true)
			travelled += dash_on + gap
		draw_arc(aim_local, 11.0 + 2.0 * sin(_anim * 20.0), 0.0, TAU, 20, Color(1.0, 0.6, 0.3, 0.8), 2.0, true)
		draw_circle(aim_local, 3.0, Color(1.0, 0.85, 0.6, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(facing), 1.0))
	draw_circle(Vector2(0.0, 2.0), 21.0, Color(0.0, 0.0, 0.0, 0.3))
	# Base + pedestal.
	draw_rect(Rect2(-17.0, -8.0, 34.0, 8.0), _lc(Color("#312e81")))
	# Cloak / robe.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-18.0, -8.0), Vector2(-15.0, -40.0), Vector2(-8.0, -50.0), Vector2(9.0, -50.0),
		Vector2(16.0, -38.0), Vector2(19.0, -8.0)]), _lc(Color("#5b21b6")))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-4.0, -40.0), Vector2(14.0, -36.0), Vector2(16.0, -10.0), Vector2(-2.0, -10.0)]),
		_lc(Color("#7c3aed")))
	draw_line(Vector2(-14.0, -28.0), Vector2(8.0, -28.0), _lc(Color("#c4b5fd")), 2.0, true)
	draw_rect(Rect2(-15.0, -12.0, 30.0, 5.0), _lc(Color("#fbbf24")))
	# Hood + face + eye.
	draw_circle(Vector2(2.0, -45.0), 13.5, _lc(Color("#3b0764")))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-9.0, -52.0), Vector2(2.0, -68.0), Vector2(13.0, -53.0), Vector2(12.0, -44.0), Vector2(-8.0, -44.0)]),
		_lc(Color("#4c1d95")))
	draw_rect(Rect2(-1.0, -48.0, 13.0, 6.0), _lc(Color("#1e1b4b")))
	draw_circle(Vector2(8.0, -45.0), 3.2, _lc(Color("#fb923c") if state != State.Cooldown else Color("#fda4af")))
	# Launcher arm.
	draw_rect(Rect2(8.0, -38.0, 12.0, 8.0), _lc(Color("#8b5cf6")))
	draw_rect(Rect2(16.0, -39.0, 24.0, 11.0), _lc(Color("#cbd5e1")))
	draw_rect(Rect2(34.0, -42.0, 9.0, 17.0), _lc(Color("#f59e0b")))
	draw_line(Vector2(20.0, -30.0), Vector2(20.0, -22.0), _lc(Color("#475569")), 4.0, true)
	# Charging orb at muzzle.
	if state == State.Windup:
		var progress: float = 1.0 - clampf(state_timer_ms / maxf(windup_ms, 1.0), 0.0, 1.0)
		var r: float = 4.0 + progress * 9.0
		draw_circle(Vector2(26.0, -34.0), r + 6.0, Color(1.0, 0.45, 0.2, 0.28))
		draw_circle(Vector2(26.0, -34.0), r, _lc(Color("#fdba74")))
		draw_circle(Vector2(26.0, -34.0), r * 0.5, _lc(Color("#fff7ed")))
	if _muzzle_ms > 0.0:
		var mp: Vector2 = Vector2(48.0, -34.0)
		draw_circle(mp, 15.0, Color(1.0, 0.5, 0.2, 0.4))
		draw_circle(mp, 7.0, _lc(Color("#fff7ed")))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Health bar.
	if hp < max_hp and hp > 0:
		var w: float = 46.0
		var ratio: float = float(hp) / float(max_hp)
		draw_rect(Rect2(-w * 0.5 - 1.0, -76.0, w + 2.0, 7.0), Color(0.02, 0.04, 0.1, 0.85))
		draw_rect(Rect2(-w * 0.5, -75.0, w * ratio, 5.0), Color("#fb7185"))
