extends Node2D
## Straight-flying projectile for both sides.
## team "player": normal bolt (stops on first enemy) or skill pierce shot.
## team "enemy": aimed bolt from RangedShooter.
## Damage values are passed in by the shooter, already read from Tuning.

var level: Node = null
var team: String = "player"
var kind: String = "normal"
var velocity: Vector2 = Vector2.ZERO
var damage: int = 1
var lifetime: float = 1.2
var age: float = 0.0
var half_size: Vector2 = Vector2(8.0, 5.0)
var pierce: bool = false
var dead: bool = false
var _hit_ids: Dictionary = {}
var _phase: float = 0.0


func _ready() -> void:
	add_to_group("projectiles")
	z_index = 5
	if kind == "skill":
		z_index = 6


func _physics_process(delta: float) -> void:
	if dead:
		return
	age += delta
	_phase += delta
	position += velocity * delta
	if age >= lifetime or position.x < -60.0 or position.x > 2620.0 or position.y < -80.0 or position.y > 640.0:
		_die()
		return
	var my_rect := Rect2(position - half_size, half_size * 2.0)
	if team == "player":
		if level == null:
			return
		var targets: Array = level.get_enemies()
		for enemy in targets:
			if enemy == null or not is_instance_valid(enemy) or enemy.dead:
				continue
			if not my_rect.intersects(enemy.get_hurt_rect()):
				continue
			var id: int = enemy.get_instance_id()
			if pierce and _hit_ids.has(id):
				continue
			_hit_ids[id] = true
			enemy.take_damage(damage, 1 if velocity.x >= 0.0 else -1)
			if not pierce:
				_die()
				return
	elif team == "enemy":
		if level == null or level.player == null or not is_instance_valid(level.player):
			return
		var p = level.player
		if p.alive and my_rect.intersects(p.get_hurt_rect()):
			var consumed: bool = p.take_damage(damage, position.x)
			if consumed:
				_die()
	queue_redraw()


func _die() -> void:
	if dead:
		return
	dead = true
	queue_free()


func _draw() -> void:
	var dir: Vector2 = velocity.normalized() if velocity.length() > 0.01 else Vector2.RIGHT
	match kind:
		"skill":
			var pulse: float = 1.0 + 0.12 * sin(_phase * 30.0)
			var tail: Vector2 = -dir * 34.0
			draw_line(tail, Vector2.ZERO, Color(0.98, 0.45, 0.85, 0.35), 22.0, true)
			draw_line(-dir * 20.0, Vector2.ZERO, Color(1.0, 0.85, 0.5, 0.75), 14.0, true)
			draw_circle(Vector2.ZERO, 22.0 * pulse, Color(1.0, 0.48, 0.9, 0.28))
			draw_circle(Vector2.ZERO, 14.0 * pulse, Color("#f472b6"))
			draw_circle(-dir * 3.0, 9.0 * pulse, Color("#fef08a"))
			draw_arc(Vector2.ZERO, 19.0 * pulse, -1.2, 1.2, 16, Color.WHITE, 2.5, true)
			# rotating spark ring
			for i in range(4):
				var a: float = _phase * 8.0 + float(i) * PI * 0.5
				var sp: Vector2 = Vector2(cos(a), sin(a)) * (24.0 + 3.0 * sin(_phase * 20.0 + float(i)))
				draw_circle(sp, 2.2, Color(1.0, 0.9, 0.55, 0.9))
		"enemy":
			var wob: float = sin(_phase * 24.0) * 1.5
			draw_line(-dir * 18.0, Vector2.ZERO, Color(1.0, 0.4, 0.2, 0.35), 10.0, true)
			draw_circle(Vector2.ZERO, 12.0 + wob, Color(1.0, 0.3, 0.2, 0.25))
			draw_circle(Vector2.ZERO, 7.5, Color("#f97316"))
			draw_circle(Vector2(-2.0, -2.0), 3.6, Color("#fff7ed"))
		_:
			var len_tail: float = 18.0
			draw_line(-dir * len_tail, Vector2.ZERO, Color(0.34, 0.98, 1.0, 0.4), 7.0, true)
			draw_line(-dir * 10.0, Vector2.ZERO, Color("#a5f3fc"), 3.5, true)
			draw_circle(Vector2.ZERO, 6.0, Color(0.34, 0.98, 1.0, 0.3))
			draw_circle(Vector2.ZERO, 3.8, Color("#f0fdff"))
