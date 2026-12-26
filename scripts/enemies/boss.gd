extends Node2D
## FURNACE WARDEN - three-phase furnace colossus.
## Phase 1: aimed ash fans + sparse perimeter ring.
## Phase 2: tighter aimed pairs + rotating prism ring.
## Phase 3: overdrive five-shot fans + paired spiral streams.

const PHASE_COUNT := 3
const PHASE_HP := 24
const MAX_TOTAL_HP := 72

var game = null
var enemy_type := "boss"
var display_name := "FURNACE WARDEN"
var active := true
var dead := false
var phase := 1
var hp := PHASE_HP
var max_hp := PHASE_HP
var score_value := 5000
var base_x := 4980.0
var base_y := 468.0
var t := 0.0
var hit_flash := 0.0
var transitioning := false
var transition_timer := 0.0
var transition_next_phase := 2
var attack_timer := 1.25
var spiral_timer := 0.8
var spiral_shots := 0
var spiral_tick := 0.0
var spiral_step := 0
var volley_count := 0
var ring_count := 0
var spiral_count := 0
var phase_log: Array[String] = []
var hits_taken := 0

func _ready() -> void:
	add_to_group("enemies")
	z_index = 5
	queue_redraw()

func reset_boss() -> void:
	dead = false
	active = true
	phase = 1
	hp = PHASE_HP
	max_hp = PHASE_HP
	hit_flash = 0.0
	transitioning = false
	transition_timer = 0.0
	attack_timer = 1.25
	spiral_timer = 0.8
	spiral_shots = 0
	spiral_tick = 0.0
	spiral_step = 0
	volley_count = 0
	ring_count = 0
	spiral_count = 0
	phase_log.clear()
	hits_taken = 0
	position = Vector2(base_x, base_y)
	modulate = Color.WHITE
	queue_redraw()

func _physics_process(delta: float) -> void:
	if dead or game == null or not game.is_playing():
		return
	t += delta
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	if transitioning:
		transition_timer -= delta
		position = Vector2(base_x + sin(t * 74.0) * 7.0, base_y + sin(t * 15.0) * 10.0)
		var flicker := 0.82 if int(t * 19.0) % 2 == 0 else 1.0
		modulate = Color(1.7 * flicker, 1.3 * flicker, 1.5 * flicker, 1.0)
		queue_redraw()
		if transition_timer <= 0.0:
			transitioning = false
			phase = transition_next_phase
			hp = PHASE_HP
			attack_timer = 1.1
			spiral_timer = 0.65
			spiral_shots = 0
			volley_count = 0
			ring_count = 0
			modulate = Color.WHITE
			game.on_boss_phase_started(phase)
			game.spawn_burst(global_position, _core_color(), 20, 320.0, phase)
			game.add_shake(0.25, 5.0)
			queue_redraw()
		return
	# Slow lateral tracking keeps the arena lively while leaving dodge room.
	var player_x: float = game.get_player_center().x
	var target_x := clampf(base_x + (player_x - base_x) * 0.28, 4800.0, 5160.0)
	position.x = move_toward(position.x, target_x, 38.0 * delta)
	position.y = base_y + sin(t * 2.1) * 14.0
	modulate = Color(2.4, 2.4, 2.4) if hit_flash > 0.0 else Color.WHITE
	queue_redraw()
	attack_timer -= delta
	match phase:
		1:
			if attack_timer <= 0.0:
				attack_timer = 1.30
				_fire_aimed_fan(3, 0.22, 275.0)
				if volley_count % 3 == 2:
					_fire_ring(6, 218.0, false)
				volley_count += 1
		2:
			if attack_timer <= 0.0:
				attack_timer = 1.0
				_fire_aimed_fan(2, 0.13, 312.0)
				volley_count += 1
			spiral_timer -= delta
			if spiral_timer <= 0.0:
				spiral_timer = 1.65
				_fire_ring(10, 232.0, true)
		3:
			if attack_timer <= 0.0:
				attack_timer = 1.25
				_fire_aimed_fan(5, 0.22, 286.0)
				volley_count += 1
			spiral_timer -= delta
			if spiral_timer <= 0.0 and spiral_shots <= 0:
				spiral_timer = 1.55
				spiral_shots = 7
				spiral_tick = 0.0
				spiral_step += 1
				spiral_count += 1
			if spiral_shots > 0:
				spiral_tick -= delta
				if spiral_tick <= 0.0:
					spiral_tick = 0.10
					spiral_shots -= 1
					var base_angle := t * 2.2 + float(spiral_step) * 0.63 + float(7 - spiral_shots) * 0.43
					for arm in range(2):
						var direction := Vector2.from_angle(base_angle + float(arm) * PI)
						game.spawn_enemy_bullet(global_position + direction * 70.0, direction, 245.0, 1, 3.8)

