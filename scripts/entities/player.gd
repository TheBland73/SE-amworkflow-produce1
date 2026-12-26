extends Node2D
## Player: platformer movement (A/D + Space) and rhythm shooting (J / K).
## All tunable numbers come from Tuning (config/tuning.json).
## Local origin = feet (bottom-centre). Drawn procedurally with _draw().

const GRAVITY := 1700.0
const JUMP_VELOCITY := -640.0
const MAX_FALL := 980.0
const HALF_W := 13.0
const HEIGHT := 44.0
const HURT_HALF_W := 10.0
const HURT_HEIGHT := 40.0
const NORMAL_SHOT_SPEED := 760.0
const INVULN_MS := 1000.0
const HURT_STUN_MS := 170.0
const COYOTE_MS := 90.0
const JUMP_BUFFER_MS := 130.0

var level: Node = null
var max_hp: int = 5
var hp: int = 5
var speed: float = 180.0
var facing: int = 1
var vel: Vector2 = Vector2.ZERO
var on_floor: bool = true
var alive: bool = true
var hurt_count: int = 0
var invuln_ms: float = 0.0
var stun_ms: float = 0.0
var coyote_ms: float = 0.0
var jump_buffer_ms: float = 0.0
var normal_cd_ms: float = 0.0
var normal_cooldown_ms: int = 350
var skill_cd_ms: float = 0.0
var skill_cooldown_ms: int = 3000
var skill_cooldown_left_ms: int = 0
var muzzle_ms: float = 0.0
var flash_amount: float = 0.0
var _walk_phase: float = 0.0
var _idle_time: float = 0.0
var skill_cooldown_ms_total: int = 3000

const ACTION_MOVE_LEFT := &"move_left"
const ACTION_MOVE_RIGHT := &"move_right"
const ACTION_JUMP := &"jump"
const ACTION_ATTACK_NORMAL := &"attack_normal"
const ACTION_ATTACK_SKILL := &"attack_skill"
const E_SKILL_ON_COOLDOWN := "E_SKILL_ON_COOLDOWN"


func _ready() -> void:
	add_to_group("player")
	z_index = 4
	max_hp = int(Tuning.get_value("player_max_hp", 5))
	hp = max_hp
	speed = float(Tuning.get_value("player_speed", 180.0))
	normal_cooldown_ms = int(Tuning.get_value("normal_attack_cooldown_ms", 350))
	skill_cooldown_ms_total = int(Tuning.get_value("skill_cooldown_ms", 3000))
	skill_cooldown_ms = skill_cooldown_ms_total
	skill_cd_ms = 0.0
	normal_cd_ms = 0.0


func get_body_rect() -> Rect2:
	return Rect2(position.x - HALF_W, position.y - HEIGHT, HALF_W * 2.0, HEIGHT)


func get_hurt_rect() -> Rect2:
	return Rect2(position.x - HURT_HALF_W, position.y - HURT_HEIGHT, HURT_HALF_W * 2.0, HURT_HEIGHT)


func get_skill_cooldown_left_ms() -> int:
	return int(ceil(skill_cd_ms))


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if Flow.state != Flow.FlowState.Playing or Flow.is_input_locked():
		return
	var dt_ms: float = delta * 1000.0
	normal_cd_ms = maxf(0.0, normal_cd_ms - dt_ms)
	skill_cd_ms = maxf(0.0, skill_cd_ms - dt_ms)
	skill_cooldown_left_ms = int(ceil(skill_cd_ms))
	invuln_ms = maxf(0.0, invuln_ms - dt_ms)
	stun_ms = maxf(0.0, stun_ms - dt_ms)
	muzzle_ms = maxf(0.0, muzzle_ms - dt_ms)
	_idle_time += delta

	var axis: float = Input.get_axis(ACTION_MOVE_LEFT, ACTION_MOVE_RIGHT)
	if absf(axis) > 0.1:
		facing = 1 if axis > 0.0 else -1
	if stun_ms <= 0.0:
		vel.x = axis * speed
	else:
		vel.x = move_toward(vel.x, 0.0, 900.0 * delta)

	# Jump with coyote time + input buffer.
	if Input.is_action_just_pressed(ACTION_JUMP):
		jump_buffer_ms = JUMP_BUFFER_MS
	else:
		jump_buffer_ms = maxf(0.0, jump_buffer_ms - dt_ms)
	if on_floor:
		coyote_ms = COYOTE_MS
	else:
		coyote_ms = maxf(0.0, coyote_ms - dt_ms)
	if jump_buffer_ms > 0.0 and coyote_ms > 0.0:
		vel.y = JUMP_VELOCITY
		on_floor = false
		coyote_ms = 0.0
		jump_buffer_ms = 0.0

	# Attacks.
	if Input.is_action_just_pressed(ACTION_ATTACK_NORMAL):
		try_normal_attack()
	if Input.is_action_just_pressed(ACTION_ATTACK_SKILL):
		try_skill()

	# Horizontal integration (world bounds).
	position.x = clampf(position.x + vel.x * delta, 24.0, 2536.0)

	# Gravity + one-way platform landing.
	var prev_y: float = position.y
	vel.y = minf(vel.y + GRAVITY * delta, MAX_FALL)
	var new_y: float = prev_y + vel.y * delta
	on_floor = false
	if vel.y >= 0.0 and level != null:
		var best_top: float = INF
		for solid in level.SOLIDS:
			var rect: Rect2 = solid
			if position.x + HALF_W > rect.position.x and position.x - HALF_W < rect.end.x:
				var top: float = rect.position.y
				if prev_y <= top + 0.6 and new_y >= top and top < best_top:
					best_top = top
		if best_top < INF:
			new_y = best_top
			vel.y = 0.0
			on_floor = true
	position.y = new_y

	if on_floor and absf(vel.x) > 5.0:
		_walk_phase += delta * 13.0
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, minf(1.0, delta * 10.0))
	queue_redraw()


