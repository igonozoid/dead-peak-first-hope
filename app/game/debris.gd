extends StaticBody2D
## Destroços sólidos sobre o terreno (entulho, barris, carcaças). Pular por cima.

const P := preload("res://gfx/palette.gd")

var size := Vector2(20, 12)
var variant := 0
var side := 6.0  # largura de cada rampa lateral


## `gentle`: laterais suaves (rodas sobem em velocidade); senão, íngremes (pular).
func setup(at: Vector2, slope_angle: float, v: int, gentle: bool = false) -> void:
	variant = v % 3
	if gentle:
		size = [Vector2(30, 9), Vector2(26, 10), Vector2(36, 8)][variant]
		side = size.y * 1.2
	else:
		size = [Vector2(22, 12), Vector2(12, 16), Vector2(30, 10)][variant]
		side = minf(size.y * 0.4, size.x * 0.3)
	collision_layer = 4
	collision_mask = 0
	position = at
	rotation = slope_angle
	# trapézio: laterais íngremes (pular a pé), mas as rodas conseguem subir
	var cs := CollisionShape2D.new()
	var poly := ConvexPolygonShape2D.new()
	var s := side
	poly.points = PackedVector2Array([Vector2(-size.x * 0.5, 2), Vector2(-size.x * 0.5 + s, -size.y + 1),
		Vector2(size.x * 0.5 - s, -size.y + 1), Vector2(size.x * 0.5, 2)])
	cs.shape = poly
	add_child(cs)


func _draw() -> void:
	var s := side
	draw_colored_polygon(PackedVector2Array([Vector2(-size.x * 0.5, 2), Vector2(-size.x * 0.5 + s, -size.y + 1),
		Vector2(size.x * 0.5 - s, -size.y + 1), Vector2(size.x * 0.5, 2)]), Color(0.1, 0.1, 0.12))
	var r := Rect2(Vector2(-size.x * 0.5 + s * 0.6, -size.y + 1.0), Vector2(size.x - s * 1.2, size.y))
	match variant:
		0:  # entulho de concreto
			draw_rect(r, P.SLATE_LIGHT)
			draw_line(r.position + Vector2(3, 3), r.position + Vector2(10, 8), P.SLATE_DARK, 1.0)
			draw_line(r.position + Vector2(0, 0), r.end - Vector2(0, r.size.y), Color("6f7782"), 1.0)
		1:  # barril enferrujado
			draw_rect(r, P.RUST)
			draw_line(r.position + Vector2(0, 4), r.position + Vector2(r.size.x, 4), P.OCHRE, 1.0)
			draw_line(r.position + Vector2(0, 11), r.position + Vector2(r.size.x, 11), P.OCHRE, 1.0)
			draw_circle(r.position + Vector2(4, 2), 1.0, P.SPORE_CYAN)
		2:  # porta de carro arrancada
			draw_rect(r, P.MOSS.darkened(0.3))
			draw_rect(Rect2(r.position + Vector2(3, 2), Vector2(10, 4)), Color("2c3a44"))
