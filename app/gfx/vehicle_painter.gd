extends RefCounted
## Desenho procedural de veículos e personagens. Funções estáticas que pintam
## num CanvasItem dentro de _draw(). Coordenadas locais ao chassi, +x = frente.
## As peças da moto vêm de moto_parts(levels): a garagem e a corrida usam a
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


## Lista das peças visíveis da moto conforme os upgrades. Cada item:
## {"id": String, "level": int}. A ordem é a ordem de desenho.
static func moto_parts(levels: Dictionary) -> Array:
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


## Desenha a moto com piloto. d: wheels [traseira, dianteira], wheel_r,
## wheel_angle, levels, boosting, lost (Array de ids de peças arrancadas).
static func draw_moto(ci: CanvasItem, d: Dictionary) -> void:
	var w: Array = d.get("wheels", [Vector2(-18, 8), Vector2(18, 8)])
	var r: float = d.get("wheel_r", 8.0)
	var ang: float = d.get("wheel_angle", 0.0)
	var levels: Dictionary = d.get("levels", {})
	var lost: Array = d.get("lost", [])
	var rear: Vector2 = w[0]
	var front: Vector2 = w[1]
	var pneus := int(levels.get(&"pneus", 0))
	var paint := P.OCHRE
	# garfo dianteiro e balança traseira (suspensão visível)
	var head_tube := Vector2(13, -10)
	ci.draw_line(head_tube, front, P.STEEL, 2.0)
	ci.draw_line(Vector2(-4, 1), rear, P.STEEL.darkened(0.2), 2.2)
	for part in moto_parts(levels):
		if lost.has(part["id"]):
			continue
		var l: int = part["level"]
		match part["id"]:
			"propulsor":
				var len := 10.0 + l * 2.0
				ci.draw_rect(Rect2(-22 - len, -12, len, 5), P.STEEL.darkened(0.2))
				ci.draw_rect(Rect2(-22 - len, -12, 3, 5), P.RUST)
				ci.draw_line(Vector2(-22 - len, -11), Vector2(-22, -11), P.CHROME, 1.0)
				if d.get("boosting", false):
					var flick := 6.0 + randf() * 6.0
					ci.draw_colored_polygon(PackedVector2Array([
						Vector2(-22 - len, -12), Vector2(-22 - len - flick - 6, -9.5), Vector2(-22 - len, -7)]),
						P.SPORE_AMBER)
			"tanque":
				var tw := 12.0 + l * 1.5
				ci.draw_colored_polygon(PackedVector2Array([
					Vector2(-1, -9), Vector2(-1 + tw, -12), Vector2(1 + tw, -6), Vector2(0, -4)]), paint)
				ci.draw_line(Vector2(0, -9), Vector2(tw - 1, -11.5), P.OCHRE_LIGHT, 1.0)
				if l >= 2:  # galão extra na traseira
					ci.draw_rect(Rect2(-19, -10 - l, 6, 6 + l), P.MOSS)
					ci.draw_rect(Rect2(-18, -11 - l, 3, 1.5), P.STEEL)
			"motor":
				var s := 7.0 + l * 1.2
				ci.draw_rect(Rect2(-3, -4, s, s * 0.8), P.SLATE_LIGHT)
				for i in 2 + l:
					ci.draw_line(Vector2(-2, -3 + i * 1.6), Vector2(-3 + s - 1, -3 + i * 1.6), P.STEEL, 0.8)
				if l >= 3:
					ci.draw_rect(Rect2(-3, -4 - 2, s, 2), P.CHROME)
				# escapamento
				ci.draw_line(Vector2(-1, 3), Vector2(-20, 1), P.CHROME.darkened(0.25 - l * 0.05), 2.0)
			"transmissao":
				var sp := 2.5 + l * 0.6
				ci.draw_arc(rear, sp, 0, TAU, 10, P.STEEL, 1.2)
				ci.draw_line(rear + Vector2(0, -sp), Vector2(2, 0), P.RUBBER.lightened(0.25), 1.0)
				ci.draw_line(rear + Vector2(0, sp), Vector2(2, 3), P.RUBBER.lightened(0.25), 1.0)
			"pneus":
				pass  # desenhado nas rodas (cravos)
			"grade":
				var gh := 8.0 + l * 2.0
				var base_x := 22.0
				ci.draw_line(Vector2(base_x, -6 - gh * 0.4), Vector2(base_x + 4 + l, 4), P.STEEL, 2.0)
				for i in l + 1:
					var y := -6.0 - gh * 0.4 + i * (gh / (l + 1))
					ci.draw_line(Vector2(base_x - 1, y), Vector2(base_x + 3 + l * 0.8, y + 2), P.STEEL.lightened(0.1), 1.2)
				if l >= 3:
					ci.draw_colored_polygon(PackedVector2Array([
						Vector2(base_x + 4 + l, 4), Vector2(base_x + 9 + l, 6), Vector2(base_x + 4 + l, 6)]), P.CHROME)
			"arma":
				var gl := 8.0 + l * 2.0
				ci.draw_rect(Rect2(8, -22, 6, 4), P.SLATE_LIGHT)
				ci.draw_line(Vector2(14, -20), Vector2(14 + gl, -20), P.STEEL, 1.6 + l * 0.2)
				if l >= 2:
					ci.draw_rect(Rect2(6, -19, 4, 3), P.MOSS)  # caixa de munição
	# assento e paralama
	ci.draw_line(Vector2(-14, -9), Vector2(-1, -9), Color("221c18"), 3.0)
	ci.draw_arc(rear, r + 2.0, PI * 1.05, PI * 1.6, 6, paint.darkened(0.3), 1.6)
	ci.draw_arc(front, r + 2.0, PI * 1.3, PI * 1.9, 6, paint.darkened(0.3), 1.6)
	# guidão e farol
	ci.draw_line(head_tube, head_tube + Vector2(-3, -5), P.STEEL, 1.6)
	ci.draw_circle(head_tube + Vector2(3, 0), 2.2, P.SPORE_AMBER.lightened(0.4))
	draw_wheel(ci, rear, r, ang, pneus)
	draw_wheel(ci, front, r, ang, pneus)
	# piloto inclinado para a frente
	draw_person(ci, {
		"hip": Vector2(-7, -11), "shoulder": Vector2(2, -19), "head": Vector2(5, -23),
		"hand_a": head_tube + Vector2(-3, -5), "hand_b": head_tube + Vector2(-4, -4),
		"foot_a": Vector2(-1, -1), "foot_b": Vector2(-3, -1),
	})


