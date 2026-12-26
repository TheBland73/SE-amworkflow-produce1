extends Node2D
## MeleeCharger: Idle -> Windup -> Charge -> Recover -> Idle (Dead on kill).
## Telegraphs a short windup, then rushes horizontally at melee_charge_speed
## for a contact hit that deals melee_damage, and is vulnerable while recovering.
## Local origin = feet. All attack numbers come from Tuning.

signal died(enemy)

enum State { Idle, Windup, Charge, Recover, Dead }

const GRAVITY := 1700.0
const MAX_FALL := 900.0
const HALF_W := 20.0
const WINDUP_MS := 420.0
const CHARGE_MS := 560.0
const AGGRO_X := 360.0
const AGGRO_Y := 92.0
const MAX_HP := 8

var level: Node = null
var state: int = State.Idle
var state_timer_ms: float = 0.0
var hp: int = MAX_HP
var max_hp: int = MAX_HP
var dead: bool = false
var facing: int = 1
var charge_speed: float = 260.0
var charge_damage: int = 1
var recover_ms: float = 800.0
var flash_amount: float = 0.0
var vel_y: float = 0.0
var on_floor: bool = false
var _hit_player_this_charge: bool = false
var _anim: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	z_index = 3
	charge_speed = float(Tuning.get_value("melee_charge_speed", 260.0))
	charge_damage = int(Tuning.get_value("melee_damage", 1))
	recover_ms = float(Tuning.get_value("melee_recover_ms", 800.0))


func get_hurt_rect() -> Rect2:
	return Rect2(position.x - HALF_W - 2.0, position.y - 46.0, (HALF_W + 2.0) * 2.0, 46.0)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_anim += delta
	if Flow.state != Flow.FlowState.Playing or Flow.is_input_locked():
		return
	var dt_ms: float = delta * 1000.0
	var player = level.player if level != null else null
	var can_target: bool = player != null and is_instance_valid(player) and player.alive
	match state:
		State.Idle:
			_apply_gravity(delta)
			if can_target:
				var dx: float = player.position.x - position.x
				var dy: float = player.position.y - position.y
				if absf(dx) <= AGGRO_X and absf(dy) <= AGGRO_Y:
					facing = 1 if dx >= 0.0 else -1
					state = State.Windup
					state_timer_ms = WINDUP_MS
		State.Windup:
			_apply_gravity(delta)
			state_timer_ms -= dt_ms
			if state_timer_ms <= 0.0:
				state = State.Charge
				state_timer_ms = CHARGE_MS
				_hit_player_this_charge = false
				Log.info("MeleeCharger charge dmg=%d speed=%.1f" % [charge_damage, charge_speed])
		State.Charge:
			state_timer_ms -= dt_ms
			var nx: float = position.x + float(facing) * charge_speed * delta
			var hit_wall: bool = false
			if nx < 34.0:
				nx = 34.0
				hit_wall = true
			elif nx > 2526.0:
				nx = 2526.0
				hit_wall = true
			position.x = nx
			_apply_gravity(delta)
			if can_target and not _hit_player_this_charge:
				if get_hurt_rect().intersects(player.get_hurt_rect()):
					_hit_player_this_charge = true
					player.take_damage(charge_damage, position.x)
					if not is_instance_valid(self) or dead:
						return
			if state_timer_ms <= 0.0 or hit_wall:
				state = State.Recover
				state_timer_ms = recover_ms
		State.Recover:
			_apply_gravity(delta)
			state_timer_ms -= dt_ms
			if state_timer_ms <= 0.0:
				state = State.Idle
	queue_redraw()


func _apply_gravity(delta: float) -> void:
	if level == null:
		return
	var prev_y: float = position.y
	vel_y = minf(vel_y + GRAVITY * delta, MAX_FALL)
	var new_y: float = prev_y + vel_y * delta
	on_floor = false
	if vel_y >= 0.0:
		var best_top: float = INF
		for solid in level.SOLIDS:
			var rect: Rect2 = solid
			if position.x + HALF_W > rect.position.x and position.x - HALF_W < rect.end.x:
				var top: float = rect.position.y
				if prev_y <= top + 0.6 and new_y >= top and top < best_top:
					best_top = top
		if best_top < INF:
			new_y = best_top
			vel_y = 0.0
			on_floor = true
	position.y = new_y


