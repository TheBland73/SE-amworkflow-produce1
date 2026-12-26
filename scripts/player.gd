extends CharacterBody2D
## EMBER RUNNER - eight-way aiming, crouch, variable-height body, forgiving hurtbox.

const TEX_IDLE := preload("res://assets/sprites/player/hero_idle.png")
const TEX_RUN_0 := preload("res://assets/sprites/player/hero_run_0.png")
const TEX_RUN_1 := preload("res://assets/sprites/player/hero_run_1.png")
const TEX_JUMP := preload("res://assets/sprites/player/hero_jump.png")
const TEX_CROUCH := preload("res://assets/sprites/player/hero_crouch.png")

const SPEED := 285.0
const CROUCH_SPEED := 112.0
const ACCEL := 2300.0
const FRICTION := 2700.0
const AIR_ACCEL := 1500.0
const GRAVITY := 1750.0
const MAX_FALL := 1180.0
const JUMP_VELOCITY := -650.0
const FIRE_INTERVAL := 0.15
const STAND_SIZE := Vector2(28.0, 56.0)
const CROUCH_SIZE := Vector2(28.0, 30.0)
const CROUCH_SPRITE_Y := 13.0

var game = null
var sprite: Sprite2D
var shape_node: CollisionShape2D
var body_shape: RectangleShape2D
var facing := 1
var crouching := false
var alive := true
var invulnerable := 0.0
var shoot_cooldown := 0.0
var anim_time := 0.0
var jump_buffer := 0.0
var coyote := 0.0
var total_shots := 0
var last_shot_dir := Vector2.RIGHT
var current_pose := "idle"
var peak_jump_height := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 6.0
	floor_max_angle = deg_to_rad(46.0)
	up_direction = Vector2.UP
	z_index = 6
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = TEX_IDLE
	sprite.scale = Vector2(2.0, 2.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	shape_node = CollisionShape2D.new()
	shape_node.name = "BodyShape"
	body_shape = RectangleShape2D.new()
	body_shape.size = STAND_SIZE
	shape_node.shape = body_shape
	add_child(shape_node)

func reset_state(spawn_pos: Vector2) -> void:
	global_position = spawn_pos
	velocity = Vector2.ZERO
	facing = 1
	alive = true
	invulnerable = 0.0
	shoot_cooldown = 0.0
	anim_time = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	total_shots = 0
	last_shot_dir = Vector2.RIGHT
	peak_jump_height = 0.0
	crouching = false
	if body_shape != null:
		body_shape.size = STAND_SIZE
		shape_node.position = Vector2.ZERO
	if sprite != null:
		sprite.position = Vector2.ZERO
		sprite.flip_h = false
		sprite.modulate = Color.WHITE
	_update_visual(0.0)

func set_crouch(want: bool) -> void:
	if crouching == want or body_shape == null:
		return
	crouching = want
	body_shape.size = CROUCH_SIZE if crouching else STAND_SIZE
	shape_node.position = Vector2(0.0, CROUCH_SPRITE_Y) if crouching else Vector2.ZERO
	if sprite != null:
		sprite.position = Vector2(0.0, CROUCH_SPRITE_Y) if crouching else Vector2.ZERO
	queue_redraw()

func _physics_process(delta: float) -> void:
	if invulnerable > 0.0:
		invulnerable = maxf(0.0, invulnerable - delta)
	if shoot_cooldown > 0.0:
		shoot_cooldown = maxf(0.0, shoot_cooldown - delta)
	if not alive or game == null or not game.is_playing():
		_update_visual(delta)
		return
	var axis := Input.get_axis("move_left", "move_right")
	if absf(axis) > 0.05:
		facing = 1 if axis > 0.0 else -1
	var down := Input.is_action_pressed("aim_down")
	var want_crouch := down and is_on_floor()
	set_crouch(want_crouch)
	var max_speed := CROUCH_SPEED if crouching else SPEED
	if absf(axis) > 0.05:
		var acceleration := ACCEL if is_on_floor() else AIR_ACCEL
		velocity.x = move_toward(velocity.x, axis * max_speed, acceleration * delta)
	else:
		var brake := FRICTION if is_on_floor() else AIR_ACCEL * 0.4
		velocity.x = move_toward(velocity.x, 0.0, brake * delta)
	if is_on_floor():
		coyote = 0.10
	else:
		coyote = maxf(0.0, coyote - delta)
	if Input.is_action_just_pressed("jump"):
		jump_buffer = 0.12
	else:
		jump_buffer = maxf(0.0, jump_buffer - delta)
	if jump_buffer > 0.0 and coyote > 0.0 and not crouching:
		velocity.y = JUMP_VELOCITY
		jump_buffer = 0.0
		coyote = 0.0
		peak_jump_height = global_position.y
		if game != null:
			game.play_sfx("jump")
			game.spawn_burst(global_position + Vector2(-facing * 8.0, 26.0), Color("#8CF4DB"), 4, 100.0)
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
		peak_jump_height = minf(peak_jump_height, global_position.y)
	move_and_slide()
	var max_x: float = game.max_player_x()
	if global_position.x > max_x:
		global_position.x = max_x
		velocity.x = minf(velocity.x, 0.0)
	elif global_position.x < 16.0:
		global_position.x = 16.0
		velocity.x = maxf(velocity.x, 0.0)
	if global_position.y > 820.0:
		game.on_player_fell()
		_update_visual(delta)
		return
	if Input.is_action_pressed("shoot") and shoot_cooldown <= 0.0:
		fire()
	_update_visual(delta)

func get_aim_direction() -> Vector2:
	var hold_left := Input.is_action_pressed("move_left")
	var hold_right := Input.is_action_pressed("move_right")
	var h := 0.0
	if hold_left:
		h -= 1.0
	if hold_right:
		h += 1.0
	if Input.is_action_pressed("aim_up"):
		if h != 0.0:
			return Vector2(h, -1.0).normalized()
		return Vector2.UP
	if Input.is_action_pressed("aim_down") and not is_on_floor():
		if h != 0.0:
			return Vector2(h, 1.0).normalized()
		return Vector2.DOWN
	if h != 0.0:
		return Vector2(h, 0.0)
	return Vector2(float(facing), 0.0)

func fire() -> void:
	if not alive or game == null or not game.is_playing():
		return
	shoot_cooldown = FIRE_INTERVAL
	total_shots += 1
	var direction := get_aim_direction()
	last_shot_dir = direction
	var spawn_local := Vector2(float(facing) * 34.0, -7.0)
	if crouching:
		spawn_local = Vector2(float(facing) * 32.0, 14.0)
	elif direction.y < -0.9:
		spawn_local = Vector2(float(facing) * 8.0, -36.0)
	elif direction.y > 0.9:
		spawn_local = Vector2(float(facing) * 4.0, 30.0)
	elif absf(direction.y) > 0.1:
		if direction.y < 0.0:
			spawn_local = Vector2(float(facing) * 28.0, -30.0)
		else:
			spawn_local = Vector2(float(facing) * 28.0, 16.0)
	var muzzle_pos := global_position + spawn_local
	game.spawn_player_bullet(muzzle_pos, direction, 1, 800.0, 1.05)
	game.spawn_muzzle_flash(muzzle_pos, direction)
	game.play_sfx("shoot")

func _update_visual(delta: float) -> void:
	if sprite == null:
		return
	sprite.flip_h = facing < 0
	if crouching:
		current_pose = "crouch"
		sprite.texture = TEX_CROUCH
		sprite.position = Vector2(0.0, CROUCH_SPRITE_Y)
	elif not is_on_floor() and alive and game != null and game.is_playing():
		current_pose = "jump"
		sprite.texture = TEX_JUMP
		sprite.position = Vector2.ZERO
	elif absf(velocity.x) > 24.0 and alive:
		current_pose = "run"
		anim_time += delta * (0.65 + absf(velocity.x) / SPEED)
		sprite.texture = TEX_RUN_0 if int(anim_time * 9.5) % 2 == 0 else TEX_RUN_1
		sprite.position = Vector2.ZERO
	else:
		current_pose = "idle"
		sprite.texture = TEX_IDLE
		sprite.position = Vector2.ZERO
	var alpha := 1.0
	if invulnerable > 0.0 and game != null and game.is_playing():
		alpha = 0.42 if int(invulnerable * 16.0) % 2 == 0 else 1.0
	sprite.modulate = Color(1.0, 1.0, 1.0, alpha)

func get_hurt_rect() -> Rect2:
	if crouching:
		return Rect2(global_position.x - 10.0, global_position.y - 15.0, 20.0, 27.0)
	return Rect2(global_position.x - 11.0, global_position.y - 24.0, 22.0, 44.0)

func take_hit(origin: Vector2) -> bool:
	if not alive or game == null or not game.is_playing():
		return false
	if invulnerable > 0.0:
		return false
	invulnerable = 1.9
	game.on_player_hit(origin)
	return true
