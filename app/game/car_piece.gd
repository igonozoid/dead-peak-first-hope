extends RigidBody2D
## Peça arrancada do carro (para-choque, capô, porta, grade, arma, propulsor,
## galão): corpo físico simples que quica no terreno e some depois de um tempo.
## Não colide com o carro (camada 0, máscara 1 = só terreno).

const Painter := preload("res://gfx/vehicle_painter.gd")

const LIFE := 9.0
const FADE := 1.5

var part_id := ""
var shape_pts := PackedVector2Array()
var color := Color.WHITE
var burning := false
var _t := 0.0


func setup(id: String, xform: Transform2D, vel: Vector2, on_fire: bool = false) -> void:
	part_id = id
	var sh: Array = Painter.part_shape(id)
	shape_pts = sh[0]
	color = sh[1]
	burning = on_fire
	global_transform = xform
	linear_velocity = vel
	angular_velocity = randf_range(-9.0, 9.0)
	collision_layer = 0
	collision_mask = 1
	mass = 8.0
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.35
	mat.friction = 0.6
	physics_material_override = mat
	var cs := CollisionShape2D.new()
	var poly := ConvexPolygonShape2D.new()
	poly.points = shape_pts
	cs.shape = poly
	add_child(cs)
	if burning:
		var f := CPUParticles2D.new()
		f.amount = 8
		f.lifetime = 0.5
		f.direction = Vector2.UP
		f.spread = 25.0
		f.gravity = Vector2(0, -60)
		f.initial_velocity_min = 10.0
		f.initial_velocity_max = 30.0
		f.scale_amount_min = 1.5
		f.scale_amount_max = 3.0
		var g := Gradient.new()
		g.set_color(0, Color("ffd36a"))
		g.set_color(1, Color(0.3, 0.1, 0.05, 0.0))
		f.color_ramp = g
		f.local_coords = false
		add_child(f)


func _physics_process(delta: float) -> void:
	_t += delta
	if _t > LIFE:
		queue_free()
		return
	modulate.a = clampf((LIFE - _t) / FADE, 0.0, 1.0)


func _draw() -> void:
	var dark := color.darkened(0.45)
	draw_colored_polygon(shape_pts, color)
	draw_polyline(shape_pts + PackedVector2Array([shape_pts[0]]), dark, 1.0)
	if shape_pts.size() >= 2:
		draw_line(shape_pts[0].lerp(shape_pts[1], 0.2), shape_pts[0].lerp(shape_pts[1], 0.8), color.lightened(0.3), 1.0)
