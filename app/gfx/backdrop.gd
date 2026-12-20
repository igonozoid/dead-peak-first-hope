extends Node2D
## Fundo em camadas (ART_BIBLE.md): céu em gradiente com lua, estrelas, nuvens
## e relâmpagos, e cinco camadas de parallax — picos nevados, serra com
## neblina, ruínas soviéticas, floresta de pinheiros e postes/carcaças em
## silhueta. Cada camada é desenhada UMA vez num SubViewport (UPDATE_ONCE) e
## reaproveitada como textura em repetição; por quadro só mudam posições.
## Fica numa CanvasLayer atrás do mundo e acompanha a câmera manualmente.

const P := preload("res://gfx/palette.gd")

const LAYER_W := 960
const LAYER_H := 300

## [tipo, rolagem horizontal, rolagem vertical, topo na tela (px)]
const LAYERS := [
	["picos", 0.03, 0.015, 10.0],
	["serra", 0.08, 0.035, 44.0],
	["ruinas", 0.16, 0.06, -32.0],
	["floresta", 0.30, 0.10, -24.0],
	["postes", 0.55, 0.18, -40.0],
]

var style := "montanha"
var night := 0.5
var sky: Control
var canvas: CanvasLayer
var _layers: Array = []  # [Node2D, scroll_x, scroll_y, top]
var _cam0 := Vector2.INF


var _dark_mod: CanvasModulate


## Escurece o céu e as camadas (dentro do túnel o céu some).
func set_dark(k: float) -> void:
	if _dark_mod != null:
		_dark_mod.color = Color.WHITE.lerp(Color(0.04, 0.04, 0.05), k)


func build(terrain_style: String, night_amount: float, _base_y: float) -> void:
	style = terrain_style
	night = night_amount
	canvas = CanvasLayer.new()
	canvas.layer = -100
	add_child(canvas)
	_dark_mod = CanvasModulate.new()
	_dark_mod.color = Color.WHITE
	canvas.add_child(_dark_mod)
	sky = SkyRect.new()
	sky.night = night
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(sky)
	var seed_base := 11
	for l: Array in LAYERS:
		seed_base += 17
		_add_layer(l[0], l[1], l[2], l[3], seed_base)


func _add_layer(kind: String, sx: float, sy: float, top: float, seed_value: int) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(LAYER_W, LAYER_H)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := LayerPainter.new()
	painter.kind = kind
	painter.seed_value = seed_value
	painter.night = night
	vp.add_child(painter)
	add_child(vp)
	var holder := Node2D.new()
	canvas.add_child(holder)
	for i in 3:
		var spr := Sprite2D.new()
		spr.texture = vp.get_texture()
		spr.centered = false
		spr.position = Vector2((i - 1) * LAYER_W, 0)
		holder.add_child(spr)
	_layers.append([holder, sx, sy, top])


func _process(_delta: float) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var ct := vp.get_canvas_transform()
	var cam := -ct.origin  # canto superior esquerdo da câmera, em px do mundo
	if _cam0 == Vector2.INF:
		_cam0 = cam
	for l: Array in _layers:
		var holder: Node2D = l[0]
		var off_x := -fposmod(cam.x * float(l[1]), LAYER_W)
		var off_y := float(l[3]) - (cam.y - _cam0.y) * float(l[2])
		holder.position = Vector2(off_x + LAYER_W, clampf(off_y, -60.0, 260.0))
	if sky != null:
		sky.cam_x = cam.x