func _fire_aimed_fan(count: int, spread: float, bullet_speed: float) -> void:
	var origin := global_position + Vector2(0.0, 42.0)
	var base_angle: float = (game.get_player_center() - origin).angle()
	for i in range(count):
		var offset := 0.0
		if count > 1:
			offset = lerpf(-spread, spread, float(i) / float(count - 1))
		var direction := Vector2.from_angle(base_angle + offset)
		game.spawn_enemy_bullet(origin + direction * 30.0, direction, bullet_speed, 1, 4.2)
	game.spawn_burst(origin, _core_color(), 4, 110.0, volley_count + 5)
	game.play_sfx("hit")

func _fire_ring(count: int, bullet_speed: float, rotating: bool) -> void:
	var offset_angle := t * 0.55 if rotating else 0.0
	for i in range(count):
		var angle := float(i) * TAU / float(count) + offset_angle
		var direction := Vector2.from_angle(angle)
		game.spawn_enemy_bullet(global_position + direction * 68.0, direction, bullet_speed, 1, 3.9)
	ring_count += 1
	game.spawn_burst(global_position, _core_color(), 5, 150.0, ring_count)
	game.play_sfx("hit")

func _core_color() -> Color:
	if phase == 1:
		return Color("#52F2DE")
	if phase == 2:
		return Color("#FF9E45")
	return Color("#FFF17A")

func get_hurt_rect() -> Rect2:
	# Match the visible silhouette, from swept horns down through the exhaust keel.
	return Rect2(global_position.x - 112.0, global_position.y - 90.0, 224.0, 202.0)

func get_contact_rect() -> Rect2:
	return Rect2(global_position.x - 68.0, global_position.y - 50.0, 136.0, 102.0)

func take_damage(amount: int = 1, _from: Vector2 = Vector2.ZERO) -> void:
	if dead or not active or transitioning or game == null or not game.is_playing():
		return
	hp = maxi(0, hp - amount)
	hits_taken += 1
	hit_flash = 0.08
	if hp > 0:
		return
	phase_log.append("phase_%d_depleted" % phase)
	if phase < PHASE_COUNT:
		transitioning = true
		transition_timer = 1.45
		transition_next_phase = phase + 1
		spiral_shots = 0
		game.on_boss_phase_break(phase)
	else:
		dead = true
		active = false
		game.on_boss_defeated()

func _px(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)

func _diamond(cx: float, cy: float, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, cy - radius), Vector2(cx + radius, cy),
		Vector2(cx, cy + radius), Vector2(cx - radius, cy)
	]), color)

func _palette() -> Dictionary:
	if phase == 1:
		return {
			"armor": Color("#3C2F66"), "hi": Color("#7766C4"), "lo": Color("#22183F"),
			"trim": Color("#FFB347"), "core": Color("#52F2DE"), "core_hi": Color("#E8FFFB"),
			"flame": Color("#52E8E0"), "flame_hi": Color("#D2FFF7"),
		}
	if phase == 2:
		return {
			"armor": Color("#4B254F"), "hi": Color("#A24E88"), "lo": Color("#28142F"),
			"trim": Color("#FFD166"), "core": Color("#FF9E45"), "core_hi": Color("#FFF0C2"),
			"flame": Color("#FF9E45"), "flame_hi": Color("#FFE08A"),
		}
	return {
		"armor": Color("#4C1E2E"), "hi": Color("#C24342"), "lo": Color("#29101B"),
		"trim": Color("#FFE08A"), "core": Color("#FFF17A"), "core_hi": Color("#FFFFFF"),
		"flame": Color("#FF6B3D"), "flame_hi": Color("#FFF17A"),
	}