func take_damage(amount: int, source_dir: int = 0) -> void:
	if dead:
		return
	hp = maxi(0, hp - amount)
	Feedback.apply({"target": self, "kind": "hit", "sound": "hit"})
	if level != null:
		level.add_popup(position + Vector2(0.0, -58.0), "-%d" % amount, Color("#fde047"))
	Log.info("MeleeCharger hit dmg=%d hp=%d/%d state=%d" % [amount, hp, max_hp, state])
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
	var shake_x: float = 0.0
	if state == State.Windup:
		shake_x = sin(_anim * 75.0) * 2.6
	var lean: float = 5.0 if state == State.Charge else 0.0
	var dim: float = 0.62 if state == State.Recover else 1.0
	draw_set_transform(Vector2(shake_x, 0.0), 0.0, Vector2(float(facing), 1.0))
	draw_circle(Vector2(0.0, 2.0), 25.0, Color(0.0, 0.0, 0.0, 0.3))
	# Charge speed lines.
	if state == State.Charge:
		for i in range(4):
			var ly: float = -38.0 + float(i) * 9.0
			draw_line(Vector2(-38.0 - float(i) * 9.0, ly), Vector2(-78.0 - float(i) * 14.0, ly),
				Color(1.0, 0.72, 0.3, 0.7), 3.0, true)
	# Tail.
	var wag: float = sin(_anim * 9.0) * 5.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(-20.0, -30.0), Vector2(-42.0, -40.0 + wag), Vector2(-34.0, -18.0 + wag * 0.5), Vector2(-18.0, -20.0)]),
		_lc(Color("#991b1b") * dim))
	# Back spikes.
	for i in range(3):
		var sx: float = -16.0 + float(i) * 12.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx, -40.0), Vector2(sx + 6.0, -52.0), Vector2(sx + 11.0, -40.0)]),
			_lc(Color("#fb923c") if state == State.Charge or state == State.Windup else Color("#7f1d1d")))
	# Legs.
	var step: float = sin(_anim * 18.0) * 3.0 if state == State.Charge else 0.0
	draw_rect(Rect2(-17.0 + step, -15.0, 11.0, 15.0), _lc(Color("#7f1d1d") * dim))
	draw_rect(Rect2(6.0 - step, -15.0 + lean * 0.4, 11.0, 15.0), _lc(Color("#991b1b") * dim))
	draw_rect(Rect2(-19.0 + step, -4.0, 14.0, 4.0), _lc(Color("#fde68a") * dim))
	draw_rect(Rect2(5.0 - step, -4.0, 14.0, 4.0), _lc(Color("#fde68a") * dim))
	# Body.
	draw_rect(Rect2(-24.0 + lean, -42.0, 44.0, 30.0), _lc(Color("#b91c1c") * dim))
	draw_rect(Rect2(-24.0 + lean, -42.0, 44.0, 6.0), _lc(Color("#ef4444") * dim))
	draw_rect(Rect2(-14.0 + lean, -22.0, 26.0, 8.0), _lc(Color("#fca5a5") * dim))
	draw_line(Vector2(-10.0 + lean, -34.0), Vector2(8.0 + lean, -34.0), _lc(Color("#7f1d1d") * dim), 2.0)
	# Horn + head.
	draw_colored_polygon(PackedVector2Array([
		Vector2(14.0 - 6.0 + lean, -42.0), Vector2(6.0 + lean, -58.0), Vector2(20.0 + lean, -46.0)]),
		_lc(Color("#fde68a") * dim))
	draw_circle(Vector2(22.0 + lean, -32.0), 14.0, _lc(Color("#dc2626") * dim))
	draw_rect(Rect2(24.0 + lean, -26.0, 14.0, 6.0), _lc(Color("#450a0a") * dim))
	var eye_col: Color = Color("#fef08a") if state != State.Charge else Color("#ffffff")
	draw_circle(Vector2(27.0 + lean, -36.0), 4.2, _lc(eye_col))
	draw_circle(Vector2(28.0 + lean, -37.0), 1.6, _lc(Color("#7f1d1d")))
	# Windup aura.
	if state == State.Windup:
		var pulse: float = 0.5 + 0.5 * sin(_anim * 28.0)
		draw_arc(Vector2(0.0, -26.0), 34.0 + pulse * 5.0, 0.0, TAU, 26, Color(1.0, 0.6, 0.2, 0.55 + 0.3 * pulse), 2.5, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Exclamation telegraph (unflipped).
	if state == State.Windup:
		var ty: float = -70.0 + sin(_anim * 24.0) * 2.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, ty - 13.0), Vector2(11.0, ty), Vector2(0.0, ty + 13.0), Vector2(-11.0, ty)]), Color("#fde047"))
		draw_rect(Rect2(-2.0, ty - 7.0, 4.0, 8.0), Color("#7c2d12"))
		draw_rect(Rect2(-2.0, ty + 3.0, 4.0, 4.0), Color("#7c2d12"))
	# Health bar once damaged.
	_draw_health_bar(-72.0)


func _draw_health_bar(y: float) -> void:
	if hp >= max_hp or hp <= 0:
		return
	var w: float = 48.0
	var ratio: float = float(hp) / float(max_hp)
	draw_rect(Rect2(-w * 0.5 - 1.0, y - 1.0, w + 2.0, 7.0), Color(0.02, 0.04, 0.1, 0.85))
	draw_rect(Rect2(-w * 0.5, y, w * ratio, 5.0), Color("#fb7185"))
