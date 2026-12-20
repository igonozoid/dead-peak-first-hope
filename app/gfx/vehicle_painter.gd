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
			ci.draw_line(pos + d * (r - 0.5), pos + d * (r + 0.6 + tread * 0.35), P.RUBBER, 1.6)
	# flanco do pneu com brilho da lua em cima
	ci.draw_arc(pos, r - 1.0, PI * 1.1, PI * 1.6, 8, Color(0.32, 0.34, 0.38), 1.0)
	ci.draw_arc(pos, r - 1.0, PI * 0.1, PI * 0.9, 8, Color(0.06, 0.06, 0.07), 1.0)
	# roda de aço com furos e calota
	var rim := r * 0.55
	ci.draw_circle(pos, rim, P.STEEL.darkened(0.25))
	ci.draw_arc(pos, rim, PI, TAU, 10, P.STEEL.lightened(0.1), 0.8)
	for i in 4:
		var a := angle + TAU * i / 4.0
		ci.draw_circle(pos + Vector2.from_angle(a) * rim * 0.6, rim * 0.18, Color("1a1c20"))
	ci.draw_circle(pos, maxf(rim * 0.35, 1.0), P.CHROME.darkened(0.15))


## Pessoa de traços simples. `pose` usa chaves opcionais: hip, shoulder, head,
## hand_a, hand_b, foot_a, foot_b (Vector2). Cores mudam para infectados.
static func draw_person(ci: CanvasItem, pose: Dictionary, infected: bool = false) -> void:
	var skin: Color = pose.get("skin", P.INFECTED_SKIN if infected else P.SKIN)
	var top: Color = pose.get("top", Color("4b4237") if infected else P.JACKET)
	var legs: Color = pose.get("legs", Color("38332c") if infected else P.DENIM)
	var girth: float = pose.get("girth", 4.0)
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
	ci.draw_line(hip, sh, top, girth)
	if girth > 5.0:  # barriga
		ci.draw_circle(hip.lerp(sh, 0.4) + Vector2(girth * 0.25 * signf(sh.x - hip.x + 0.01), 0), girth * 0.62, top)
	ci.draw_line(hip, (hip + fa) * 0.5 + Vector2(1.5, -0.5), legs, 2.6)
	ci.draw_line((hip + fa) * 0.5 + Vector2(1.5, -0.5), fa, legs, 2.2)
	ci.draw_line(fa, fa + Vector2(2.5, 0), P.RUBBER, 1.6)
	ci.draw_line(sh, (sh + ha) * 0.5 + Vector2(0, 1), top, 2.0)
	ci.draw_line((sh + ha) * 0.5 + Vector2(0, 1), ha, skin, 1.6)
	var hr: float = pose.get("head_r", 3.0)
	ci.draw_circle(head, hr, skin)
	if infected:
		ci.draw_circle(head + Vector2(1.4, -0.3), 0.7, P.SPORE_AMBER)
		ci.draw_circle(head + Vector2(-1.0, -2.0), 1.1, P.SPORE_CYAN.darkened(0.2))
		ci.draw_line(head + Vector2(0.5, 1.5), head + Vector2(2.2, 1.2), P.BLOOD, 0.8)  # boca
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


## Ponto (local ao chassi) de onde cada peça se solta.
static func part_anchor(id: String) -> Vector2:
	return {
		"parachoque_d": Vector2(30, 3), "parachoque_t": Vector2(-30, 3), "capo": Vector2(22, -9),
		"porta": Vector2(3, -4), "grade": Vector2(35, -3), "arma": Vector2(0, -26),
		"propulsor": Vector2(-42, -12), "tanque": Vector2(-27, -14),
	}.get(id, Vector2.ZERO)


## Forma e cor de uma peça arrancada que sai voando: [PackedVector2Array, Color].
static func part_shape(id: String) -> Array:
	match id:
		"parachoque_d", "parachoque_t":
			return [PackedVector2Array([Vector2(-4, -1.2), Vector2(4, -1.2), Vector2(4.5, 1.2), Vector2(-4.5, 1.2)]), P.STEEL]
		"capo":
			return [PackedVector2Array([Vector2(-7, -1.5), Vector2(6, -1), Vector2(7, 1.5), Vector2(-7, 1.5)]), P.OCHRE]
		"porta":
			return [PackedVector2Array([Vector2(-9, -7), Vector2(2, -7), Vector2(9, 0), Vector2(9, 7), Vector2(-9, 7)]), P.OCHRE.darkened(0.08)]
		"grade":
			return [PackedVector2Array([Vector2(-2, -8), Vector2(2, -6), Vector2(3, 7), Vector2(-2, 7)]), P.STEEL.lightened(0.1)]
		"arma":
			return [PackedVector2Array([Vector2(-6, -2.5), Vector2(10, -1.5), Vector2(10, 1), Vector2(-6, 2.5)]), P.SLATE_LIGHT]
		"propulsor":
			return [PackedVector2Array([Vector2(-10, -3), Vector2(8, -3), Vector2(10, 0), Vector2(8, 3), Vector2(-10, 3)]), P.STEEL.darkened(0.2)]
		"tanque":
			return [PackedVector2Array([Vector2(-3.5, -3.5), Vector2(3.5, -3.5), Vector2(3.5, 3.5), Vector2(-3.5, 3.5)]), P.MOSS]
	return [PackedVector2Array([Vector2(-3, -3), Vector2(3, -3), Vector2(3, 3), Vector2(-3, 3)]), P.STEEL]