static func draw_skate(ci: CanvasItem, d: Dictionary) -> void:
	var w: Array = d.get("wheels", [Vector2(-8, 4), Vector2(8, 4)])
	var r: float = d.get("wheel_r", 3.5)
	var crouch: float = d.get("crouch", 0.0)
	var push: float = d.get("push_phase", 0.0)
	var deck_y: float = (w[0].y + w[1].y) * 0.5 - r - 1.5
	ci.draw_line(Vector2(w[0].x - 4, deck_y - 1.5), Vector2(w[1].x + 4, deck_y - 1.5), P.OCHRE, 2.2)
	ci.draw_line(Vector2(w[0].x - 4, deck_y - 1.5), Vector2(w[0].x - 6, deck_y - 3.5), P.OCHRE, 2.0)
	ci.draw_line(Vector2(w[1].x + 4, deck_y - 1.5), Vector2(w[1].x + 6, deck_y - 3.5), P.OCHRE, 2.0)
	for p: Vector2 in w:
		ci.draw_circle(p, r, P.BONE)
		ci.draw_circle(p, 1.0, P.STEEL)
	var hip := Vector2(-1, deck_y - 13 + crouch * 4)
	var kick := Vector2(-6 + sin(push * TAU) * 6, deck_y - 2 + maxf(0, cos(push * TAU)) * 3) if push > 0 else Vector2(-5, deck_y - 2.5)
	draw_person(ci, {
		"hip": hip, "shoulder": hip + Vector2(2, -9 + crouch * 2), "foot_a": Vector2(5, deck_y - 2.5),
		"foot_b": kick, "hand_a": hip + Vector2(9, -4), "hand_b": hip + Vector2(-7, -3),
	})


