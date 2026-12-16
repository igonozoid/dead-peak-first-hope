extends Node2D
## Terreno jogável: colisão em fatias convexas sólidas (uma por passo do perfil)
## e desenho por pedaço, para o Godot descartar o que está fora da tela.

const TerrainGen := preload("res://game/terrain_gen.gd")
const P := preload("res://gfx/palette.gd")

const CHUNK := 48  # pontos por pedaço de desenho
const SOLID_DEPTH := 48.0

var points := PackedVector2Array()
var ramps := PackedFloat32Array()
var style := "cidade"
var body: StaticBody2D


func build(result: Dictionary, terrain_style: String) -> void:
	points = result["points"]
	ramps = result["ramps"]
	style = terrain_style
	body = StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var mat := PhysicsMaterial.new()
	mat.friction = 0.9
	body.physics_material_override = mat
	add_child(body)
	var i := 0
	while i < points.size() - 1:
		var end := mini(i + CHUNK, points.size() - 1)
		# fatias sólidas (convexas) em vez de segmentos: nada atravessa o chão
		for j in range(i, end):
			var a := points[j]
			var b := points[j + 1]
			var deep := maxf(a.y, b.y) + SOLID_DEPTH
			var slab := ConvexPolygonShape2D.new()
			slab.points = PackedVector2Array([a, b, Vector2(b.x, deep), Vector2(a.x, deep)])
			var cs := CollisionShape2D.new()
			cs.shape = slab
			body.add_child(cs)
		var chunk := Chunk.new()
		chunk.pts = points.slice(i, end + 1)
		if i == 0:
			# chão continua à esquerda do início, só no desenho
			chunk.pts.insert(0, Vector2(points[0].x - 900.0, points[0].y))
		chunk.style = style
		chunk.ramps = ramps
		add_child(chunk)
		i = end
	# paredes nas pontas
	for x: float in [points[0].x - 2.0, points[points.size() - 1].x + 2.0]:
		var wall := CollisionShape2D.new()
		var seg := SegmentShape2D.new()
		var y := height_at(x)
		seg.a = Vector2(x, y + 50.0)
		seg.b = Vector2(x, y - 600.0)
		wall.shape = seg
		body.add_child(wall)


func height_at(x: float) -> float:
	return TerrainGen.height_at(points, x)


func normal_at(x: float) -> Vector2:
	return TerrainGen.normal_at(points, x)


func end_x() -> float:
	return points[points.size() - 1].x


class Chunk extends Node2D:
	var pts := PackedVector2Array()
	var ramps := PackedFloat32Array()
	var style := "cidade"

	func _draw() -> void:
		if pts.size() < 2:
			return
		var bottom := -INF
		for p in pts:
			bottom = maxf(bottom, p.y)
		bottom += 420.0
		var poly := pts.duplicate()
		poly.append(Vector2(pts[pts.size() - 1].x, bottom))
		poly.append(Vector2(pts[0].x, bottom))
		var city := style == "cidade"
		var fill := P.SLATE_DARK if city else Color("221d19")
		draw_colored_polygon(poly, fill)
		# camadas de solo
		var band := PackedVector2Array()
		for p in pts:
			band.append(p + Vector2(0, 10))
		draw_polyline(band, (P.SLATE if city else P.RUST.darkened(0.35)), 10.0)
		var top_col := Color("3b4048") if city else P.MOSS
		draw_polyline(pts, top_col, 4.0)
		var edge := PackedVector2Array()
		for p in pts:
			edge.append(p + Vector2(0, -1.5))
		draw_polyline(edge, (Color("5a616b") if city else P.MOSS_LIGHT), 1.0)
		# detalhes determinísticos por posição
		for idx in pts.size():
			var p := pts[idx]
			if idx == 0 and pts.size() > 1 and pts[1].x - p.x > 100.0:
				continue
			var h := _hash(p.x)
			if city:
				if h % 7 == 0:
					draw_line(p + Vector2(0, 2), p + Vector2(3, 7), P.SLATE_LIGHT, 1.0)
				if h % 5 == 0:
					draw_line(p + Vector2(-4, 1), p + Vector2(4, 1), Color("d9c27a", 0.45), 1.0)
			else:
				if h % 3 == 0:
					draw_line(p, p + Vector2(-1, -3 - h % 3), P.MOSS_LIGHT, 1.0)
				if h % 11 == 0:
					draw_circle(p + Vector2(2, 6), 2.5, P.SLATE_LIGHT)
				if h % 17 == 0:
					draw_circle(p + Vector2(0, -2), 1.0, P.SPORE_CYAN)
		# rampas: tábuas e cavaletes
		for r in ramps:
			if r < pts[0].x or r > pts[pts.size() - 1].x:
				continue
			var top := _height(r)
			draw_line(Vector2(r, top), Vector2(r, top + 26.0), P.OCHRE.darkened(0.3), 2.0)
			draw_line(Vector2(r - 30, _height(r - 30) + 2), Vector2(r, top), P.OCHRE_LIGHT, 2.0)

	func _height(x: float) -> float:
		for i in range(pts.size() - 1):
			if x >= pts[i].x and x <= pts[i + 1].x:
				var t := (x - pts[i].x) / maxf(pts[i + 1].x - pts[i].x, 0.001)
				return lerpf(pts[i].y, pts[i + 1].y, t)
		return pts[0].y

	static func _hash(x: float) -> int:
		var v := int(x) * 73856093
		return absi(v ^ (v >> 13)) % 1000