## Onde ficam, em cada veículo, as peças que no hatch estão no teto e no capô:
## gun (arma de teto), rack (bagageiro), hood (tomada de ar), boost (foguete),
## antenna (base da antena). Deslocamentos em relação ao hatch.
static func geom(kind: StringName) -> Dictionary:
	match kind:
		&"picape":
			return {"gun": Vector2(2, -2), "rack": Vector2(-14, 8), "hood": Vector2(4, -1), "boost": -1.0, "antenna": Vector2(-5, -23)}
		&"trator":
			return {"gun": Vector2(-3, -9), "rack": Vector2(-1, -9), "hood": Vector2(-2, 2), "boost": 3.0, "antenna": Vector2(-13, -30)}
		&"caminhao":
			return {"gun": Vector2(18, -6), "rack": Vector2(-14, -8), "hood": Vector2(10, -4), "boost": -6.0, "antenna": Vector2(10, -27)}
	return {"gun": Vector2.ZERO, "rack": Vector2.ZERO, "hood": Vector2.ZERO, "boost": 0.0, "antenna": Vector2(-20, -21)}


## Ponta do cano da arma de teto (local), para os traçantes dos tiros.
static func gun_muzzle(level: int, kind: StringName = &"carro") -> Vector2:
	return Vector2(14.0 + 2.0 * level, -27.5) + geom(kind)["gun"]


static func _quad(ci: CanvasItem, pts: PackedVector2Array, top: Color, bottom: Color) -> void:
	ci.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


