extends RefCounted
## Desenho procedural do carro e das pessoas. Funções estáticas que pintam
## num CanvasItem dentro de _draw(). Coordenadas locais ao chassi, +x = frente,
## y = 0 na linha de fixação da suspensão.
## As peças do carro vêm de car_parts(levels): a garagem e a corrida usam a
## mesma lista, então uma compra muda o desenho na hora.

const P := preload("res://gfx/palette.gd")


static func draw_wheel(ci: CanvasItem, pos: Vector2, r: float, angle: float, tread: int = 0) -> void:
	ci.draw_circle(pos, r, P.RUBBER)
	if tread > 0:
		var knobs := 8 + tread * 2
		for i in knobs:
			var a := angle + TAU * i / knobs
			var d := Vector2.from_angle(a)
			ci.draw_line(pos + d * (r - 0.5), pos + d * (r + 0.6 + tread * 0.35), P.RUBBER, 1.5)
	ci.draw_arc(pos, r - 1.2, 0.0, TAU, 16, Color(0.3, 0.32, 0.36), 1.0)
	ci.draw_circle(pos, maxf(r * 0.38, 1.2), P.STEEL)
	for i in 3:
		var a := angle + TAU * i / 3.0
		ci.draw_line(pos, pos + Vector2.from_angle(a) * (r - 1.6), P.STEEL, 1.0)


## Pessoa de traços simples. `pose` usa chaves opcionais: hip, shoulder, head,
## hand_a, hand_b, foot_a, foot_b (Vector2). Cores mudam para infectados.
static func draw_person(ci: CanvasItem, pose: Dictionary, infected: bool = false) -> void:
	var skin := P.INFECTED_SKIN if infected else P.SKIN
	var top := Color("4b4237") if infected else P.JACKET
	var legs := Color("38332c") if infected else P.DENIM
	var hip: Vector2 = pose.get("hip", Vector2(0, -10))
	var sh: Vector2 = pose.get("shoulder", hip + Vector2(1, -9))
	var head: Vector2 = pose.get("head", sh + Vector2(1, -4))
	var fa: Vector2 = pose.get("foot_a", hip + Vector2(-2, 10))
	var fb: Vector2 = pose.get("foot_b", hip + Vector2(2, 10))
	var ha: Vector2 = pose.get("hand_a", sh + Vector2(5, 5))
	var hb: Vector2 = pose.get("hand_b", sh + Vector2(-3, 6))
	# perna e braço de trás mais escuros
	ci.draw_line(hip, (hip + fb) * 0.5 + Vector2(1.5, -0.5), legs.darkened(0.3), 2.4)
	ci.draw_line((hip + fb) * 0.5 + Vector2(1.5, -0.5), fb, legs.darkened(0.3), 2.0)
	ci.draw_line(sh, hb, top.darkened(0.35), 1.8)
	ci.draw_line(hip, sh, top, 4.0)
	ci.draw_line(hip, (hip + fa) * 0.5 + Vector2(1.5, -0.5), legs, 2.6)
	ci.draw_line((hip + fa) * 0.5 + Vector2(1.5, -0.5), fa, legs, 2.2)
	ci.draw_line(fa, fa + Vector2(2.5, 0), P.RUBBER, 1.6)
	ci.draw_line(sh, (sh + ha) * 0.5 + Vector2(0, 1), top, 2.0)
	ci.draw_line((sh + ha) * 0.5 + Vector2(0, 1), ha, skin, 1.6)
	ci.draw_circle(head, 3.0, skin)
	if infected:
		ci.draw_circle(head + Vector2(1.4, -0.3), 0.7, P.SPORE_AMBER)
		ci.draw_circle(head + Vector2(-1.0, -2.0), 1.1, P.SPORE_CYAN.darkened(0.2))
	else:
		ci.draw_arc(head + Vector2(-0.4, -0.6), 3.0, PI * 1.05, PI * 1.95, 8, Color("2a1d14"), 1.8)


## Lista das peças visíveis do carro conforme os upgrades. Cada item:
## {"id": String, "level": int}. A ordem é a ordem de desenho.
static func car_parts(levels: Dictionary) -> Array:
	var parts: Array = []
	var lv := func(s: StringName) -> int: return int(levels.get(s, 0))
	if lv.call(&"propulsor") > 0:
		parts.append({"id": "propulsor", "level": lv.call(&"propulsor")})
	parts.append({"id": "tanque", "level": lv.call(&"tanque")})
	parts.append({"id": "motor", "level": lv.call(&"motor")})
	parts.append({"id": "transmissao", "level": lv.call(&"transmissao")})
	parts.append({"id": "pneus", "level": lv.call(&"pneus")})
	if lv.call(&"grade") > 0:
		parts.append({"id": "grade", "level": lv.call(&"grade")})
	if lv.call(&"arma") > 0:
		parts.append({"id": "arma", "level": lv.call(&"arma")})
	return parts


## Ponta do cano da arma de teto (local), para os traçantes dos tiros.
static func gun_muzzle(level: int) -> Vector2:
	return Vector2(12.0 + 2.0 * level, -24.5)