## J: ordinary shot, consumes normal_attack_cooldown_ms and deals normal_attack_damage.
func try_normal_attack() -> bool:
	if not alive or Flow.state != Flow.FlowState.Playing or Flow.is_input_locked():
		return false
	if normal_cd_ms > 0.0:
		return false
	normal_cd_ms = float(normal_cooldown_ms)
	muzzle_ms = 90.0
	var dmg: int = int(Tuning.get_value("normal_attack_damage", 2))
	if level != null:
		level.spawn_projectile({
			"team": "player", "kind": "normal",
			"position": position + Vector2(float(facing) * 26.0, -28.0),
			"velocity": Vector2(float(facing) * NORMAL_SHOT_SPEED, 0.0),
			"damage": dmg, "lifetime": 1.15, "half_size": Vector2(8.0, 5.0), "pierce": false,
		})
	queue_redraw()
	return true


## K: piercing skill shot, gated by skill_cooldown_ms; deals skill_damage to every enemy hit.
func try_skill() -> bool:
	if not alive or Flow.state != Flow.FlowState.Playing or Flow.is_input_locked():
		return false
	if skill_cd_ms > 0.0:
		skill_cooldown_left_ms = int(ceil(skill_cd_ms))
		Log.error(E_SKILL_ON_COOLDOWN, "技能冷却中，剩余 %d ms" % skill_cooldown_left_ms)
		return false
	var dmg: int = int(Tuning.get_value("skill_damage", 4))
	var shot_speed: float = float(Tuning.get_value("skill_projectile_speed", 520.0))
	skill_cd_ms = float(skill_cooldown_ms)
	skill_cooldown_left_ms = skill_cooldown_ms
	muzzle_ms = 170.0
	AudioBank.play("skill")
	if level != null:
		level.spawn_projectile({
			"team": "player", "kind": "skill",
			"position": position + Vector2(float(facing) * 30.0, -28.0),
			"velocity": Vector2(float(facing) * shot_speed, 0.0),
			"damage": dmg, "lifetime": 1.9, "half_size": Vector2(20.0, 20.0), "pierce": true,
		})
	Log.info("Skill cast pierce dmg=%d speed=%.1f cooldown_ms=%d" % [dmg, shot_speed, skill_cooldown_ms])
	queue_redraw()
	return true


## Returns true when the hit was consumed (damage applied). Invulnerability
## frames and Result input lock drop the contact without any effect.
func take_damage(amount: int, source_x: float) -> bool:
	if not alive:
		return false
	if Flow.state != Flow.FlowState.Playing or Flow.is_input_locked():
		Flow.block_locked_input("player.take_damage")
		return false
	if invuln_ms > 0.0:
		return false
	hp = maxi(0, hp - amount)
	hurt_count += 1
	invuln_ms = INVULN_MS
	stun_ms = HURT_STUN_MS
	var dir: float = -1.0 if source_x > position.x else 1.0
	if absf(source_x - position.x) < 1.0:
		dir = -float(facing)
	vel = Vector2(dir * 230.0, -260.0)
	on_floor = false
	coyote_ms = 0.0
	Feedback.apply({"target": self, "kind": "hurt", "sound": "hurt"})
	if level != null:
		level.add_popup(position + Vector2(0.0, -62.0), "-%d" % amount, Color("#fda4af"))
	Log.info("Player hurt amount=%d hp=%d/%d invuln_ms=%.0f" % [amount, hp, max_hp, INVULN_MS])
	if hp <= 0:
		alive = false
		if level != null:
			level.on_player_died()
	queue_redraw()
	return true