## Desenha o hatch soviético velho com Kaelen ao volante. d: wheels [traseira,
## dianteira], wheel_r, rest, wheelbase, wheel_angle, levels, boosting, lost
## (ids de peças arrancadas), damage (0..1), blood ([pos, raio]), burnt,
## firing (clarão da arma), braking (lanterna mais forte).
static func draw_car(ci: CanvasItem, d: Dictionary) -> void:
	var wb: float = d.get("wheelbase", 46.0)
	var r: float = d.get("wheel_r", 9.0)
	var rest: float = d.get("rest", 10.0)
	var w: Array = d.get("wheels", [Vector2(-wb * 0.5, rest), Vector2(wb * 0.5, rest)])
	var ang: float = d.get("wheel_angle", 0.0)
	var levels: Dictionary = d.get("levels", {})
	var lost: Array = d.get("lost", [])
	var dmg: float = d.get("damage", 0.0)
	var burnt: bool = d.get("burnt", false)
	var pneus := int(levels.get(&"pneus", 0))
	var paint := Color("2b2420") if burnt else P.OCHRE
	var light := Color("3a302a") if burnt else P.OCHRE_LIGHT
	var shade := paint.darkened(0.35)
	var half := wb * 0.5 + 8.0  # para-choque a para-choque
	var ax := wb * 0.5  # posição dos eixos
	var glass_top := Color("05070a") if burnt else Color("3e5a6a")
	var glass_low := Color("05070a") if burnt else Color("121b22")
	var has := func(id: String) -> bool: return not lost.has(id)
	var kind: StringName = d.get("kind", &"carro")
	var g := geom(kind)
	var go: Vector2 = g["gun"]
	var ro: Vector2 = g["rack"]
	var ho: Vector2 = g["hood"]
	# ---- peças atrás da carroceria
	for part in car_parts(levels):
		if lost.has(part["id"]):
			continue
		var l: int = part["level"]
		match part["id"]:
			"propulsor":
				var len := 12.0 + l * 2.5
				var x0 := -half - len + 3.0
				var y0 := -15.0 + float(g["boost"])
				# suporte soldado no porta-malas
				ci.draw_line(Vector2(-half + 1, -9), Vector2(-half - 2, y0 + 6), P.STEEL.darkened(0.3), 2.0)
				# corpo do foguete com anéis
				_quad(ci, PackedVector2Array([Vector2(x0, y0), Vector2(-half + 4, y0), Vector2(-half + 4, y0 + 7), Vector2(x0, y0 + 7)]),
					P.STEEL.lightened(0.15), P.STEEL.darkened(0.45))
				for k in 2 + l:
					var rx := x0 + 4.0 + k * (len - 6.0) / (1.0 + l)
					ci.draw_line(Vector2(rx, y0), Vector2(rx, y0 + 7), P.SLATE_DARK, 1.0)
				ci.draw_rect(Rect2(-half - 1, y0 + 1, 4, 5), P.DANGER.darkened(0.3))  # ogiva
				# aletas e bocal
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 4, y0), Vector2(x0 - 1, y0 - 4), Vector2(x0, y0)]), P.RUST)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 4, y0 + 7), Vector2(x0 - 1, y0 + 11), Vector2(x0, y0 + 7)]), P.RUST)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0 + 1), Vector2(x0 - 4, y0 - 0.5), Vector2(x0 - 4, y0 + 7.5), Vector2(x0, y0 + 6)]), P.SLATE_DARK)
				if d.get("boosting", false):
					var flick := 10.0 + randf() * 10.0
					var n0 := Vector2(x0 - 4, y0 + 3.5)
					ci.draw_colored_polygon(PackedVector2Array([n0 + Vector2(0, -4.5), n0 + Vector2(-flick - 8, 0), n0 + Vector2(0, 4.5)]), Color(1.0, 0.35, 0.08, 0.85))
					ci.draw_colored_polygon(PackedVector2Array([n0 + Vector2(0, -3), n0 + Vector2(-flick, 0), n0 + Vector2(0, 3)]), P.SPORE_AMBER)
					ci.draw_colored_polygon(PackedVector2Array([n0 + Vector2(0, -1.5), n0 + Vector2(-flick * 0.45, 0), n0 + Vector2(0, 1.5)]), Color(1, 0.97, 0.85))
			"transmissao":
				# cardã e diferencial por baixo do assoalho
				var sp := 2.5 + l * 0.7
				ci.draw_line(Vector2(-ax, 7), Vector2(ax, 7), P.STEEL.darkened(0.3), 1.5 + l * 0.3)
				ci.draw_circle(Vector2(-ax + 5, 7), sp, P.SLATE_LIGHT)
				ci.draw_arc(Vector2(-ax + 5, 7), sp, 0, TAU, 10, P.STEEL, 1.0)
	# antena atrás do teto (no jogo ela balança e é desenhada à parte)
	if not d.get("skip_antenna", false):
		draw_antenna(ci, 0.0, burnt, g["antenna"])
	if kind != &"carro":
		_draw_other_body(ci, kind, d, half, ax, r, rest, w, burnt, dmg, has)
	else:
		# ---- carroceria: base, faixa iluminada em cima e sombra embaixo
		var body := PackedVector2Array([
			Vector2(-half, -9), Vector2(-half + 2, -10.5), Vector2(-17, -10.5), Vector2(16, -10.5),
			Vector2(half - 2, -8), Vector2(half, -6), Vector2(half, 5), Vector2(half - 2, 6), Vector2(-half + 2, 6), Vector2(-half, 5)])
		ci.draw_colored_polygon(body, paint)
		_quad(ci, PackedVector2Array([Vector2(-half + 1, -10), Vector2(half - 2, -8), Vector2(half - 1, -5.5), Vector2(-half + 1, -6.5)]),
			light, paint)
		_quad(ci, PackedVector2Array([Vector2(-half, 1), Vector2(half, 1), Vector2(half - 2, 6), Vector2(-half + 2, 6)]),
			paint, shade)
		# cabine com teto iluminado
		var cabin := PackedVector2Array([Vector2(-26, -10.5), Vector2(-21.5, -21), Vector2(5, -21), Vector2(15, -10.5)])
		ci.draw_colored_polygon(cabin, paint.darkened(0.06))
		ci.draw_line(Vector2(-21, -21), Vector2(4.5, -21), light, 1.0)
		# vidros com gradiente, reflexo e a silhueta do motorista
		var rear_glass := PackedVector2Array([Vector2(-23.5, -11.5), Vector2(-20, -19.5), Vector2(-7.5, -19.5), Vector2(-7.5, -11.5)])
		var front_glass := PackedVector2Array([Vector2(-5.5, -19.5), Vector2(4, -19.5), Vector2(12.5, -11.5), Vector2(-5.5, -11.5)])
		ci.draw_polygon(rear_glass, PackedColorArray([glass_low, glass_top, glass_top, glass_low]))
		if has.call("porta"):
			ci.draw_polygon(front_glass, PackedColorArray([glass_top, glass_top, glass_low, glass_low]))
		else:
			ci.draw_colored_polygon(front_glass, Color("0a0c0e"))
		if not burnt:
			# Kaelen: silhueta escura contra o vidro, com a nuca iluminada pelo painel
			ci.draw_circle(Vector2(-0.5, -15.8), 2.7, Color("0b0f13"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-4, -11.5), Vector2(-3, -13.5), Vector2(2, -13.5), Vector2(3.5, -11.5)]), Color("0b0f13"))
			ci.draw_line(Vector2(2.6, -17), Vector2(2.6, -15), Color(P.SPORE_AMBER, 0.35), 0.8)
			ci.draw_line(Vector2(3, -13), Vector2(7.5, -12.5), Color("0b0f13"), 1.2)  # braço no volante
			ci.draw_rect(Rect2(-16, -15.5, 3, 4), Color("0b0f13", 0.8))  # encosto de trás
			# reflexos diagonais
			ci.draw_line(Vector2(-18, -12), Vector2(-14.5, -19), Color(1, 1, 1, 0.12), 1.5)
			ci.draw_line(Vector2(-13, -12), Vector2(-11, -16), Color(1, 1, 1, 0.08), 1.0)
			ci.draw_line(Vector2(6, -12), Vector2(3, -18), Color(1, 1, 1, 0.12), 1.5)
		ci.draw_line(Vector2(-7, -11), Vector2(-7, -20), paint.darkened(0.25), 2.0)  # coluna do meio
		# vidros trincados / quebrados
		if dmg > 0.3:
			var c0 := Vector2(7, -15)
			for k in 5:
				var a := k * 1.3 + 0.4
				ci.draw_line(c0, c0 + Vector2.from_angle(a) * (3.0 + k % 3 * 2.0), Color(0.85, 0.9, 0.95, 0.55), 0.6)
		if dmg > 0.6:
			var c1 := Vector2(-15, -15.5)
			for k in 5:
				ci.draw_line(c1, c1 + Vector2.from_angle(k * 1.25) * (2.5 + k % 2 * 3.0), Color(0.85, 0.9, 0.95, 0.5), 0.6)
		if dmg > 0.85:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-20, -19), Vector2(-14, -16), Vector2(-10, -19), Vector2(-12, -12), Vector2(-22, -12)]), Color("07090b"))
		# porta, maçaneta, frisos e retrovisor
		if has.call("porta"):
			ci.draw_line(Vector2(-6, -10.5), Vector2(-6, 4), paint.darkened(0.3), 1.0)
			ci.draw_line(Vector2(13, -10.5), Vector2(13, 4), paint.darkened(0.3), 1.0)
			ci.draw_line(Vector2(-3, -7), Vector2(0, -7), P.CHROME.darkened(0.2), 1.0)
			ci.draw_rect(Rect2(11.5, -14, 3, 2), Color("15181b"))  # retrovisor
			ci.draw_line(Vector2(12.5, -12), Vector2(13.5, -10.5), Color("15181b"), 1.0)
		else:
			# porta arrancada: banco e pernas do Kaelen à mostra
			ci.draw_rect(Rect2(-6, -11, 19, 15), Color("0d0f11"))
			ci.draw_rect(Rect2(-5, -9, 4, 11), Color("3a2a1e"))
			ci.draw_line(Vector2(-1, -2), Vector2(8, 0), P.DENIM, 2.4)
			ci.draw_line(Vector2(8, 0), Vector2(9, 4), P.DENIM, 2.0)
		ci.draw_line(Vector2(-half + 1, -3), Vector2(half - 1, -3), paint.darkened(0.22), 1.0)
		ci.draw_line(Vector2(-12, 5.5), Vector2(10, 5.5), shade.darkened(0.2), 1.0)  # soleira
		# capô (ou o motor exposto se o capô voou)
		if has.call("capo"):
			ci.draw_line(Vector2(16, -10), Vector2(half - 3, -7.5), light.lightened(0.1), 1.0)
		else:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(15, -10.5), Vector2(half - 2, -8), Vector2(half - 2, -5), Vector2(15, -5)]), Color("121416"))
			ci.draw_rect(Rect2(17, -11.5, 8, 5), P.SLATE_LIGHT)
			ci.draw_line(Vector2(18, -12), Vector2(24, -12), P.CHROME.darkened(0.3), 1.0)
			ci.draw_circle(Vector2(26, -8), 1.5, P.RUST)
		# ferrugem, sujeira e tampa do tanque
		var rust := P.RUST.darkened(0.1)
		ci.draw_circle(Vector2(-half + 4, 2), 2.0, rust)
		ci.draw_circle(Vector2(-half + 6, 4), 1.4, rust.darkened(0.2))
		ci.draw_circle(Vector2(8, 3.5), 1.6, rust)
		ci.draw_circle(Vector2(21, 2), 1.1, rust)
		for k in 9:
			ci.draw_rect(Rect2(-half + 3 + k * 6.7, 3.5 + (k % 3) * 0.6, 2, 1), Color("3b2f25", 0.7))
		ci.draw_circle(Vector2(-24, -6.5), 1.2, P.SLATE_DARK)
		# amassados e arranhões (aparecem com o dano)
		var dents := [Vector2(10, -6), Vector2(-15, -3), Vector2(25, -7), Vector2(-27, -6), Vector2(0, 1), Vector2(-20, -14), Vector2(17, 2)]
		var shown := int(dmg * dents.size() * 1.2)
		for k in mini(shown, dents.size()):
			var p: Vector2 = dents[k]
			ci.draw_arc(p, 2.3, PI * 0.1, PI * 0.9, 6, Color(0, 0, 0, 0.45), 1.2)
			ci.draw_arc(p + Vector2(0, -0.8), 2.3, PI * 1.1, PI * 1.9, 6, Color(1, 1, 1, 0.12), 0.8)
			ci.draw_line(p + Vector2(-3, -1), p + Vector2(3, 0.5), P.STEEL.darkened(0.1), 0.6)
		# caixas de roda e para-barro
		for sx: float in [-1.0, 1.0]:
			var arch := PackedVector2Array()
			for i in 13:
				arch.append(Vector2(sx * ax, rest) + Vector2.from_angle(PI + PI * i / 12.0) * (r + 1.5))
			ci.draw_colored_polygon(arch, Color("0f0d0b"))
			ci.draw_rect(Rect2(sx * ax - r - 2.5, 3, 1.5, 6), Color("111"))
		# para-choques, grade, faróis e lanternas
		if has.call("parachoque_t"):
			_quad(ci, PackedVector2Array([Vector2(-half - 1.5, 1.5), Vector2(-half + 6, 1.5), Vector2(-half + 6, 4.5), Vector2(-half - 1.5, 4.5)]), P.CHROME.darkened(0.15), P.STEEL.darkened(0.4))
		if has.call("parachoque_d"):
			_quad(ci, PackedVector2Array([Vector2(half - 6, 1.5), Vector2(half + 1.5, 1.5), Vector2(half + 1.5, 4.5), Vector2(half - 6, 4.5)]), P.CHROME.darkened(0.15), P.STEEL.darkened(0.4))
		ci.draw_rect(Rect2(half - 2, -6, 2, 6), Color("141618"))
		for k in 3:
			ci.draw_line(Vector2(half - 2, -5 + k * 2), Vector2(half, -5 + k * 2), P.STEEL.darkened(0.3), 0.6)
		var lamp := Color("2a2a20") if burnt else Color(1.0, 0.95, 0.78)
		ci.draw_circle(Vector2(half - 1.5, -4.2), 2.2, P.CHROME.darkened(0.2))
		ci.draw_circle(Vector2(half - 1.5, -4.2), 1.6, lamp)
		if not burnt:
			ci.draw_circle(Vector2(half - 1.0, -4.2), 4.0, Color(1.0, 0.9, 0.6, 0.18))
		var tail := Color(1.0, 0.12, 0.08) if d.get("braking", false) else Color(0.75, 0.08, 0.06)
		if burnt:
			tail = Color("2a1210")
		ci.draw_rect(Rect2(-half - 0.5, -9.5, 2.5, 4), tail)
		if not burnt:
			ci.draw_circle(Vector2(-half, -7.5), 3.5 if d.get("braking", false) else 2.5, Color(1.0, 0.1, 0.05, 0.22))
	# sangue grudado na lataria
	for b: Array in d.get("blood", []):
		var bp: Vector2 = b[0]
		var br: float = b[1]
		ci.draw_circle(bp, br, Color(P.BLOOD, 0.9))
		ci.draw_circle(bp + Vector2(br * 0.6, -br * 0.3), br * 0.55, Color(P.BLOOD.lightened(0.15), 0.8))
		ci.draw_line(bp, bp + Vector2(0, br * 2.2), Color(P.BLOOD, 0.75), 0.8)
	# ---- peças por cima da carroceria
	for part in car_parts(levels):
		if lost.has(part["id"]):
			continue
		var l: int = part["level"]
		match part["id"]:
			"tanque":
				if l >= 1:  # galão no porta-malas
					_jerrycan(ci, Vector2(-half + 1, -18 + float(g["boost"])), P.MOSS)
				if l >= 2:  # bagageiro de teto com galões extras
					ci.draw_line(ro + Vector2(-21, -22.5), ro + Vector2(4, -22.5), P.STEEL, 1.2)
					for k in 3:
						ci.draw_line(ro + Vector2(-19 + k * 10, -21), ro + Vector2(-19 + k * 10, -22.5), P.STEEL, 1.0)
					for i in l - 1:
						_jerrycan(ci, ro + Vector2(-19 + i * 7.5, -29.5), P.DANGER.darkened(0.35) if i % 2 == 0 else P.MOSS)
			"motor":
				if l >= 1:  # tomada de ar no capô
					var sw := 5.0 + l * 2.0
					var top := -10.0 - 1.5 - l * 0.7
					_quad(ci, PackedVector2Array([ho + Vector2(18 + sw * 0.3, top), ho + Vector2(18 + sw, top), ho + Vector2(18 + sw + 1.5, -9), ho + Vector2(18, -10)]),
						P.SLATE_LIGHT.lightened(0.1), P.SLATE_DARK)
					ci.draw_rect(Rect2(ho + Vector2(18 + sw - 1.5, top + 0.5), Vector2(1.5, 1.5)), Color("050505"))
				if l >= 2:  # escapamentos laterais
					for k in 2:
						ci.draw_line(ho + Vector2(14 + k * 3, -3), ho + Vector2(13 + k * 3, -14 - l), P.CHROME.darkened(0.25), 1.6)
						ci.draw_circle(ho + Vector2(13 + k * 3, -14 - l), 1.0, Color("0b0b0b"))
				if l >= 3:  # compressor cromado
					ci.draw_rect(Rect2(ho + Vector2(19, -16 - l * 0.4), Vector2(7, 3)), P.CHROME)
					ci.draw_line(ho + Vector2(19, -14.5 - l * 0.4), ho + Vector2(26, -14.5 - l * 0.4), P.STEEL.darkened(0.3), 0.6)
				ci.draw_line(Vector2(-half + 4, 4.5), Vector2(-half - 3 - l, 4.5), P.CHROME.darkened(0.3 - l * 0.05), 1.5 + l * 0.3)
			"grade":
				if not has.call("parachoque_d") and l <= 1:
					pass
				var gh := 9.0 + l * 2.5
				var fx := half + 1.0
				# santantônio tubular
				ci.draw_polyline(PackedVector2Array([Vector2(fx - 1, 4), Vector2(fx + 3 + l, 2), Vector2(fx + 3 + l, 4 - gh), Vector2(fx - 1, 2 - gh)]), P.STEEL.lightened(0.15), 2.0)
				for i in l + 1:
					var y := 3.0 - gh * (i + 1) / (l + 1.5)
					ci.draw_line(Vector2(fx - 1, y), Vector2(fx + 3 + l, y + 0.5), P.STEEL, 1.2)
				if l >= 2:  # chapa soldada com rebites
					_quad(ci, PackedVector2Array([Vector2(fx, 1 - gh * 0.8), Vector2(fx + 2.5 + l, -gh * 0.75), Vector2(fx + 2.5 + l, 2), Vector2(fx, 3)]), P.SLATE_LIGHT, P.SLATE_DARK)
					for k in 3:
						ci.draw_circle(Vector2(fx + 1.5, 1 - k * gh * 0.25), 0.5, P.CHROME)
				if l >= 3:  # espetos
					for i in l - 1:
						var y := 2.0 - i * gh * 0.35
						ci.draw_colored_polygon(PackedVector2Array([Vector2(fx + 3 + l, y - 1.5), Vector2(fx + 9 + l, y), Vector2(fx + 3 + l, y + 1.5)]), P.CHROME)
				if l >= 4:  # lâmina de arado
					ci.draw_colored_polygon(PackedVector2Array([Vector2(fx + 2, 5), Vector2(fx + 12, 9), Vector2(fx + 3, 9)]), P.STEEL.darkened(0.2))
			"arma":
				var m := gun_muzzle(l, kind)
				ci.draw_rect(Rect2(go + Vector2(-8, -22.5), Vector2(14, 1.5)), P.STEEL.darkened(0.3))  # trilho
				_quad(ci, PackedVector2Array([go + Vector2(-5, -28), go + Vector2(5, -28), go + Vector2(6, -22.5), go + Vector2(-6, -22.5)]), P.SLATE_LIGHT.lightened(0.15), P.SLATE_DARK)
				ci.draw_rect(Rect2(go + Vector2(-2, -30), Vector2(9, 4.5)), P.SLATE_LIGHT)
				ci.draw_line(Vector2(go.x + 7, m.y), m, P.STEEL.lightened(0.1), 2.0 + l * 0.25)
				ci.draw_line(Vector2(go.x + 7, m.y), Vector2(go.x + 7 + (m.x - go.x - 7) * 0.5, m.y), P.SLATE_DARK, 3.0 + l * 0.3)  # camisa do cano
				for k in 2:
					ci.draw_circle(Vector2(go.x + 9 + k * 2.5, m.y), 0.5, Color("080808"))
				if l >= 2:  # caixa de munição com fita
					ci.draw_rect(Rect2(go + Vector2(-10, -27), Vector2(4, 4)), P.MOSS)
					ci.draw_polyline(PackedVector2Array([go + Vector2(-6, -25), go + Vector2(-3, -23.5), go + Vector2(0, -26)]), P.SPORE_AMBER.darkened(0.3), 1.0)
				if d.get("firing", false):
					ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -2.5), m + Vector2(7, 0), m + Vector2(0, 2.5), m + Vector2(2, 0)]), Color(1, 0.85, 0.4))
	if not d.get("skip_wheels", false):
		draw_wheels(ci, kind, w, r, ang, pneus)