class SkyRect extends Control:
	var night := 0.5
	var flash := 0.0
	var cam_x := 0.0
	var _t := 0.0
	var _frame := 0
	var _stars: Array = []
	var _clouds: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 1986
		for i in 70:
			_stars.append([Vector2(rng.randf() * 640.0, rng.randf() * 150.0), rng.randf_range(0.3, 1.0), rng.randf() * TAU])
		for i in 7:
			_clouds.append([rng.randf() * 900.0, rng.randf_range(30, 130), rng.randf_range(60, 150), rng.randf_range(4, 11)])

	func _process(delta: float) -> void:
		_t += delta
		flash = maxf(flash - delta * 2.5, 0.0)
		if randf() < delta * 0.05:
			flash = 1.0
		# o céu muda devagar: redesenha a ~10 Hz (relâmpago, a cada quadro)
		_frame += 1
		if flash > 0.0 or _frame % 6 == 0:
			queue_redraw()

	func _draw() -> void:
		var top := Color("0a0f1c").lerp(Color("2a3550"), 1.0 - night)
		var mid := Color("1c2235").lerp(Color("5a5a70"), 1.0 - night)
		var low := Color("3d3343").lerp(Color("9a7462"), 1.0 - night)
		var h := size.y
		# gradiente suave em dois trechos (polígonos com cor por vértice)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, h * 0.45), Vector2(0, h * 0.45)]),
			PackedColorArray([top, top, mid, mid]))
		draw_polygon(PackedVector2Array([Vector2(0, h * 0.45), Vector2(size.x, h * 0.45), Vector2(size.x, h), Vector2(0, h)]),
			PackedColorArray([mid, mid, low, low]))
		# estrelas piscando
		for s: Array in _stars:
			var a: float = float(s[1]) * (0.55 + 0.45 * sin(_t * 1.7 + float(s[2]))) * night
			draw_rect(Rect2(s[0], Vector2.ONE), Color(0.85, 0.9, 1.0, a))
		# lua com halo e crateras
		# parada no céu: está "no infinito". Antes andava com a câmera e voltava
		# 40 px a cada 400 m, e o redesenho a 10 Hz a fazia andar aos trancos.
		var moon := Vector2(470.0, 58.0)
		for i in 5:
			draw_circle(moon, 14.0 + i * 7.0, Color(0.75, 0.82, 0.95, 0.05 * night))
		draw_circle(moon, 12.0, Color("d9dccf"))
		draw_circle(moon + Vector2(3, -2), 12.0, Color("b9bdb0", 0.35))
		draw_circle(moon + Vector2(-4, 2), 2.5, Color("aeb2a4"))
		draw_circle(moon + Vector2(3, 5), 1.6, Color("aeb2a4"))
		draw_circle(moon + Vector2(2, -5), 1.2, Color("aeb2a4"))
		# nuvens lentas: muitas bolhas achatadas e translúcidas, topo iluminado
		for c: Array in _clouds:
			var cx := fposmod(float(c[0]) - cam_x * 0.02 + _t * c[3], 900.0) - 130.0
			var cy: float = c[1]
			var w: float = c[2]
			var col := Color("2b3146").lerp(Color("8a8796"), 1.0 - night)
			col.a = 0.16
			var lit := Color(0.75, 0.8, 0.95, 0.05 + 0.05 * night)
			for k in 9:
				var f := float(k) / 8.0
				var kx := cx + w * f
				var r := w * (0.16 + 0.12 * sin(f * PI)) * (0.8 + 0.3 * sin(k * 2.3 + float(c[1])))
				draw_set_transform(Vector2(kx, cy - sin(f * PI) * w * 0.05), 0.0, Vector2(1.0, 0.38))
				draw_circle(Vector2.ZERO, r, col)
				draw_circle(Vector2(-r * 0.15, -r * 0.35), r * 0.7, lit)
			draw_set_transform(Vector2.ZERO)
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.8, 1.0, flash * 0.2))