## Desenha o hatch soviético velho com Kaelen ao volante. d: wheels [traseira,
## dianteira], wheel_r, rest, wheelbase, wheel_angle, levels, boosting, lost
## (Array de ids de peças arrancadas).
static func draw_car(ci: CanvasItem, d: Dictionary) -> void:
	var wb: float = d.get("wheelbase", 46.0)
	var r: float = d.get("wheel_r", 9.0)
	var rest: float = d.get("rest", 10.0)  # altura do eixo em repouso (caixas de roda)
	var w: Array = d.get("wheels", [Vector2(-wb * 0.5, rest), Vector2(wb * 0.5, rest)])
	var ang: float = d.get("wheel_angle", 0.0)
	var levels: Dictionary = d.get("levels", {})
	var lost: Array = d.get("lost", [])
	var pneus := int(levels.get(&"pneus", 0))
	var paint := P.OCHRE
	var half := wb * 0.5 + 8.0  # para-choque a para-choque
	var ax := wb * 0.5  # posição dos eixos
	var glass := Color("1d2a33")
	# peças atrás da carroceria
	for part in car_parts(levels):
		if lost.has(part["id"]):
			continue
		var l: int = part["level"]
		match part["id"]:
			"propulsor":
				var len := 10.0 + l * 2.5
				var y0 := -13.0
				ci.draw_rect(Rect2(-half - len + 4, y0, len, 6), P.STEEL.darkened(0.2))
				ci.draw_rect(Rect2(-half - len + 4, y0, 3, 6), P.RUST)
				ci.draw_line(Vector2(-half - len + 4, y0 + 1), Vector2(-half + 4, y0 + 1), P.CHROME, 1.0)
				ci.draw_line(Vector2(-half + 2, y0 + 6), Vector2(-half + 5, -8), P.STEEL, 1.5)  # suporte
				if d.get("boosting", false):
					var flick := 7.0 + randf() * 7.0
					ci.draw_colored_polygon(PackedVector2Array([
						Vector2(-half - len + 4, y0), Vector2(-half - len - flick - 3, y0 + 3), Vector2(-half - len + 4, y0 + 6)]),
						P.SPORE_AMBER)
					ci.draw_colored_polygon(PackedVector2Array([
						Vector2(-half - len + 4, y0 + 1.5), Vector2(-half - len - flick * 0.5, y0 + 3), Vector2(-half - len + 4, y0 + 4.5)]),
						P.BONE)
			"transmissao":
				# cardã e diferencial por baixo do assoalho
				var sp := 2.5 + l * 0.7
				ci.draw_line(Vector2(-ax, 7), Vector2(ax, 7), P.STEEL.darkened(0.3), 1.5 + l * 0.3)
				ci.draw_circle(Vector2(-ax + 5, 7), sp, P.SLATE_LIGHT)
				ci.draw_arc(Vector2(-ax + 5, 7), sp, 0, TAU, 10, P.STEEL, 1.0)
	# carroceria
	var body := PackedVector2Array([
		Vector2(-half, -9), Vector2(-half + 2, -10), Vector2(-17, -10), Vector2(16, -10),
		Vector2(half - 2, -7), Vector2(half, -5), Vector2(half, 5), Vector2(half - 2, 6), Vector2(-half + 2, 6), Vector2(-half, 5)])
	ci.draw_colored_polygon(body, paint)
	var cabin := PackedVector2Array([Vector2(-26, -10), Vector2(-21, -21), Vector2(5, -21), Vector2(15, -10)])
	ci.draw_colored_polygon(cabin, paint.darkened(0.08))
	# janelas e coluna do meio
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-23, -11), Vector2(-19.5, -19), Vector2(-7, -19), Vector2(-7, -11)]), glass)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-5, -11), Vector2(-5, -19), Vector2(4, -19), Vector2(12, -11)]), glass)
	ci.draw_line(Vector2(-20, -18.5), Vector2(-9, -18.5), Color(P.SPORE_CYAN, 0.18), 1.0)  # reflexo
	# Kaelen ao volante
	ci.draw_line(Vector2(-1, -11), Vector2(0, -14), P.JACKET, 3.0)
	ci.draw_circle(Vector2(0.5, -16), 2.6, P.SKIN)
	ci.draw_arc(Vector2(0.2, -16.5), 2.6, PI * 1.05, PI * 1.95, 8, Color("2a1d14"), 1.6)
	ci.draw_line(Vector2(2, -13), Vector2(7, -12.5), P.SKIN.darkened(0.1), 1.2)
	# frisos, portas, maçaneta e ferrugem
	ci.draw_line(Vector2(-half, -9.5), Vector2(-17, -9.5), paint.lightened(0.2), 1.0)
	ci.draw_line(Vector2(16, -9.5), Vector2(half - 2, -6.5), paint.lightened(0.2), 1.0)
	ci.draw_line(Vector2(-half + 1, -3), Vector2(half - 1, -3), paint.darkened(0.25), 1.0)
	ci.draw_line(Vector2(-6, -10), Vector2(-6, 4), paint.darkened(0.3), 1.0)
	ci.draw_line(Vector2(13, -10), Vector2(13, 4), paint.darkened(0.3), 1.0)
	ci.draw_line(Vector2(-12, 5.5), Vector2(10, 5.5), paint.darkened(0.35), 1.0)  # soleira
	ci.draw_line(Vector2(-3, -7), Vector2(0, -7), P.CHROME.darkened(0.2), 1.0)
	ci.draw_circle(Vector2(-half + 4, 0), 2.0, P.RUST)
	ci.draw_circle(Vector2(-half + 5, 2), 1.4, P.RUST.darkened(0.2))
	ci.draw_circle(Vector2(8, 3), 1.6, P.RUST)
	# caixas de roda
	for sx: float in [-1.0, 1.0]:
		var arch := PackedVector2Array()
		for i in 13:
			arch.append(Vector2(sx * ax, rest) + Vector2.from_angle(PI + PI * i / 12.0) * (r + 1.5))
		ci.draw_colored_polygon(arch, Color("120f0d"))
	# para-choques, farol e lanterna
	ci.draw_line(Vector2(-half - 1, 3), Vector2(-half + 5, 3), P.STEEL, 2.0)
	ci.draw_line(Vector2(half - 5, 3), Vector2(half + 1, 3), P.STEEL, 2.0)
	ci.draw_rect(Rect2(half - 3, -6, 3, 3), P.SPORE_AMBER.lightened(0.4))
	ci.draw_rect(Rect2(-half, -8, 2, 3), P.DANGER)
	# peças por cima da carroceria
	for part in car_parts(levels):
		if lost.has(part["id"]):
			continue
		var l: int = part["level"]
		match part["id"]:
			"tanque":
				ci.draw_circle(Vector2(-half + 5, -6), 1.2, P.SLATE_DARK)  # tampa do tanque
				if l >= 1:  # galão no porta-malas
					ci.draw_rect(Rect2(-half + 1, -17, 7, 7), P.MOSS)
					ci.draw_rect(Rect2(-half + 2, -18, 3, 1.5), P.STEEL)
				if l >= 2:  # bagageiro de teto com galões extras
					ci.draw_line(Vector2(-20, -22.5), Vector2(4, -22.5), P.STEEL, 1.2)
					for i in l - 1:
						ci.draw_rect(Rect2(-19 + i * 7, -28.5, 6, 6), P.MOSS.lightened(0.05 * i))
						ci.draw_line(Vector2(-18 + i * 7, -27), Vector2(-14 + i * 7, -27), P.MOSS_LIGHT, 1.0)
			"motor":
				# tomada de ar no capô e escapamento
				if l >= 1:
					var sw := 5.0 + l * 2.0
					ci.draw_colored_polygon(PackedVector2Array([Vector2(18, -10), Vector2(18 + sw * 0.3, -10 - 1.5 - l * 0.6),
						Vector2(18 + sw, -10 - 1.5 - l * 0.6), Vector2(18 + sw + 1.5, -9)]), P.SLATE_LIGHT)
				if l >= 3:
					ci.draw_rect(Rect2(19, -14.5 - l * 0.4, 6, 2.5), P.CHROME)
				ci.draw_line(Vector2(-half + 4, 3), Vector2(-half - 3 - l, 3), P.CHROME.darkened(0.3 - l * 0.05), 1.5 + l * 0.3)
			"grade":
				# aríete / grade frontal
				var gh := 7.0 + l * 2.5
				var fx := half + 1.0
				ci.draw_line(Vector2(fx, 3), Vector2(fx + 2 + l, 3 - gh), P.STEEL, 2.0)
				ci.draw_line(Vector2(fx, 3), Vector2(fx + 3 + l, 4), P.STEEL, 2.0)
				for i in l + 1:
					var y := 3.0 - gh * (i + 1) / (l + 1.5)
					ci.draw_line(Vector2(fx - 1, y), Vector2(fx + 2 + l * (1.0 - float(i) / (l + 1)), y), P.STEEL.lightened(0.1), 1.2)
				if l >= 3:
					for i in 2:
						var y := 2.0 - i * gh * 0.45
						ci.draw_colored_polygon(PackedVector2Array([
							Vector2(fx + 2 + l, y - 1.5), Vector2(fx + 7 + l, y), Vector2(fx + 2 + l, y + 1.5)]), P.CHROME)
			"arma":
				var m := gun_muzzle(l)
				ci.draw_rect(Rect2(-6, -24, 10, 3), P.SLATE_LIGHT)
				ci.draw_rect(Rect2(-3, -27, 7, 4), P.SLATE_LIGHT.lightened(0.1))
				ci.draw_line(Vector2(4, m.y), m, P.STEEL, 1.6 + l * 0.2)
				if l >= 2:
					ci.draw_rect(Rect2(-9, -26, 4, 3), P.MOSS)  # caixa de munição
	draw_wheel(ci, w[0], r, ang, pneus)
	draw_wheel(ci, w[1], r, ang, pneus)