## Rodas de cada veículo: o 6x6 tem um terceiro eixo atrás (só no desenho, ele
## acompanha a roda traseira); o trator tem esteiras em volta das rodas.
static func draw_wheels(ci: CanvasItem, kind: StringName, w: Array, r: float, ang: float, pneus: int) -> void:
	if kind == &"trator":
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var dir := (b - a).normalized()
		var n := Vector2(-dir.y, dir.x)
		var rr := r + 2.5
		var loop := PackedVector2Array()
		for i in 13:
			loop.append(b + Vector2.from_angle(dir.angle() - PI * 0.5 + PI * i / 12.0) * rr)
		for i in 13:
			loop.append(a + Vector2.from_angle(dir.angle() + PI * 0.5 + PI * i / 12.0) * rr)
		ci.draw_colored_polygon(loop, Color("17191b"))
		loop.append(loop[0])
		ci.draw_polyline(loop, Color("2c3034"), 1.6)
		# garras da esteira andando
		var per := a.distance_to(b)
		var step := 5.0
		var off := fposmod(ang * r, step)
		var t := off
		while t < per:
			var p := a + dir * t
			ci.draw_line(p - n * rr, p - n * (rr - 1.8), Color("454a50"), 1.4)
			ci.draw_line(p + n * rr, p + n * (rr - 1.8), Color("454a50"), 1.4)
			t += step
		draw_wheel(ci, a, r, ang, pneus)
		draw_wheel(ci, b, r, ang, pneus)
		draw_wheel(ci, (a + b) * 0.5 + n * 1.5, r * 0.7, ang, 0)
		return
	if kind == &"caminhao":
		var back: Vector2 = w[0] + (w[1] - w[0]).normalized() * (r * 2.0 + 3.0)
		draw_wheel(ci, back, r, ang, pneus)
	draw_wheel(ci, w[0], r, ang, pneus)
	draw_wheel(ci, w[1], r, ang, pneus)


