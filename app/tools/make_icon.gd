extends SceneTree
## Gera o ícone do jogo por código (padrão do estúdio, como o OverFlow):
## icons/icone_1024.png, icone_192.png e as camadas adaptativas do Android
## (icons/adaptativo_fundo_432.png e icons/adaptativo_frente_432.png).
## Rodar com janela (precisa renderizar), na raiz do repositório:
##   godot --path app -s tools/make_icon.gd
## O carro é desenhado pelo mesmo pintor do jogo (gfx/vehicle_painter.gd).

const Painter := preload("res://gfx/vehicle_painter.gd")
const P := preload("res://gfx/palette.gd")


class Art extends Node2D:
	## "tudo", "fundo" (céu e montanha) ou "frente" (carro e esporos, sem fundo)
	var part := "tudo"
	var side := 1024.0

	func _draw() -> void:
		var s := side / 1024.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		if part != "frente":
			_background()
		if part != "fundo":
			_foreground(part == "frente")

	func _background() -> void:
		# céu: noite azulada descendo para um brilho âmbar de esporos no horizonte
		var bands := 24
		for i in bands:
			var t := float(i) / bands
			var c := Color("0b1020").lerp(Color("2a2140"), t).lerp(Color("8a4a2a"), pow(t, 3.0))
			draw_rect(Rect2(0, 1024.0 * t, 1024, 1024.0 / bands + 2), c)
		# lua grande com halo
		var moon := Vector2(745, 250)
		for k in 6:
			draw_circle(moon, 150.0 + k * 34.0, Color(0.85, 0.88, 1.0, 0.035))
		draw_circle(moon, 132, Color("e7e4d6"))
		draw_circle(moon + Vector2(34, -22), 122, Color("cfcbbd", 0.5))
		for cr: Array in [[Vector2(-40, 30), 22.0], [Vector2(30, 60), 14.0], [Vector2(20, -50), 11.0], [Vector2(-60, -30), 9.0]]:
			draw_circle(moon + cr[0], cr[1], Color("c2bead"))
		# Monte Kholodny: duas camadas de silhueta, neve e o bunker com luz vermelha
		draw_colored_polygon(PackedVector2Array([Vector2(0, 760), Vector2(170, 560), Vector2(300, 640),
			Vector2(470, 380), Vector2(560, 300), Vector2(650, 420), Vector2(820, 520), Vector2(1024, 610), Vector2(1024, 1024), Vector2(0, 1024)]),
			Color("1c2233"))
		draw_colored_polygon(PackedVector2Array([Vector2(560, 300), Vector2(610, 372), Vector2(578, 360), Vector2(545, 392), Vector2(520, 350)]), P.SNOW)
		draw_colored_polygon(PackedVector2Array([Vector2(470, 380), Vector2(520, 350), Vector2(498, 412), Vector2(470, 400), Vector2(445, 420)]), P.SNOW.darkened(0.2))
		draw_rect(Rect2(536, 270, 48, 32), Color("0d1119"))
		draw_line(Vector2(572, 270), Vector2(572, 236), Color("0d1119"), 5.0)
		draw_circle(Vector2(572, 232), 9, P.DANGER)
		draw_circle(Vector2(572, 232), 24, Color(P.DANGER, 0.25))
		# chão em primeiro plano com a rampa de tábuas
		draw_colored_polygon(PackedVector2Array([Vector2(0, 860), Vector2(260, 840), Vector2(420, 900), Vector2(1024, 880),
			Vector2(1024, 1024), Vector2(0, 1024)]), Color("15110f"))
		draw_colored_polygon(PackedVector2Array([Vector2(0, 860), Vector2(260, 840), Vector2(330, 760), Vector2(345, 765), Vector2(290, 850), Vector2(0, 872)]), P.OCHRE.darkened(0.3))
		draw_polyline(PackedVector2Array([Vector2(0, 860), Vector2(260, 840), Vector2(330, 760)]), P.OCHRE_LIGHT, 10.0)
		# infectados em silhueta esperando embaixo, com olhos brilhando
		for z: Array in [[Vector2(640, 905), 1.0], [Vector2(760, 915), 1.2], [Vector2(880, 900), 0.9], [Vector2(960, 912), 1.1]]:
			_zombie(z[0], z[1])

	func _zombie(feet: Vector2, k: float) -> void:
		var c := Color("0a0c0e")
		draw_colored_polygon(PackedVector2Array([feet + Vector2(-26, 0) * k, feet + Vector2(-16, -110) * k, feet + Vector2(16, -112) * k, feet + Vector2(24, 0) * k]), c)
		draw_circle(feet + Vector2(0, -132) * k, 24 * k, c)
		draw_line(feet + Vector2(-12, -100) * k, feet + Vector2(-70, -86) * k, c, 13 * k)
		draw_line(feet + Vector2(12, -102) * k, feet + Vector2(-50, -112) * k, c, 13 * k)
		draw_circle(feet + Vector2(-9, -136) * k, 4.5 * k, P.SPORE_AMBER)
		draw_circle(feet + Vector2(7, -136) * k, 4.5 * k, P.SPORE_AMBER)

	func _foreground(adaptive: bool) -> void:
		# esporos flutuando
		var rng := RandomNumberGenerator.new()
		rng.seed = 4625
		for i in 40:
			var p := Vector2(rng.randf() * 1024, rng.randf() * 1024)
			if adaptive and p.distance_to(Vector2(512, 512)) > 330:
				continue
			var col := P.SPORE_CYAN if rng.randf() < 0.5 else P.SPORE_AMBER
			var r := rng.randf_range(4, 11)
			draw_circle(p, r * 2.2, Color(col, 0.15))
			draw_circle(p, r, col)
		# farol: feixe largo saindo do carro
		var center := Vector2(512, 540) if adaptive else Vector2(420, 600)
		var scale := 6.4 if adaptive else 7.4
		var tilt := -0.32
		var lamp := center + Vector2(37, -5).rotated(tilt) * scale
		var dir := Vector2.RIGHT.rotated(tilt - 0.05)
		var beam := PackedVector2Array([lamp, lamp + dir.rotated(-0.22) * 900, lamp + dir.rotated(0.22) * 900])
		draw_colored_polygon(beam, Color(1.0, 0.92, 0.7, 0.16))
		draw_colored_polygon(PackedVector2Array([lamp, lamp + dir.rotated(-0.1) * 900, lamp + dir.rotated(0.1) * 900]), Color(1.0, 0.95, 0.8, 0.14))
		# o carro no ar, inclinado para cima, com propulsor aceso
		draw_set_transform(center * (side / 1024.0), tilt, Vector2(scale, scale) * (side / 1024.0))
		var levels := {&"motor": 2, &"transmissao": 1, &"pneus": 3, &"tanque": 2, &"grade": 3, &"propulsor": 2, &"arma": 2}
		Painter.draw_car(self, {
			"wheels": [Vector2(-23, 15), Vector2(23, 15)], "wheel_r": 10.5, "rest": 12.0, "wheelbase": 46.0,
			"wheel_angle": 0.6, "levels": levels, "boosting": true, "lost": [], "damage": 0.15,
			"blood": [[Vector2(28, -2), 2.4], [Vector2(31, 1), 1.6], [Vector2(24, 2), 1.2]],
			"burnt": false, "firing": true, "braking": false,
		})
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * (side / 1024.0))


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://icons"))
	await _render("tudo", 1024, "res://icons/icone_1024.png", false)
	await _render("tudo", 192, "res://icone_192.png", false)
	await _render("fundo", 432, "res://icons/adaptativo_fundo_432.png", false)
	await _render("frente", 432, "res://icons/adaptativo_frente_432.png", true)
	print("ICONES OK")
	quit(0)


func _render(part: String, px: int, path: String, transparent: bool) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.transparent_bg = transparent
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var art := Art.new()
	art.part = part
	art.side = float(px)
	vp.add_child(art)
	root.add_child(vp)
	await process_frame
	await process_frame
	await process_frame
	vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	vp.queue_free()
