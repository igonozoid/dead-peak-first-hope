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
var ramp_len := 128.0  # comprimento das rampas (para desenhar as tábuas)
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
	# formas direto no corpo (sem um nó CollisionShape2D por segmento): ~1000 nós
	# a menos na árvore, o que pesava no desenho do celular
	var owner_id := body.create_shape_owner(body)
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
			body.shape_owner_add_shape(owner_id, slab)
		var chunk := Chunk.new()
		chunk.pts = points.slice(i, end + 1)
		if i == 0:
			# chão continua à esquerda do início, só no desenho
			chunk.pts.insert(0, Vector2(points[0].x - 900.0, points[0].y))
		chunk.style = style
		chunk.ramps = ramps
		chunk.ramp_len = ramp_len
		chunk.all_pts = points
		add_child(chunk)
		i = end
	# paredes nas pontas
	for x: float in [points[0].x - 2.0, points[points.size() - 1].x + 2.0]:
		var seg := SegmentShape2D.new()
		var y := height_at(x)
		seg.a = Vector2(x, y + 50.0)
		seg.b = Vector2(x, y - 600.0)
		body.shape_owner_add_shape(owner_id, seg)


func height_at(x: float) -> float:
	return TerrainGen.height_at(points, x)


func normal_at(x: float) -> Vector2:
	return TerrainGen.normal_at(points, x)


func end_x() -> float:
	return points[points.size() - 1].x


