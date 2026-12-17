extends StaticBody2D
## Obstáculos sólidos e pesados sobre o terreno: bloco de concreto soviético e
## carcaça de carro. Seguram o carro (colisão de verdade, camada 4); a fase
## toca o som do mat_kind quando o carro bate (sinal `impact` do veículo).

const P := preload("res://gfx/palette.gd")

const MATERIALS := ["concreto", "carcaca"]

var size := Vector2(20, 12)
var variant := 0
var mat_kind := "concreto"
var side := 6.0  # largura de cada rampa lateral
var dents := 0.0  # amassados acumulados (carcaça)
var touching := false  # o carro está passando por cima agora
var _seed := 0


## `gentle`: laterais suaves (rodas sobem em velocidade); senão, íngremes.
func setup(at: Vector2, slope_angle: float, v: int, gentle: bool = false) -> void:
	variant = v % 2
	_seed = v
	mat_kind = MATERIALS[variant]
	if gentle:
		size = [Vector2(30, 10), Vector2(50, 10)][variant]
		side = size.y * (1.3 if variant == 0 else 1.9)
	else:
		size = [Vector2(22, 14), Vector2(40, 14)][variant]
		side = minf(size.y * 0.4, size.x * 0.3)
	collision_layer = 4
	collision_mask = 0
	position = at
	rotation = slope_angle
	var cs := CollisionShape2D.new()
	var poly := ConvexPolygonShape2D.new()
	poly.points = _outline()
	cs.shape = poly
	add_child(cs)


func _outline() -> PackedVector2Array:
	var s := side
	return PackedVector2Array([Vector2(-size.x * 0.5, 2), Vector2(-size.x * 0.5 + s, -size.y + 1),
		Vector2(size.x * 0.5 - s, -size.y + 1), Vector2(size.x * 0.5, 2)])


func hit(strength: float) -> void:
	dents = minf(dents + strength, 3.0)
	queue_redraw()


func _draw() -> void:
	# sombra no chão
	draw_colored_polygon(PackedVector2Array([Vector2(-size.x * 0.6, 2), Vector2(size.x * 0.6, 2),
		Vector2(size.x * 0.5, 4), Vector2(-size.x * 0.5, 4)]), Color(0, 0, 0, 0.35))
	if mat_kind == "concreto":
		_draw_concrete()
	else:
		_draw_wreck()


func _draw_concrete() -> void:
	var hw := size.x * 0.5
	var h := size.y
	var s := side * 0.55
	# barreira "New Jersey" soviética: base larga, topo estreito
	var body := PackedVector2Array([Vector2(-hw, 2), Vector2(-hw + s * 0.5, -h * 0.35), Vector2(-hw + s, -h + 1),
		Vector2(hw - s, -h + 1), Vector2(hw - s * 0.5, -h * 0.35), Vector2(hw, 2)])
	var cols := PackedColorArray()
	for p in body:
		cols.append(Color("8a8e93").lerp(Color("4b4f56"), clampf((p.y + h) / (h + 2.0), 0.0, 1.0)))
	draw_polygon(body, cols)
	draw_line(Vector2(-hw + s, -h + 1), Vector2(hw - s, -h + 1), Color("b3b6b8"), 1.0)
	# faixas de advertência gastas
	for i in 3:
		var x := -hw + s + 2.0 + i * 7.0
		if x + 4.0 < hw - s:
			draw_colored_polygon(PackedVector2Array([Vector2(x, -h * 0.6), Vector2(x + 3, -h * 0.6),
				Vector2(x + 5, -h * 0.35), Vector2(x + 2, -h * 0.35)]), Color(P.SPORE_AMBER, 0.55))
	# rachaduras, vergalhão e musgo
	draw_polyline(PackedVector2Array([Vector2(hw * 0.2, -h + 2), Vector2(hw * 0.3, -h * 0.6),
		Vector2(hw * 0.15, -h * 0.4), Vector2(hw * 0.3, 0)]), Color("2f3237"), 1.0)
	draw_line(Vector2(-hw + s + 1, -h + 1), Vector2(-hw + s - 3, -h - 4), P.RUST, 1.0)
	draw_line(Vector2(-hw + s + 4, -h + 1), Vector2(-hw + s + 5, -h - 3), P.RUST.darkened(0.2), 1.0)
	draw_line(Vector2(-hw + 2, 1), Vector2(hw * 0.2, 1), P.MOSS.darkened(0.2), 2.0)


func _draw_wreck() -> void:
	var hw := size.x * 0.5
	var h := size.y
	var squash := 1.0 - dents * 0.08
	var rust := P.RUST.darkened(0.25)
	var paint := Color("5b6b55").lerp(rust, 0.45)
	# rodas carecas (uma faltando)
	draw_circle(Vector2(-hw * 0.55, -1), 4.0, Color("17171a"))
	draw_circle(Vector2(-hw * 0.55, -1), 1.6, Color("494c52"))
	draw_rect(Rect2(hw * 0.45 - 3, -3, 6, 4), Color("26272b"))  # disco no chão
	# carroceria amassada (Lada tombado no tempo)
	var top := -h * squash
	var body := PackedVector2Array([Vector2(-hw, 0), Vector2(-hw, top * 0.45), Vector2(-hw * 0.55, top * 0.55),
		Vector2(-hw * 0.3, top), Vector2(hw * 0.25, top * 0.95), Vector2(hw * 0.45, top * 0.55),
		Vector2(hw, top * 0.45), Vector2(hw, 0)])
	draw_colored_polygon(body, paint)
	draw_polyline(body, Color(0.08, 0.08, 0.09), 1.0)
	# vidros quebrados escuros
	draw_colored_polygon(PackedVector2Array([Vector2(-hw * 0.25, top + 1.5), Vector2(hw * 0.2, top + 1.4),
		Vector2(hw * 0.37, top * 0.58), Vector2(-hw * 0.45, top * 0.58)]), Color("141a20"))
	draw_line(Vector2(-hw * 0.1, top + 2), Vector2(hw * 0.05, top * 0.6), Color("4d6170"), 1.0)
	# ferrugem e furos
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	for i in 6:
		var p := Vector2(rng.randf_range(-hw + 2, hw - 2), rng.randf_range(top * 0.4, -1.5))
		draw_circle(p, rng.randf_range(0.8, 2.0), rust.darkened(rng.randf() * 0.4))
	draw_line(Vector2(-hw, top * 0.45 + 1), Vector2(hw, top * 0.45 + 1), Color(0, 0, 0, 0.4), 1.0)
	for i in int(dents * 2.0):
		var x := lerpf(-hw * 0.4, hw * 0.4, float(i) / 6.0)
		draw_arc(Vector2(x, top * 0.7), 2.5, 0.3, 2.8, 5, Color(0, 0, 0, 0.5), 1.0)