static func draw_patinete(ci: CanvasItem, d: Dictionary) -> void:
	var w: Array = d.get("wheels", [Vector2(-10, 5), Vector2(10, 5)])
	var r: float = d.get("wheel_r", 4.0)
	var ang: float = d.get("wheel_angle", 0.0)
	var push: float = d.get("push_phase", 0.0)
	var deck_y: float = (w[0].y + w[1].y) * 0.5 - 1.5
	ci.draw_line(Vector2(w[0].x - 1, deck_y), Vector2(w[1].x - 3, deck_y), P.SLATE_LIGHT, 2.4)
	var stem_top := Vector2(w[1].x - 1, deck_y - 22)
	ci.draw_line(w[1], stem_top, P.STEEL, 1.8)
	ci.draw_line(stem_top + Vector2(-3, 0), stem_top + Vector2(3, 0), P.RUBBER, 2.0)
	draw_wheel(ci, w[0], r, ang)
	draw_wheel(ci, w[1], r, ang)
	var hip := Vector2(-2, deck_y - 12)
	var kick := Vector2(-8 + sin(push * TAU) * 7, deck_y + maxf(0, cos(push * TAU)) * 4) if push > 0 else Vector2(-6, deck_y - 1)
	draw_person(ci, {
		"hip": hip, "shoulder": hip + Vector2(4, -9), "foot_a": Vector2(1, deck_y - 1),
		"foot_b": kick, "hand_a": stem_top + Vector2(-1, 0), "hand_b": stem_top + Vector2(-2, 1),
	})


static func draw_bicicleta(ci: CanvasItem, d: Dictionary) -> void:
	var w: Array = d.get("wheels", [Vector2(-15, 7), Vector2(15, 7)])
	var r: float = d.get("wheel_r", 7.0)
	var ang: float = d.get("wheel_angle", 0.0)
	var crank: float = d.get("crank", 0.0)
	var bb := Vector2(-1, 4)  # movimento central
	var seat := Vector2(-6, -9)
	var head := Vector2(11, -8)
	draw_wheel(ci, w[0], r, ang)
	draw_wheel(ci, w[1], r, ang)
	ci.draw_line(w[0], bb, P.OCHRE, 1.6)
	ci.draw_line(w[0], seat, P.OCHRE, 1.4)
	ci.draw_line(seat, bb, P.OCHRE, 1.8)
	ci.draw_line(seat + Vector2(1, 1), head, P.OCHRE, 1.8)
	ci.draw_line(bb, head, P.OCHRE, 1.8)
	ci.draw_line(head, w[1], P.STEEL, 1.6)
	ci.draw_line(head, head + Vector2(-2, -4), P.STEEL, 1.4)
	ci.draw_line(seat + Vector2(-3, -1), seat + Vector2(3, -1), Color("221c18"), 2.0)
	var pa := bb + Vector2.from_angle(crank) * 4.0
	var pb := bb - Vector2.from_angle(crank) * 4.0
	ci.draw_line(pa, pb, P.STEEL, 1.2)
	draw_person(ci, {
		"hip": seat + Vector2(0, -2), "shoulder": seat + Vector2(9, -11), "head": seat + Vector2(12, -15),
		"hand_a": head + Vector2(-2, -4), "hand_b": head + Vector2(-3, -3), "foot_a": pa, "foot_b": pb,
	})


static func draw_vehicle(ci: CanvasItem, kind: StringName, d: Dictionary) -> void:
	match kind:
		&"skate":
			draw_skate(ci, d)
		&"patinete":
			draw_patinete(ci, d)
		&"bicicleta":
			draw_bicicleta(ci, d)
		_:
			draw_moto(ci, d)