## Antena de vareta presa atrás do teto; `bend` em rad (+ = ponta para trás).
## Desenhada como uma curva: a base é firme e a ponta é que mais balança.
static func draw_antenna(ci: CanvasItem, bend: float, burnt: bool = false, base: Vector2 = Vector2(-20, -21)) -> void:
	var dir0 := Vector2(-6, -14).normalized()
	var pts := PackedVector2Array([base])
	var length := 15.2
	for i in range(1, 6):
		var t := i / 5.0
		pts.append(base + dir0.rotated(-bend * t * t) * length * t)
	ci.draw_polyline(pts, P.STEEL.darkened(0.2), 1.0)
	ci.draw_circle(pts[pts.size() - 1], 0.9, P.DANGER if not burnt else P.SLATE_DARK)


static func _jerrycan(ci: CanvasItem, pos: Vector2, col: Color) -> void:
	_quad(ci, PackedVector2Array([pos, pos + Vector2(7, 0), pos + Vector2(7, 7), pos + Vector2(0, 7)]), col.lightened(0.12), col.darkened(0.3))
	ci.draw_line(pos + Vector2(1, 1), pos + Vector2(6, 6), col.darkened(0.4), 0.6)
	ci.draw_line(pos + Vector2(6, 1), pos + Vector2(1, 6), col.darkened(0.4), 0.6)
	ci.draw_rect(Rect2(pos + Vector2(1, -1.5), Vector2(3, 1.5)), P.STEEL)


