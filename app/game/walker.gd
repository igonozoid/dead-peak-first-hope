extends CharacterBody2D
## Kaelen a pé (Fase 0.1): corrida, salto sobre destroços, lanterna e bastão.

signal died
signal swung(hit_x: float)

const Painter := preload("res://gfx/vehicle_painter.gd")
const Textures := preload("res://gfx/textures.gd")
const P := preload("res://gfx/palette.gd")

const RUN_SPEED := 120.0
const ACCEL := 900.0
const FRICTION := 1100.0
const GRAVITY := 900.0
const JUMP_VELOCITY := -300.0
const SWING_TIME := 0.32
const SWING_COOLDOWN := 0.45
const SWING_REACH := 22.0
const MAX_HP := 3
const INVULN_TIME := 1.0

var use_player_input := true
var move_input := 0.0
var jump_pressed := false
var swing_pressed := false

var god := false
var hp := MAX_HP
var facing := 1
var swing_t := 0.0
var swing_cd := 0.0
var invuln := 0.0
var run_phase := 0.0
var is_dead := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 8.0
	floor_max_angle = deg_to_rad(55.0)
	floor_constant_speed = true
	var cs := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 4.0
	cap.height = 20.0
	cs.shape = cap
	cs.position = Vector2(0, -10)
	add_child(cs)
	var lantern := PointLight2D.new()
	lantern.texture = Textures.radial_light(128)
	lantern.texture_scale = 1.4
	lantern.energy = 0.8
	lantern.color = Color(1.0, 0.85, 0.6)
	lantern.position = Vector2(4, -14)
	add_child(lantern)


func _physics_process(delta: float) -> void:
	if use_player_input and not is_dead:
		move_input = Input.get_action_strength("acelerar") - Input.get_action_strength("frear")
		if Input.is_action_just_pressed("cima"):
			jump_pressed = true
		if Input.is_action_just_pressed("propulsor"):
			swing_pressed = true
	if is_dead:
		move_input = 0.0
	invuln = maxf(invuln - delta, 0.0)
	swing_cd = maxf(swing_cd - delta, 0.0)
	swing_t = maxf(swing_t - delta, 0.0)
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	if absf(move_input) > 0.05:
		velocity.x = move_toward(velocity.x, move_input * RUN_SPEED, ACCEL * delta)
		facing = 1 if move_input > 0.0 else -1
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	if jump_pressed and is_on_floor():
		velocity.y = JUMP_VELOCITY
	jump_pressed = false
	if swing_pressed and swing_cd <= 0.0:
		swing_t = SWING_TIME
		swing_cd = SWING_COOLDOWN
		swung.emit(global_position.x + facing * SWING_REACH)
	swing_pressed = false
	move_and_slide()
	run_phase = fmod(run_phase + absf(velocity.x) * delta * 0.06, 1.0)
	queue_redraw()


func is_swinging() -> bool:
	return swing_t > SWING_TIME * 0.35


func hurt(from_x: float) -> void:
	if invuln > 0.0 or is_dead or god:
		return
	hp -= 1
	invuln = INVULN_TIME
	velocity = Vector2(signf(global_position.x - from_x) * 160.0, -160.0)
	if hp <= 0:
		is_dead = true
		died.emit()


func _draw() -> void:
	if invuln > 0.0 and int(invuln * 14.0) % 2 == 0:
		return
	var f := float(facing)
	var s := sin(run_phase * TAU)
	var air := not is_on_floor()
	var hip := Vector2(0, -11)
	var sh := Vector2(1.5 * f, -20)
	var fa := Vector2((3.0 * s) * f, -1) if not air else Vector2(3 * f, -4)
	var fb := Vector2((-3.0 * s) * f, -1) if not air else Vector2(-2 * f, -3)
	var bat_angle := -1.9 if swing_t <= 0.0 else lerpf(0.6, -2.2, swing_t / SWING_TIME)
	var hand := sh + Vector2(5 * f, 3)
	Painter.draw_person(self, {"hip": hip, "shoulder": sh, "head": sh + Vector2(1 * f, -4),
		"foot_a": fa, "foot_b": fb, "hand_a": hand, "hand_b": sh + Vector2(-3 * f, 6)})
	var dir := Vector2.from_angle(bat_angle)
	dir.x *= f
	draw_line(hand, hand + dir * 12.0, P.OCHRE_LIGHT, 2.0)