## Heal applied by pickups; clamps to player_max_hp. Returns the actual amount healed.
func heal(amount: int) -> int:
	if not alive or amount <= 0:
		return 0
	var before: int = hp
	hp = mini(max_hp, hp + amount)
	return hp - before


func _lc(col: Color) -> Color:
	return col.lerp(Color.WHITE, clampf(flash_amount, 0.0, 1.0))


func _draw() -> void:
	# Hit flash always wins over the invulnerability blink so it stays visible.
	var blink: bool = invuln_ms > 0.0 and flash_amount < 0.5 and int(invuln_ms / 70.0) % 2 == 0
	if blink:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(facing), 1.0))
	var stride: float = sin(_walk_phase) * 6.0 if on_floor else 0.0
	var bob: float = absf(sin(_walk_phase)) * 1.5 if on_floor else 0.0
	var o := Vector2(0.0, -bob)
	# Scarf (behind body).
	var wave: float = sin(_idle_time * 6.0 + _walk_phase) * 5.0
	draw_colored_polygon(PackedVector2Array([
		o + Vector2(-8.0, -38.0), o + Vector2(-32.0, -33.0 + wave), o + Vector2(-42.0, -22.0 + wave),
		o + Vector2(-26.0, -24.0), o + Vector2(-6.0, -28.0)]), _lc(Color("#0ea5e9")))
	# Legs.
	draw_rect(Rect2(-9.0 + stride, -17.0, 8.0, 17.0), _lc(Color("#1d4ed8")))
	draw_rect(Rect2(1.0 - stride, -17.0, 8.0, 17.0), _lc(Color("#2563eb")))
	draw_rect(Rect2(-11.0 + stride, -4.0, 11.0, 4.0), _lc(Color("#fde68a")))
	draw_rect(Rect2(1.0 - stride, -4.0, 11.0, 4.0), _lc(Color("#fde68a")))
	# Torso armour.
	draw_rect(Rect2(-12.0, o.y - 40.0, 24.0, 26.0), _lc(Color("#0ea5e9")))
	draw_rect(Rect2(-12.0, o.y - 40.0, 24.0, 5.0), _lc(Color("#7dd3fc")))
	draw_rect(Rect2(-7.0, o.y - 34.0, 14.0, 10.0), _lc(Color("#e0f2fe")))
	draw_rect(Rect2(-12.0, o.y - 18.0, 24.0, 4.0), _lc(Color("#fbbf24")))
	# Head + visor.
	draw_circle(o + Vector2(2.0, -48.0), 10.5, _lc(Color("#0f172a")))
	draw_rect(Rect2(4.0, o.y - 52.0, 9.0, 5.0), _lc(Color("#67e8f9")))
	draw_line(o + Vector2(-5.0, -55.0), o + Vector2(6.0, -56.0), _lc(Color("#38bdf8")), 2.0, true)
	# Gun.
	draw_rect(Rect2(6.0, o.y - 32.0, 28.0, 8.0), _lc(Color("#cbd5e1")))
	draw_rect(Rect2(32.0, o.y - 33.0, 9.0, 10.0), _lc(Color("#fbbf24")))
	draw_rect(Rect2(11.0, o.y - 25.0, 7.0, 9.0), _lc(Color("#475569")))
	# Muzzle flash.
	if muzzle_ms > 0.0:
		var m: Vector2 = o + Vector2(46.0, -28.0)
		draw_circle(m, 13.0, _lc(Color(1.0, 0.75, 0.3, 0.35)))
		draw_circle(m, 7.0, _lc(Color("#fef3c7")))
		draw_line(m, m + Vector2(16.0, 0.0), _lc(Color("#fde68a")), 3.0, true)
	# Invulnerability shield ring.
	if invuln_ms > 0.0:
		var alpha: float = clampf(invuln_ms / INVULN_MS, 0.0, 1.0)
		draw_arc(Vector2(0.0, -25.0), 29.0 + 2.0 * sin(_idle_time * 20.0), 0.0, TAU, 28,
			Color(0.56, 0.89, 0.98, 0.25 + 0.45 * alpha), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
