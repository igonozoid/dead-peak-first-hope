extends Node2D
## Fundo em camadas de parallax. Cada camada distante é desenhada uma única vez
## dentro de um SubViewport (UPDATE_ONCE) e reaproveitada como textura em
## repetição, para manter 60 FPS em GPUs integradas (ART_BIBLE.md).

const P := preload("res://gfx/palette.gd")

const LAYER_W := 640
const LAYER_H := 240

var style := "cidade"
var night := 0.5
var sky: Control


func build(terrain_style: String, night_amount: float, base_y: float) -> void:
	style = terrain_style
	night = night_amount
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -100
	add_child(sky_layer)
	sky = SkyRect.new()
	sky.night = night
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky_layer.add_child(sky)
	var layers: Array = [["picos", 0.06, -60.0], ["cidade", 0.18, 10.0], ["pinheiros", 0.35, 40.0]]
	if style != "cidade":
		layers = [["picos", 0.06, -80.0], ["ruinas", 0.15, 0.0], ["pinheiros", 0.32, 30.0]]
	var seed_base := 7
	for l in layers:
		seed_base += 13
		_add_layer(l[0], l[1], base_y - LAYER_H + l[2], seed_base)


func _add_layer(kind: String, scroll: float, y: float, seed_value: int) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(LAYER_W, LAYER_H)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := LayerPainter.new()
	painter.kind = kind
	painter.seed_value = seed_value
	vp.add_child(painter)
	add_child(vp)
	var par := Parallax2D.new()
	par.scroll_scale = Vector2(scroll, scroll * 0.5)
	par.repeat_size = Vector2(LAYER_W, 0)
	par.repeat_times = 3
	add_child(par)
	var spr := Sprite2D.new()
	spr.texture = vp.get_texture()
	spr.centered = false
	spr.position = Vector2(0, y)
	par.add_child(spr)


class SkyRect extends Control:
	var night := 0.5
	var flash := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		flash = maxf(flash - delta * 2.5, 0.0)
		if randf() < delta * 0.05:
			flash = 1.0
		queue_redraw()

	func _draw() -> void:
		var top := P.SKY_TOP.lerp(Color("2a3550"), 1.0 - night)
		var low := P.SKY_LOW.lerp(Color("8a6a5a"), 1.0 - night)
		var n := 12
		for i in n:
			var t := float(i) / n
			draw_rect(Rect2(0, size.y * t, size.x, size.y / n + 1), top.lerp(low, t))
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.8, 1.0, flash * 0.18))


class LayerPainter extends Node2D:
	var kind := "picos"
	var seed_value := 1

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var w := float(LAYER_W)
		var h := float(LAYER_H)
		match kind:
			"picos":
				var pts := PackedVector2Array([Vector2(0, h)])
				var x := 0.0
				var y0 := h * 0.55
				pts.append(Vector2(0, y0))
				while x < w:
					x = minf(x + rng.randf_range(40, 90), w)
					var y := y0 + rng.randf_range(-70, 30) if x < w else y0
					pts.append(Vector2(x, y))
				pts.append(Vector2(w, h))
				draw_colored_polygon(pts, Color("2a3240"))
				for i in range(2, pts.size() - 2):
					if pts[i].y < y0 - 30:
						var p := pts[i]
						draw_colored_polygon(PackedVector2Array([p, p + Vector2(14, 16), p + Vector2(-12, 16)]), P.SNOW.darkened(0.25))
			"cidade", "ruinas":
				var x := 0.0
				var ruin := kind == "ruinas"
				while x < w:
					var bw := rng.randf_range(18, 46)
					var bh := rng.randf_range(40, 140) * (0.6 if ruin else 1.0)
					var col := Color("1f2630") if not ruin else Color("272b2a")
					var top := h - bh
					draw_rect(Rect2(x, top, bw, bh), col)
					if ruin:
						draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + bw, top),
							Vector2(x + bw * rng.randf_range(0.2, 0.8), top - rng.randf_range(4, 14))]), col)
					for wy in range(int(top) + 6, int(h) - 6, 10):
						for wx in range(int(x) + 4, int(x + bw) - 4, 8):
							var r := rng.randf()
							if r < 0.06:
								draw_rect(Rect2(wx, wy, 3, 4), P.SPORE_AMBER.darkened(0.2))
							elif r < 0.09:
								draw_rect(Rect2(wx, wy, 3, 4), P.SPORE_CYAN.darkened(0.4))
					x += bw + rng.randf_range(2, 10)
			"pinheiros":
				var x := 0.0
				while x < w:
					var th := rng.randf_range(30, 70)
					var base := h - rng.randf_range(0, 20)
					var col := Color("18231d")
					for k in 3:
						var ky := base - th * (0.3 + k * 0.28)
						var kw := th * (0.32 - k * 0.07)
						draw_colored_polygon(PackedVector2Array([
							Vector2(x, ky - th * 0.3), Vector2(x + kw, ky), Vector2(x - kw, ky)]), col)
					draw_rect(Rect2(x - 1.5, base - th * 0.3, 3, th * 0.3), Color("1b1612"))
					x += rng.randf_range(10, 28)
				draw_rect(Rect2(0, h - 20, w, 20), Color("18231d"))