func _draw() -> void:
	var p := _palette()
	var armor: Color = p["armor"]
	var hi: Color = p["hi"]
	var lo: Color = p["lo"]
	var trim: Color = p["trim"]
	var core: Color = p["core"]
	var core_hi: Color = p["core_hi"]
	var flame: Color = p["flame"]
	var flame_hi: Color = p["flame_hi"]
	var outline := Color("#110B1B")
	var socket := Color("#0D0918")
	var flicker := sin(t * 24.0) * 5.0
	# Twin exhaust plumes first, behind the keel.
	for ex in [-50.0, 38.0]:
		_px(ex - 2.0, 80.0, 28.0, 10.0, Color(flame.darkened(0.3), 0.85))
		_px(ex + 2.0, 88.0, 20.0, 14.0 + flicker, Color(flame, 0.85))
		_px(ex + 6.0, 96.0, 12.0, 14.0 + absf(flicker), Color(flame_hi, 0.9))
		if phase == 3:
			_px(ex - 6.0, 82.0, 36.0, 6.0, Color(flame, 0.45))
	# Swept furnace horns.
	for side in [-1.0, 1.0]:
		var hx := -108.0 if side < 0.0 else 78.0
		_px(hx, -74.0, 30.0, 20.0, outline)
		_px(hx - (8.0 if side < 0.0 else 0.0), -90.0, 30.0, 20.0, outline)
		_px(hx + (4.0 if side < 0.0 else 2.0), -102.0, 20.0, 16.0, outline)
		_px(hx + 4.0, -70.0, 22.0, 12.0, trim.darkened(0.35))
		_px(hx - (2.0 if side < 0.0 else 4.0), -86.0, 22.0, 13.0, trim.darkened(0.18))
		_px(hx + (8.0 if side < 0.0 else 8.0), -98.0, 12.0, 10.0, trim)
		_px(hx + (10.0 if side < 0.0 else 10.0), -98.0, 8.0, 4.0, Color("#FFF4D6"))
	# Outboard pods and charged vents.
	_px(-112.0, -30.0, 42.0, 68.0, outline)
	_px(70.0, -30.0, 42.0, 68.0, outline)
	_px(-108.0, -26.0, 34.0, 60.0, lo)
	_px(74.0, -26.0, 34.0, 60.0, lo)
	_px(-108.0, -26.0, 34.0, 9.0, armor)
	_px(74.0, -26.0, 34.0, 9.0, armor)
	_px(-104.0, -16.0, 24.0, 28.0, armor)
	_px(80.0, -16.0, 24.0, 28.0, armor)
	_px(-104.0, -16.0, 24.0, 4.0, hi)
	_px(80.0, -16.0, 24.0, 4.0, hi)
	_px(-104.0, 8.0, 24.0, 8.0, socket)
	_px(80.0, 8.0, 24.0, 8.0, socket)
	_px(-100.0, 10.0, 16.0, 4.0, core)
	_px(84.0, 10.0, 16.0, 4.0, core)
	_px(-96.0, 30.0, 10.0, 10.0, trim.darkened(0.3))
	_px(86.0, 30.0, 10.0, 10.0, trim.darkened(0.3))
	_px(-94.0, 30.0, 6.0, 4.0, trim)
	_px(88.0, 30.0, 6.0, 4.0, trim)
	# Stepped armour silhouette (dark hull first, inset plates second).
	_px(-42.0, -72.0, 84.0, 16.0, outline)
	_px(-56.0, -64.0, 112.0, 14.0, outline)
	_px(-68.0, -52.0, 136.0, 16.0, outline)
	_px(-78.0, -40.0, 156.0, 84.0, outline)
	_px(-70.0, 40.0, 140.0, 18.0, outline)
	_px(-54.0, 56.0, 108.0, 16.0, outline)
	_px(-36.0, -66.0, 72.0, 10.0, armor)
	_px(-48.0, -60.0, 96.0, 10.0, armor)
	_px(-62.0, -48.0, 124.0, 14.0, armor)
	_px(-72.0, -36.0, 144.0, 74.0, armor)
	_px(-64.0, 42.0, 128.0, 10.0, lo)
	_px(-48.0, 50.0, 96.0, 8.0, lo)
	# Crown and cheek highlights keep the plating legible in motion.
	_px(-36.0, -66.0, 72.0, 4.0, hi)
	_px(-48.0, -60.0, 38.0, 4.0, hi)
	_px(-62.0, -48.0, 124.0, 4.0, hi.darkened(0.2))
	_px(-72.0, -36.0, 6.0, 66.0, hi.darkened(0.25))
	_px(66.0, -36.0, 6.0, 66.0, lo)
	_px(-62.0, 30.0, 124.0, 5.0, trim.darkened(0.1))
	_px(-64.0, 42.0, 128.0, 4.0, trim.darkened(0.32))
	_px(-34.0, -60.0, 4.0, 10.0, outline)
	_px(30.0, -60.0, 4.0, 10.0, outline)
	_px(-60.0, -30.0, 18.0, 56.0, lo)
	_px(42.0, -30.0, 18.0, 56.0, lo)
	for i in range(4):
		var gy := -24.0 + float(i) * 13.0
		_px(-58.0, gy, 12.0, 4.0, hi if i % 2 == 0 else hi.darkened(0.3))
		_px(46.0, gy, 12.0, 4.0, lo.lightened(0.18) if i % 2 == 0 else lo)
	_px(-58.0, 30.0, 22.0, 6.0, trim.darkened(0.15))
	_px(36.0, 30.0, 22.0, 6.0, trim.darkened(0.15))
	# Twin furnace visors.
	_px(-58.0, -44.0, 40.0, 18.0, outline)
	_px(18.0, -44.0, 40.0, 18.0, outline)
	_px(-54.0, -40.0, 32.0, 10.0, Color("#2A0D1D"))
	_px(22.0, -40.0, 32.0, 10.0, Color("#2A0D1D"))
	_px(-52.0, -38.0, 26.0, 6.0, Color("#FF4F6D"))
	_px(26.0, -38.0, 26.0, 6.0, Color("#FF4F6D"))
	_px(-50.0, -38.0, 12.0, 2.0, Color("#FFE0D9"))
	_px(28.0, -38.0, 12.0, 2.0, Color("#FFE0D9"))
	_px(-44.0, -30.0, 8.0, 4.0, Color("#991F3A"))
	_px(36.0, -30.0, 8.0, 4.0, Color("#991F3A"))
	# Brow jewel.
	_diamond(0.0, -52.0, 9.0, outline)
	_diamond(0.0, -52.0, 6.0, trim)
	_diamond(0.0, -52.0, 3.0, core_hi)
	# Reactor socket and clamps.
	_px(-42.0, -20.0, 84.0, 58.0, outline)
	_px(-38.0, -24.0, 76.0, 66.0, outline)
	_px(-36.0, -22.0, 72.0, 58.0, hi.darkened(0.3))
	_px(-32.0, -18.0, 64.0, 50.0, socket)
	_px(-36.0, -8.0, 8.0, 28.0, hi)
	_px(28.0, -8.0, 8.0, 28.0, hi)
	_px(-14.0, -24.0, 28.0, 8.0, hi)
	_px(-14.0, 28.0, 28.0, 8.0, hi)
	_px(-8.0, 29.0, 16.0, 4.0, trim)
	# Pulsing four-point reactor core.
	var pulse := 1.8 * sin(t * 5.5)
	_diamond(0.0, 4.0, 38.0 + pulse, Color(core, 0.10))
	_diamond(0.0, 4.0, 32.0 + pulse * 0.6, Color(core, 0.20))
	_diamond(0.0, 4.0, 25.0, core)
	_diamond(0.0, 4.0, 14.0, core_hi)
	_diamond(0.0, 4.0, 6.0, Color.WHITE)
	_px(-26.0, -14.0, 5.0, 5.0, core)
	_px(21.0, 22.0, 5.0, 5.0, core)
	# Lower grille with alternating furnace teeth.
	_px(-44.0, 42.0, 88.0, 12.0, socket)
	for i in range(6):
		var grille := trim if i % 2 == 0 else armor.darkened(0.15)
		_px(-40.0 + float(i) * 14.0, 44.0, 10.0, 7.0, grille)
	# Phase 3 overdrive cracks glow around the reactor ring.
	if phase == 3:
		var jitter := int(sin(t * 34.0) * 2.0)
		_px(-50.0 + jitter, 16.0, 12.0, 4.0, Color("#FFF17A"))
		_px(-58.0, 20.0, 8.0, 4.0, Color("#FF6B3D"))
		_px(38.0 - jitter, 14.0, 12.0, 4.0, Color("#FFF17A"))
		_px(50.0, 18.0, 8.0, 4.0, Color("#FF6B3D"))
		_px(-62.0, -42.0, 8.0, 8.0, trim)
		_px(54.0, -42.0, 8.0, 8.0, trim)
		_px(-66.0, 58.0, 6.0, 8.0 + absf(flicker), Color("#FF6B3D", 0.7))
		_px(60.0, 58.0, 6.0, 8.0 + absf(flicker), Color("#FF6B3D", 0.7))
