extends Node2D
## Infectado: anda sobre o terreno em direção ao jogador. Lógica cinemática
## (sem corpo físico) para centenas poderem existir; a fase resolve colisões.

const Painter := preload("res://gfx/vehicle_painter.gd")
const P := preload("res://gfx/palette.gd")
const TerrainGen := preload("res://game/terrain_gen.gd")

enum State { IDLE, WALK, DEAD }

const AGGRO_RANGE := 260.0
const RADIUS := 7.0

var terrain_points := PackedVector2Array()
var state := State.IDLE
var speed := 26.0
var target: Node2D
var anim := 0.0
var gore := true
## pedaços do corpo depois de atropelado: [pos, vel, rot, spin]
var pieces: Array = []
var _fade := 1.0


func setup(points: PackedVector2Array, x: float, rng: RandomNumberGenerator) -> void:
	terrain_points = points
	speed = rng.randf_range(18.0, 38.0)
	anim = rng.randf() * TAU
	position = Vector2(x, TerrainGen.height_at(points, x))


func is_alive() -> bool:
	return state != State.DEAD


func body_center() -> Vector2:
	return global_position + Vector2(0, -11)


func kill(impact: Vector2) -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	for i in 5:
		var off := Vector2(randf_range(-3, 3), -4.0 - i * 4.0)
		var vel := impact * randf_range(0.5, 1.1) + Vector2(randf_range(-40, 40), randf_range(-160, -60))
		pieces.append([off, vel, 0.0, randf_range(-12.0, 12.0)])
	if gore:
		var p := CPUParticles2D.new()
		p.one_shot = true
		p.emitting = true
		p.amount = 18
		p.lifetime = 0.7
		p.explosiveness = 1.0
		p.direction = impact.normalized() if impact.length() > 1.0 else Vector2.UP
		p.spread = 60.0
		p.initial_velocity_min = 60.0
		p.initial_velocity_max = 160.0
		p.gravity = Vector2(0, 500)
		p.scale_amount_min = 1.0
		p.scale_amount_max = 2.0
		p.color = P.BLOOD
		p.position = Vector2(0, -11)
		add_child(p)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		_fade = maxf(_fade - delta * 0.5, 0.0)
		for pc in pieces:
			pc[1].y += 600.0 * delta
			pc[0] += pc[1] * delta
			pc[2] += pc[3] * delta
			var ground := TerrainGen.height_at(terrain_points, global_position.x + pc[0].x) - global_position.y
			if pc[0].y > ground:
				pc[0].y = ground
				pc[1] *= 0.4
				pc[3] *= 0.5
		if _fade <= 0.0:
			queue_free()
		queue_redraw()
		return
	if target != null and is_instance_valid(target):
		var dx := target.global_position.x - global_position.x
		if absf(dx) < AGGRO_RANGE:
			state = State.WALK
			position.x += signf(dx) * speed * delta
	anim += delta * (6.0 if state == State.WALK else 2.0)
	position.y = TerrainGen.height_at(terrain_points, position.x)
	queue_redraw()


func _draw() -> void:
	if state == State.DEAD:
		var col := P.INFECTED_SKIN
		col.a = _fade
		var dark := Color("38332c", _fade)
		for i in pieces.size():
			var pc: Array = pieces[i]
			var d := Vector2.from_angle(pc[2]) * 3.0
			if i == pieces.size() - 1:
				draw_circle(pc[0], 3.0, col)
			else:
				draw_line(pc[0] - d, pc[0] + d, dark if i < 2 else col.darkened(0.3), 2.4)
		return
	var f := -1.0 if target != null and is_instance_valid(target) and target.global_position.x < global_position.x else 1.0
	var s := sin(anim)
	var hip := Vector2(0, -11)
	var sh := Vector2(3.0 * f, -19 + absf(s))
	Painter.draw_person(self, {
		"hip": hip, "shoulder": sh, "head": sh + Vector2(3.0 * f, -2),
		"foot_a": Vector2(3 * s * f, -1), "foot_b": Vector2(-3 * s * f, -1),
		"hand_a": sh + Vector2(9 * f, 1 + s), "hand_b": sh + Vector2(8 * f, 3 - s),
	}, true)