class LayerPainter extends Node2D:
	var kind := "picos"
	var seed_value := 1
	var night := 0.5

	func _fog(y0: float, y1: float, col: Color) -> void:
		var c0 := Color(col, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(LAYER_W, y0), Vector2(LAYER_W, y1), Vector2(0, y1)]),
			PackedColorArray([c0, c0, col, col]))

	## Silhueta de serra que fecha certinho nas bordas (repete sem emenda).
	func _ridge(rng: RandomNumberGenerator, y0: float, amp: float, step_min: float, step_max: float, col: Color) -> PackedVector2Array:
		var pts := PackedVector2Array([Vector2(0, LAYER_H), Vector2(0, y0)])
		var x := 0.0
		while x < LAYER_W:
			x = minf(x + rng.randf_range(step_min, step_max), LAYER_W)
			var y := y0 + rng.randf_range(-amp, amp * 0.4) if x < LAYER_W else y0
			pts.append(Vector2(x, y))
		pts.append(Vector2(LAYER_W, LAYER_H))
		draw_colored_polygon(pts, col)
		return pts

	func _pine(x: float, base: float, th: float, col: Color) -> void:
		for k in 4:
			var ky := base - th * (0.22 + k * 0.22)
			var kw := th * (0.3 - k * 0.06)
			draw_colored_polygon(PackedVector2Array([Vector2(x, ky - th * 0.3), Vector2(x + kw, ky), Vector2(x - kw, ky)]), col)
		draw_rect(Rect2(x - 1, base - th * 0.25, 2, th * 0.25), col.darkened(0.3))

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var w := float(LAYER_W)
		var h := float(LAYER_H)
		var fog := Color("3a3a4c").lerp(Color("8d8090"), 1.0 - night)
		match kind:
			"picos":
				var pts := _ridge(rng, h * 0.42, 90.0, 50.0, 110.0, Color("2c3548"))
				# neve nos cumes acompanhando as encostas, lado da lua mais claro
				for i in range(2, pts.size() - 2):
					var p := pts[i]
					var l := pts[i - 1]
					var r := pts[i + 1]
					var d := clampf((h * 0.42 - p.y) * 0.3, 5.0, 20.0)
					if l.y - p.y > d * 1.6 and r.y - p.y > d * 1.6 and p.y < h * 0.42 - 30.0:
						var a := p + (l - p) * minf(d / (l.y - p.y), 1.0)
						var b := p + (r - p) * minf(d / (r.y - p.y), 1.0)
						var dip := Vector2(p.x + (b.x - p.x) * 0.15, p.y + d + 3.0)
						draw_colored_polygon(PackedVector2Array([p, b, dip + Vector2(6, -3), dip, dip + Vector2(-7, -4), a]), P.SNOW.darkened(0.4))
						draw_colored_polygon(PackedVector2Array([p, b, dip + Vector2(6, -3), dip]), P.SNOW.darkened(0.12))
				# luar na encosta direita de cada pico
				for i in range(2, pts.size() - 2):
					var p := pts[i]
					var r := pts[i + 1]
					if p.y < r.y:
						draw_line(p, r, Color(0.7, 0.75, 0.9, 0.12), 2.0)
				_fog(h * 0.45, h, Color(fog, 0.85))
			"serra":
				_ridge(rng, h * 0.42, 50.0, 30.0, 70.0, Color("222a38"))
				var x := 0.0
				while x < w:
					var y := h * 0.42 + rng.randf_range(-10, 30)
					_pine(x, y + 8.0, rng.randf_range(8, 14), Color("1c2430"))
					x += rng.randf_range(4, 12)
				_fog(h * 0.4, h, Color(fog, 0.7))
			"ruinas":
				var x := 10.0
				var col := Color("1d232c")
				while x < w - 40.0:
					var r := rng.randf()
					if r < 0.55:
						# bloco de apartamentos soviético (khrushchyovka), meio destruído
						var bw := rng.randf_range(50, 110)
						var floors := rng.randi_range(4, 9)
						var top := h * 0.75 - floors * 11.0
						draw_rect(Rect2(x, top, bw, h - top), col)
						var cut := rng.randf_range(0.0, 1.0)
						if cut < 0.5:  # pedaço desabado
							draw_colored_polygon(PackedVector2Array([Vector2(x + bw * 0.6, top - 1), Vector2(x + bw + 1, top - 1),
								Vector2(x + bw + 1, top + rng.randf_range(15, 35))]), Color(0, 0, 0, 0))
						for fy in floors:
							for fx in int(bw / 9.0):
								var wx := x + 4 + fx * 9.0
								var wy := top + 4 + fy * 11.0
								var lit := rng.randf()
								var c := Color("141920")
								if lit < 0.05:
									c = P.SPORE_AMBER.darkened(0.35)
								elif lit < 0.07:
									c = P.SPORE_CYAN.darkened(0.5)
								draw_rect(Rect2(wx, wy, 5, 6), c)
						x += bw + rng.randf_range(10, 40)
					elif r < 0.7:
						# torre de rádio com luz vermelha
						var th := rng.randf_range(90, 140)
						var base := h * 0.8
						draw_line(Vector2(x, base), Vector2(x + 6, base - th), col.lightened(0.05), 1.5)
						draw_line(Vector2(x + 12, base), Vector2(x + 6, base - th), col.lightened(0.05), 1.5)
						for k in 8:
							var yy := base - th * k / 8.0
							draw_line(Vector2(x + k * 0.75, yy), Vector2(x + 12 - k * 0.75, yy - th / 8.0), col.lightened(0.05), 1.0)
						draw_circle(Vector2(x + 6, base - th), 2.0, P.DANGER)
						draw_circle(Vector2(x + 6, base - th), 5.0, Color(P.DANGER, 0.25))
						x += 40.0
					else:
						# chaminé de fábrica
						var ch := rng.randf_range(60, 110)
						draw_rect(Rect2(x, h * 0.78 - ch, 10, ch + 80), col)
						draw_rect(Rect2(x - 2, h * 0.78 - ch, 14, 4), col.lightened(0.04))
						draw_rect(Rect2(x - 30, h * 0.78 - 30, 70, 120), col)
						x += 70.0
				draw_rect(Rect2(0, h * 0.8, w, h * 0.2), col)
				_fog(h * 0.55, h, Color(fog, 0.55))
			"floresta":
				var back := Color("152019")
				var front := Color("101813")
				var x := 0.0
				while x < w:
					_pine(x, h * 0.72 + rng.randf_range(-6, 6), rng.randf_range(40, 70), back)
					x += rng.randf_range(8, 18)
				x = 4.0
				while x < w:
					_pine(x, h * 0.8 + rng.randf_range(-4, 4), rng.randf_range(50, 90), front)
					x += rng.randf_range(10, 26)
				draw_rect(Rect2(0, h * 0.78, w, h * 0.22), front)
				_fog(h * 0.6, h, Color(fog, 0.35))
			"postes":
				var col := Color("0c1013")
				var x := 30.0
				var prev := Vector2(-1, -1)
				while x < w - 30.0:
					var base := h * 0.86
					var ph := rng.randf_range(70, 90)
					# poste de madeira com cruzeta e fios caídos
					draw_line(Vector2(x, base), Vector2(x, base - ph), col, 3.0)
					draw_line(Vector2(x - 9, base - ph + 6), Vector2(x + 9, base - ph + 6), col, 2.0)
					var top := Vector2(x, base - ph + 6)
					if prev.x >= 0.0:
						for k in 2:
							var a := prev + Vector2(-8 + k * 16, 0)
							var b := top + Vector2(-8 + k * 16, 0)
							var mid := (a + b) * 0.5 + Vector2(0, 12 + k * 3)
							draw_polyline(PackedVector2Array([a, (a + mid) * 0.5 + Vector2(0, 3), mid, (mid + b) * 0.5 + Vector2(0, 3), b]), col, 1.0)
					prev = top
					var r := rng.randf()
					if r < 0.35:
						# carcaça de carro
						var cx := x + rng.randf_range(40, 90)
						draw_colored_polygon(PackedVector2Array([Vector2(cx - 26, base), Vector2(cx - 24, base - 9), Vector2(cx - 10, base - 10),
							Vector2(cx - 5, base - 18), Vector2(cx + 12, base - 18), Vector2(cx + 18, base - 10), Vector2(cx + 26, base - 8), Vector2(cx + 27, base)]), col)
						draw_circle(Vector2(cx - 15, base), 5, col)
						draw_circle(Vector2(cx + 16, base + 2), 5, col)
					elif r < 0.55:
						# placa de estrada soviética
						var sx := x + rng.randf_range(40, 90)
						draw_line(Vector2(sx, base), Vector2(sx, base - 34), col, 2.0)
						draw_rect(Rect2(sx - 16, base - 48, 32, 16), col)
						draw_rect(Rect2(sx - 14, base - 46, 28, 12), Color("1d3a2a").darkened(0.5))
						draw_line(Vector2(sx - 10, base - 40), Vector2(sx + 10, base - 40), Color("6b7a70", 0.5), 1.0)
					x += rng.randf_range(120, 170)
				draw_rect(Rect2(0, h * 0.86, w, h * 0.14), col)