class Chunk extends Node2D:
	var pts := PackedVector2Array()
	var ramps := PackedFloat32Array()
	var ramp_len := 128.0
	var style := "cidade"
	var all_pts := PackedVector2Array()

	## Desenhado uma vez (o pedaço não muda): gradiente de solo, estratos,
	## pedras, borda de grama com tufos, geada e rampas de tábua com cavalete.
	func _draw() -> void:
		if pts.size() < 2:
			return
		var bottom := -INF
		for p in pts:
			bottom = maxf(bottom, p.y)
		bottom += 420.0
		var city := style == "cidade"
		var snow := style == "neve"
		# corpo do solo com gradiente vertical
		var poly := pts.duplicate()
		poly.append(Vector2(pts[pts.size() - 1].x, bottom))
		poly.append(Vector2(pts[0].x, bottom))
		var cols := PackedColorArray()
		var top_fill := Color("3a2e24") if not city else P.SLATE
		var deep_fill := Color("120e0c") if not city else P.SLATE_DARK
		if snow:
			top_fill = Color("4b4f58")
			deep_fill = Color("15171c")
		for i in poly.size():
			cols.append(top_fill if i < pts.size() else deep_fill)
		draw_polygon(poly, cols)
		# estratos ondulados
		var strata := [[16.0, Color("4a3828"), 5.0], [34.0, Color("2c2420"), 7.0], [62.0, Color("3a3430"), 4.0], [96.0, Color("1c1816"), 9.0]]
		for st: Array in strata:
			var line := PackedVector2Array()
			for p in pts:
				line.append(p + Vector2(0, float(st[0]) + sin(p.x * 0.013 + float(st[0])) * 3.0))
			var scol := (st[1] as Color) if not city else (st[1] as Color).lerp(P.SLATE, 0.6)
			if snow:
				scol = scol.lerp(top_fill, 0.55)  # rocha gelada: estratos mais suaves
			draw_polyline(line, scol, float(st[2]))
		# pedras enterradas e cascalho
		for idx in pts.size():
			var p := pts[idx]
			var h := _hash(p.x)
			if idx == 0 and pts.size() > 1 and pts[1].x - p.x > 100.0:
				continue
			if h % 4 == 0:
				var rp := p + Vector2(float(h % 13) - 6.0, 10.0 + float(h % 50))
				var rr := 1.5 + float(h % 5) * 0.7
				draw_circle(rp, rr, Color("4d4a47"))
				draw_circle(rp + Vector2(-rr * 0.3, -rr * 0.3), rr * 0.45, Color("6b6762"))
			if h % 3 == 0:
				draw_rect(Rect2(p + Vector2(float(h % 7), 5.0 + float(h % 23)), Vector2(1, 1)), Color("5e5045"))
		# borda: terra escura, grama, linha iluminada
		var lip := PackedVector2Array()
		for p in pts:
			lip.append(p + Vector2(0, 4))
		if snow:
			# camada de neve: grossa, azulada por baixo, com brilho na borda
			draw_polyline(lip, Color("7d8895"), 6.0)
			draw_polyline(pts, P.SNOW, 5.0)
		else:
			draw_polyline(lip, Color("2a1f17") if not city else P.SLATE_DARK, 5.0)
			draw_polyline(pts, P.MOSS if not city else Color("3b4048"), 4.0)
		var edge := PackedVector2Array()
		for p in pts:
			edge.append(p + Vector2(0, -1.5))
		draw_polyline(edge, Color("eef3f8") if snow else (P.MOSS_LIGHT if not city else Color("5a616b")), 1.0)
		# tufos de grama, geada, esporos e pedregulhos na superfície
		for idx in range(pts.size() - 1):
			var a := pts[idx]
			var b := pts[idx + 1]
			if b.x - a.x > 100.0:
				continue
			var seg := int((b.x - a.x) / 3.0)
			for k in seg:
				var t := float(k) / maxf(seg, 1)
				var p := a.lerp(b, t)
				var h := _hash(p.x * 3.1)
				if city:
					continue
				if snow:
					if h % 11 == 0:
						draw_circle(p + Vector2(0, -1), 1.5 + float(h % 3) * 0.5, Color("dfe6ee"))
					if h % 173 == 0:
						draw_line(p, p + Vector2(0, -6), Color("3a3430"), 1.0)  # graveto na neve
					continue
				if h % 3 == 0:
					var tall := 2.0 + float(h % 4)
					draw_line(p, p + Vector2(-1.0 + float(h % 3) * 0.8, -tall), P.MOSS_LIGHT.lerp(Color("8a9a5a"), float(h % 5) / 8.0), 1.0)
				if h % 37 == 0:
					draw_line(p + Vector2(-2, -0.5), p + Vector2(3, -0.5), Color(P.SNOW, 0.6), 1.0)
				if h % 97 == 0:
					draw_circle(p + Vector2(0, -2), 1.0, P.SPORE_CYAN)
				if h % 131 == 0:
					draw_circle(p + Vector2(0, -1.5), 3.0, Color("57534e"))
					draw_circle(p + Vector2(-1, -2.5), 1.2, Color("77716a"))
		# rampas de tábua com cavalete
		for r in ramps:
			if r < pts[0].x - ramp_len or r > pts[pts.size() - 1].x + 4.0:
				continue
			var top := _height(r)
			var base := _height(r + 6.0)
			var wood := P.OCHRE.darkened(0.25)
			# cavalete sob o lábio
			draw_line(Vector2(r - 2, top), Vector2(r - 2, base + 2), wood.darkened(0.3), 3.0)
			draw_line(Vector2(r - 20, _height(r - 20) + 2), Vector2(r - 20, base + 2), wood.darkened(0.4), 2.0)
			draw_line(Vector2(r - 20, base), Vector2(r - 2, top + 3), wood.darkened(0.35), 1.5)
			draw_line(Vector2(r - 20, _height(r - 20) + 3), Vector2(r - 2, base - 2), wood.darkened(0.35), 1.5)
			# tábuas sobre a rampa, com pregos e faixas de alerta no lábio
			var x := maxf(r - ramp_len, pts[0].x)
			while x < r:
				var y0 := _height(x)
				var y1 := _height(minf(x + 8.0, r))
				draw_line(Vector2(x, y0 - 1), Vector2(minf(x + 8.0, r), y1 - 1), P.OCHRE_LIGHT if int(x / 8.0) % 2 == 0 else P.OCHRE, 3.0)
				draw_circle(Vector2(x + 1, y0 - 1), 0.5, P.STEEL)
				x += 8.0
			for k in 3:
				var cx := r - 4.0 - k * 6.0
				draw_line(Vector2(cx, _height(cx) - 2), Vector2(cx + 3, _height(cx + 3) - 2), P.SPORE_AMBER if k % 2 == 0 else Color("1a1a1a"), 2.0)

	func _height(x: float) -> float:
		return TerrainGen.height_at(all_pts, x)

	static func _hash(x: float) -> int:
		var v := int(x) * 73856093
		return absi(v ^ (v >> 13)) % 1000