## Carroceria dos veículos achados na estrada (o hatch tem a sua em draw_car).
static func _draw_other_body(ci: CanvasItem, kind: StringName, d: Dictionary, half: float, ax: float, r: float, rest: float,
		w: Array, burnt: bool, dmg: float, has: Callable) -> void:
	var paint: Color = {&"picape": Color("56603e"), &"trator": Color("b0482c"), &"caminhao": Color("4b5334")}.get(kind, P.OCHRE)
	if burnt:
		paint = Color("2b2420")
	var light := paint.lightened(0.18)
	var shade := paint.darkened(0.35)
	var glass_top := Color("05070a") if burnt else Color("3e5a6a")
	var glass_low := Color("05070a") if burnt else Color("121b22")
	var lamp := Color("2a2a20") if burnt else Color(1.0, 0.95, 0.78)
	var tail := Color("2a1210") if burnt else (Color(1.0, 0.12, 0.08) if d.get("braking", false) else Color(0.75, 0.08, 0.06))
	var driver := func(at: Vector2) -> void:
		if burnt:
			return
		ci.draw_circle(at, 2.7, Color("0b0f13"))
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-3.5, 4.3), at + Vector2(-2.5, 2.3), at + Vector2(2.5, 2.3), at + Vector2(4, 4.3)]), Color("0b0f13"))
		ci.draw_line(at + Vector2(3.5, 3), at + Vector2(8, 3.5), Color("0b0f13"), 1.2)
	match kind:
		&"picape":
			# chassi alto, caçamba aberta atrás, cabine curta, capô comprido
			var body := PackedVector2Array([Vector2(-half, -12), Vector2(-9, -12), Vector2(-9, -11), Vector2(20, -11),
				Vector2(half - 2, -9), Vector2(half, -7), Vector2(half, 5), Vector2(half - 2, 6), Vector2(-half + 2, 6), Vector2(-half, 5)])
			ci.draw_colored_polygon(body, paint)
			_quad(ci, PackedVector2Array([Vector2(-half, 1), Vector2(half, 1), Vector2(half - 2, 6), Vector2(-half + 2, 6)]), paint, shade)
			# caçamba: borda, fundo escuro e santantônio
			ci.draw_rect(Rect2(-half + 2, -11, half - 12, 4), Color("1a1c16"))
			ci.draw_line(Vector2(-half, -12), Vector2(-9, -12), light, 1.2)
			ci.draw_line(Vector2(-10, -12), Vector2(-10, -20), P.STEEL, 1.6)
			ci.draw_line(Vector2(-10, -20), Vector2(-14, -12), P.STEEL, 1.2)
			ci.draw_line(Vector2(-half + 1, -12), Vector2(-half + 1, 4), shade, 1.0)  # tampa traseira
			# cabine
			var cab := PackedVector2Array([Vector2(-9, -11), Vector2(-6, -23), Vector2(11, -23), Vector2(20, -11)])
			ci.draw_colored_polygon(cab, paint.darkened(0.05))
			ci.draw_line(Vector2(-6, -23), Vector2(11, -23), light, 1.0)
			var gl := PackedVector2Array([Vector2(-4, -21.5), Vector2(10, -21.5), Vector2(17.5, -12), Vector2(-5.5, -12)])
			if has.call("porta"):
				ci.draw_polygon(gl, PackedColorArray([glass_top, glass_top, glass_low, glass_low]))
			else:
				ci.draw_colored_polygon(gl, Color("0a0c0e"))
			driver.call(Vector2(3, -17))
			ci.draw_line(Vector2(-1, -11), Vector2(-1, 4), paint.darkened(0.3), 1.0)
			ci.draw_line(Vector2(20, -11), Vector2(half - 3, -9), light, 1.0)
			ci.draw_line(Vector2(-half + 1, -3), Vector2(half - 1, -3), paint.darkened(0.22), 1.0)
			# para-choque de tubo
			ci.draw_rect(Rect2(half - 3, 0, 6, 4), P.STEEL.darkened(0.2))
			ci.draw_rect(Rect2(-half - 3, 0, 6, 4), P.STEEL.darkened(0.2))
		&"trator":
			# bloco do motor baixo na frente, cabine de vidro alta atrás
			var body := PackedVector2Array([Vector2(-half, -9), Vector2(half - 3, -9), Vector2(half, -6), Vector2(half, 4), Vector2(-half, 4)])
			ci.draw_colored_polygon(body, paint)
			_quad(ci, PackedVector2Array([Vector2(-half, -1), Vector2(half, -1), Vector2(half, 4), Vector2(-half, 4)]), paint, shade)
			for k in 4:
				ci.draw_line(Vector2(12 + k * 4, -7), Vector2(12 + k * 4, -2), shade, 1.0)  # grelha lateral
			var cab := PackedVector2Array([Vector2(-15, -9), Vector2(-15, -30), Vector2(8, -30), Vector2(9, -9)])
			ci.draw_colored_polygon(cab, paint.darkened(0.08))
			ci.draw_rect(Rect2(-16, -31.5, 26, 2), shade)
			var gl := PackedVector2Array([Vector2(-13, -28), Vector2(6.5, -28), Vector2(7.5, -11), Vector2(-13, -11)])
			ci.draw_polygon(gl, PackedColorArray([glass_top, glass_top, glass_low, glass_low]))
			ci.draw_line(Vector2(-3, -28), Vector2(-3, -11), paint.darkened(0.2), 1.5)
			driver.call(Vector2(1, -21))
			# escapamento vertical e farol de teto
			ci.draw_line(Vector2(16, -9), Vector2(16, -24), P.STEEL.darkened(0.3), 2.2)
			ci.draw_rect(Rect2(15, -26, 2.4, 2), Color("0b0b0b"))
			ci.draw_rect(Rect2(-6, -34, 6, 2.5), P.SPORE_AMBER.darkened(0.2) if not burnt else Color("222"))
			ci.draw_line(Vector2(-half + 1, -6), Vector2(half - 1, -6), light, 1.0)
		&"caminhao":
			# chassi comprido, baú de lona atrás, cabine quadrada na frente
			ci.draw_rect(Rect2(-half, -1, half * 2, 6), Color("22251d"))
			var box := PackedVector2Array([Vector2(-half, -1), Vector2(-half, -27), Vector2(5, -27), Vector2(5, -1)])
			var canvas := Color("2b2420") if burnt else Color("6c6a49")
			ci.draw_colored_polygon(box, canvas)
			_quad(ci, PackedVector2Array([Vector2(-half, -27), Vector2(5, -27), Vector2(5, -24), Vector2(-half, -24)]), canvas.lightened(0.15), canvas)
			for k in 5:
				var x := -half + 4.0 + k * (half + 1.0) / 5.0
				ci.draw_line(Vector2(x, -26), Vector2(x, -2), canvas.darkened(0.22), 1.0)
			ci.draw_line(Vector2(-half, -8), Vector2(5, -8), canvas.darkened(0.3), 1.0)
			# estrela vermelha e número de série no baú
			var st := Vector2(-14, -16)
			var star := PackedVector2Array()
			for i in 10:
				star.append(st + Vector2.from_angle(-PI * 0.5 + PI * i / 5.0) * (4.0 if i % 2 == 0 else 1.7))
			ci.draw_colored_polygon(star, P.DANGER.darkened(0.2) if not burnt else Color("1a1a1a"))
			var cab := PackedVector2Array([Vector2(8, -1), Vector2(8, -27), Vector2(27, -27), Vector2(31, -16), Vector2(half, -14), Vector2(half, 4), Vector2(8, 4)])
			ci.draw_colored_polygon(cab, paint)
			_quad(ci, PackedVector2Array([Vector2(8, -1), Vector2(half, -1), Vector2(half, 4), Vector2(8, 4)]), paint, shade)
			ci.draw_line(Vector2(8, -27), Vector2(27, -27), light, 1.0)
			ci.draw_line(Vector2(31, -16), Vector2(half, -14), light, 1.0)
			var gl := PackedVector2Array([Vector2(16, -25), Vector2(26, -25), Vector2(29.5, -16), Vector2(16, -16)])
			if has.call("porta"):
				ci.draw_polygon(gl, PackedColorArray([glass_top, glass_top, glass_low, glass_low]))
			else:
				ci.draw_colored_polygon(gl, Color("0a0c0e"))
			driver.call(Vector2(21, -21))
			ci.draw_line(Vector2(13, -26), Vector2(13, 3), paint.darkened(0.3), 1.0)
			for k in 3:
				ci.draw_line(Vector2(half - 1, -12 + k * 3), Vector2(half + 1, -12 + k * 3), Color("111"), 1.0)
			ci.draw_rect(Rect2(half - 3, 1, 7, 4), P.STEEL.darkened(0.3))  # para-choque de aço
	# caixas de roda escuras atrás dos pneus
	for p: Vector2 in [w[0], w[1]]:
		var arch := PackedVector2Array()
		for i in 13:
			arch.append(Vector2(p.x, rest) + Vector2.from_angle(PI + PI * i / 12.0) * (r + 1.5))
		if kind != &"trator":
			ci.draw_colored_polygon(arch, Color("0f0d0b"))
	# faróis e lanterna
	var fy := -5.0 if kind != &"caminhao" else -9.0
	ci.draw_circle(Vector2(half - 1.5, fy), 2.2, P.CHROME.darkened(0.2))
	ci.draw_circle(Vector2(half - 1.5, fy), 1.6, lamp)
	if not burnt:
		ci.draw_circle(Vector2(half - 1.0, fy), 4.0, Color(1.0, 0.9, 0.6, 0.18))
	ci.draw_rect(Rect2(-half - 0.5, -9.5 if kind != &"caminhao" else -4.0, 2.5, 4), tail)
	# amassados e ferrugem com o dano
	var dents := [Vector2(half * 0.3, -6), Vector2(-half * 0.4, -3), Vector2(half * 0.7, -5), Vector2(-half * 0.8, -6), Vector2(0, 1)]
	for k in mini(int(dmg * dents.size() * 1.2), dents.size()):
		var p: Vector2 = dents[k]
		ci.draw_arc(p, 2.3, PI * 0.1, PI * 0.9, 6, Color(0, 0, 0, 0.45), 1.2)
		ci.draw_line(p + Vector2(-3, -1), p + Vector2(3, 0.5), P.STEEL.darkened(0.1), 0.6)
	ci.draw_circle(Vector2(-half + 4, 2), 1.8, P.RUST.darkened(0.1))
