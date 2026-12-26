extends Node2D
## One-shot heal pickup. Auto-collected when the player's centre enters
## pickup_radius. A consumed pickup ignores every later trigger and logs
## E_PICKUP_ALREADY_CONSUMED; the node removes itself at the end of the frame.
## pickup_type / pickup_radius / pickup_heal_amount / pickup_buff_ms come from Tuning.

signal picked_up(pickup, healed)

const E_PICKUP_ALREADY_CONSUMED := "E_PICKUP_ALREADY_CONSUMED"

var level: Node = null
var pickup_type: String = "heal"
var pickup_radius: float = 28.0
var heal_amount: int = 2
var buff_ms: int = 0
var pickup_consumed: bool = false
var flash_amount: float = 0.0
var _anim: float = 0.0
var _base_y: float = 0.0


func _ready() -> void:
	add_to_group("pickups")
	z_index = 2
	pickup_type = str(Tuning.get_value("pickup_type", "heal"))
	pickup_radius = float(Tuning.get_value("pickup_radius", 28.0))
	heal_amount = int(Tuning.get_value("pickup_heal_amount", 2))
	buff_ms = int(Tuning.get_value("pickup_buff_ms", 0))
	_base_y = position.y


func get_pickup_center() -> Vector2:
	return position


func _physics_process(delta: float) -> void:
	if pickup_consumed:
		return
	_anim += delta
	position.y = _base_y + sin(_anim * 3.2) * 3.5
	if Flow.state != Flow.FlowState.Playing or Flow.is_input_locked():
		queue_redraw()
		return
	if level != null:
		var player = level.player
		if player != null and is_instance_valid(player) and player.alive:
			var player_center: Vector2 = player.position + Vector2(0.0, -22.0)
			if player_center.distance_to(position) <= pickup_radius:
				try_pickup(player)
	queue_redraw()


## Public trigger; safe to call repeatedly. Returns true only on the first
## successful consumption.
func try_pickup(player: Node2D) -> bool:
	if pickup_consumed:
		Log.warn(E_PICKUP_ALREADY_CONSUMED, "拾取道具已被消费，忽略重复触发")
		return false
	if player == null or not is_instance_valid(player):
		return false
	if not bool(player.get("alive")):
		return false
	if Flow.state != Flow.FlowState.Playing or Flow.is_input_locked():
		return false
	pickup_consumed = true
	var before: int = int(player.get("hp"))
	var healed: int = int(player.call("heal", heal_amount))
	_anim += 0.6
	Feedback.apply({"target": self, "kind": "pickup", "sound": "pickup"})
	picked_up.emit(self, healed)
	if level != null:
		level.on_pickup_used(self, healed)
	Log.info("Pickup consumed type=%s healed=%d hp=%d->%d radius=%.1f consumed=%s" % [
		pickup_type, healed, before, int(player.get("hp")), pickup_radius, str(pickup_consumed)])
	call_deferred("_finish_consumed")
	return true


func _finish_consumed() -> void:
	visible = false
	set_physics_process(false)
	remove_from_group("pickups")
	queue_free()


func _lc(col: Color) -> Color:
	return col.lerp(Color.WHITE, clampf(flash_amount, 0.0, 1.0))


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_anim * 4.0)
	# Pickup radius ring.
	draw_arc(Vector2.ZERO, pickup_radius, 0.0, TAU, 28, Color(0.45, 0.95, 0.65, 0.18 + 0.14 * pulse), 1.5, true)
	# Glow.
	draw_circle(Vector2.ZERO, 22.0 + pulse * 3.0, Color(0.3, 0.95, 0.6, 0.16))
	draw_circle(Vector2.ZERO, 15.0, Color(0.3, 0.95, 0.6, 0.3))
	# Medkit diamond.
	var r: float = 12.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -r), Vector2(r, 0.0), Vector2(0.0, r), Vector2(-r, 0.0)]),
		_lc(Color("#10b981")))
	draw_polyline(PackedVector2Array([
		Vector2(0.0, -r), Vector2(r, 0.0), Vector2(0.0, r), Vector2(-r, 0.0), Vector2(0.0, -r)]),
		_lc(Color("#a7f3d0")), 2.0, true)
	# Cross.
	draw_rect(Rect2(-2.6, -7.5, 5.2, 15.0), _lc(Color("#f0fdf4")))
	draw_rect(Rect2(-7.5, -2.6, 15.0, 5.2), _lc(Color("#f0fdf4")))
	# Orbiting sparkles.
	for i in range(3):
		var a: float = _anim * 2.4 + float(i) * TAU / 3.0
		var sp: Vector2 = Vector2(cos(a), sin(a) * 0.7) * 21.0
		draw_circle(sp, 2.0, Color(0.99, 0.9, 0.5, 0.9))
	# Label.
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(-28.0, 40.0), "治疗 +%d" % heal_amount, HORIZONTAL_ALIGNMENT_CENTER, 56.0, 13, Color("#bbf7d0"))
