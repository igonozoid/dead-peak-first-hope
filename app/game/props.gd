extends Node2D
## Obstáculos leves que o carro atravessa ou derruba, cada um com material,
## som e partículas próprios (lógica cinemática, um só nó desenha todos):
## - madeira: caixa de sucata — estala e solta farpas e tábuas
## - barril: metal — clang, sai rolando amassado
## - pneu: borracha — baque, quica alto
## - vidro: vidraça de ponto de ônibus — estilhaça em cacos
## - cerca: tábuas — estalo, tábuas voam

signal hit(item: Dictionary, strength: float)

const TerrainGen := preload("res://game/terrain_gen.gd")
const Fx := preload("res://gfx/fx.gd")
const P := preload("res://gfx/palette.gd")

const KINDS := {
	"madeira": {"w": 14.0, "h": 13.0, "breaks": true, "slow": 0.05, "dmg": 0.0},
	"barril": {"w": 10.0, "h": 15.0, "breaks": false, "slow": 0.07, "dmg": 3.0, "bounce": 0.25},
	"pneu": {"w": 14.0, "h": 14.0, "breaks": false, "slow": 0.03, "dmg": 0.0, "bounce": 0.65},
	"vidro": {"w": 18.0, "h": 24.0, "breaks": true, "slow": 0.02, "dmg": 1.5},
	"cerca": {"w": 26.0, "h": 15.0, "breaks": true, "slow": 0.04, "dmg": 0.0},
}
const MIN_SPEED := 30.0
const LOOSE_LIFE := 7.0

var terrain_points := PackedVector2Array()
## [{"x", "y", "mat", "broken", "loose", "pos", "vel", "rot", "spin", "t", "dent"}]
var items: Array = []
## pedaços soltos: [pos, vel, rot, spin, size, color, vida]
var chunks: Array = []


func add(mat: String, x: float) -> Dictionary:
	var it := {"x": x, "y": TerrainGen.height_at(terrain_points, x), "mat": mat, "broken": false, "loose": false,
		"pos": Vector2.ZERO, "vel": Vector2.ZERO, "rot": 0.0, "spin": 0.0, "t": 0.0, "dent": 0.0}
	items.append(it)
	return it


func of_material(mat: String) -> Array:
	return items.filter(func(it: Dictionary) -> bool: return it["mat"] == mat)


## Colisão com o carro (centro global, velocidade). Devolve quantos itens atingiu.
func resolve(car: RigidBody2D) -> int:
	var speed := car.linear_velocity.length()
	if speed < MIN_SPEED:
		return 0
	var n := 0
	for it: Dictionary in items:
		if it["broken"] or it["loose"]:
			continue
		var k: Dictionary = KINDS[it["mat"]]
		var c := Vector2(it["x"], float(it["y"]) - float(k["h"]) * 0.5)
		if c.distance_to(car.global_position) > 14.0 + float(k["w"]) * 0.45 + float(k["h"]) * 0.2:
			continue
		n += 1
		var strength := clampf(speed / 260.0, 0.15, 1.0)
		car.linear_velocity *= 1.0 - float(k["slow"])
		_on_hit(it, car.linear_velocity, strength, c)
		hit.emit(it, strength)
	return n


func _on_hit(it: Dictionary, car_vel: Vector2, strength: float, c: Vector2) -> void:
	var k: Dictionary = KINDS[it["mat"]]
	var dir := car_vel.normalized()
	match it["mat"]:
		"madeira":
			it["broken"] = true
			Fx.burst(self, c, {"amount": 22, "speed": 220.0, "spread": 60.0, "gravity": 500.0, "life": 0.8,
				"size": 1.2, "color": P.OCHRE_LIGHT, "color2": P.OCHRE.darkened(0.3), "dir": dir + Vector2.UP * 0.6, "spin": 8.0})
			for i in 3:
				_chunk(c, car_vel * 0.7, Vector2(9, 2), P.OCHRE.lightened(0.05 * i))
			Fx.dust(self, c, strength * 0.6)
		"cerca":
			it["broken"] = true
			for i in 4:
				_chunk(c + Vector2(i * 5 - 10, 0), car_vel * 0.6, Vector2(2.5, 14), Color("6b5236").darkened(0.08 * i))
			Fx.burst(self, c, {"amount": 12, "speed": 160.0, "spread": 70.0, "life": 0.6, "size": 1.0,
				"color": Color("8a6a46"), "dir": dir + Vector2.UP * 0.5})
		"vidro":
			it["broken"] = true
			Fx.burst(self, c, {"amount": 46, "speed": 260.0, "spread": 70.0, "gravity": 560.0, "life": 0.9,
				"size": 1.1, "color": Color("d6f3ff"), "color2": Color("6fb6d6"), "dir": dir + Vector2.UP * 0.3, "spin": 12.0})
			for i in 4:
				_chunk(c + Vector2(0, -6 + i * 3), car_vel * 0.8, Vector2(4, 3), Color(0.75, 0.9, 1.0, 0.8))
		"barril", "pneu":
			it["loose"] = true
			it["pos"] = c
			var up := 140.0 + 160.0 * strength if it["mat"] == "pneu" else 80.0 + 60.0 * strength
			it["vel"] = Vector2(car_vel.x * 1.15, minf(car_vel.y, 0.0) - up)
			it["spin"] = car_vel.x / 7.0
			it["dent"] = strength
			if it["mat"] == "barril":
				Fx.sparks(self, c, -dir + Vector2.UP, strength)


func _chunk(at: Vector2, vel: Vector2, sz: Vector2, col: Color) -> void:
	chunks.append([at, vel + Vector2(randf_range(-60, 60), randf_range(-180, -80)), randf() * TAU,
		randf_range(-14.0, 14.0), sz, col, LOOSE_LIFE])
	if chunks.size() > 60:
		chunks.pop_front()


func _ground(x: float) -> float:
	return TerrainGen.height_at(terrain_points, x)


func _physics_process(delta: float) -> void:
	for it: Dictionary in items:
		if not it["loose"] or it["t"] > LOOSE_LIFE:
			continue
		it["t"] += delta
		var k: Dictionary = KINDS[it["mat"]]
		var r: float = k["h"] * 0.5
		it["vel"].y += 700.0 * delta
		it["pos"] += it["vel"] * delta
		it["rot"] += it["spin"] * delta
		var g := _ground(it["pos"].x) - r
		if it["pos"].y > g:
			it["pos"].y = g
			if it["vel"].y > 60.0:
				it["vel"].y = -it["vel"].y * float(k["bounce"])
			else:
				it["vel"].y = 0.0
			it["vel"].x *= 0.94 if it["mat"] == "pneu" else 0.97
			it["spin"] = it["vel"].x / r
	for ch: Array in chunks:
		ch[6] -= delta
		ch[1].y += 650.0 * delta
		ch[0] += ch[1] * delta
		ch[2] += ch[3] * delta
		var g := _ground(ch[0].x) - 1.0
		if ch[0].y > g:
			ch[0].y = g
			ch[1] *= Vector2(0.6, -0.25)
			ch[3] *= 0.5
	chunks = chunks.filter(func(ch: Array) -> bool: return ch[6] > 0.0)
	queue_redraw()


func _draw() -> void:
	var vis := get_viewport_rect()
	var cam_x := -get_viewport().get_canvas_transform().origin.x
	for it: Dictionary in items:
		var x: float = it["pos"].x if it["loose"] else it["x"]
		if x < cam_x - 80.0 or x > cam_x + vis.size.x + 80.0:
			continue
		if it["loose"]:
			if it["t"] > LOOSE_LIFE:
				continue
			draw_set_transform(it["pos"], it["rot"])
			if it["mat"] == "pneu":
				_tire(Vector2.ZERO, 7.0)
			else:
				_barrel(Vector2(0, 7.5), it["dent"])
			draw_set_transform(Vector2.ZERO)
			continue
		var base := Vector2(it["x"], it["y"])
		var tilt: float = 0.0
		draw_set_transform(base, tilt)
		match it["mat"]:
			"madeira":
				if it["broken"]:
					draw_line(Vector2(-8, -1), Vector2(-2, -2), P.OCHRE.darkened(0.4), 2.0)
					draw_line(Vector2(3, -1), Vector2(9, 0), P.OCHRE.darkened(0.4), 2.0)
				else:
					_crate()
			"barril":
				_barrel(Vector2.ZERO, 0.0)
			"pneu":
				_tire(Vector2(0, -7), 7.0)
			"vidro":
				_glass(it["broken"])
			"cerca":
				_fence(it["broken"])
		draw_set_transform(Vector2.ZERO)
	for ch: Array in chunks:
		var col: Color = ch[5]
		col.a *= clampf(ch[6], 0.0, 1.0)
		draw_set_transform(ch[0], ch[2])
		draw_rect(Rect2(-ch[4] * 0.5, ch[4]), col)
	draw_set_transform(Vector2.ZERO)


func _crate() -> void:
	draw_rect(Rect2(-7, -13, 14, 13), P.OCHRE.darkened(0.2))
	draw_rect(Rect2(-7, -13, 14, 2), P.OCHRE_LIGHT)
	draw_rect(Rect2(-7, -2, 14, 2), P.OCHRE.darkened(0.45))
	draw_line(Vector2(-6, -11), Vector2(6, -2), P.OCHRE_LIGHT, 1.0)
	draw_line(Vector2(6, -11), Vector2(-6, -2), P.OCHRE_LIGHT, 1.0)
	draw_rect(Rect2(-7, -13, 14, 13), Color(0, 0, 0, 0.6), false, 1.0)
	# marca de sucata (engrenagem estampada)
	draw_circle(Vector2(0, -7), 2.0, P.SPORE_AMBER.darkened(0.3))


func _barrel(base: Vector2, dent: float) -> void:
	var w := 10.0 - dent * 1.5
	var r := Rect2(base + Vector2(-w * 0.5, -15), Vector2(w, 15))
	draw_rect(r, P.RUST.lightened(0.1))
	draw_rect(Rect2(r.position, Vector2(2.5, 15)), P.RUST.lightened(0.3))
	draw_rect(Rect2(r.position + Vector2(w - 2.5, 0), Vector2(2.5, 15)), P.RUST.darkened(0.35))
	for yy in [3.0, 11.0]:
		draw_line(r.position + Vector2(0, yy), r.position + Vector2(w, yy), P.OCHRE, 1.0)
	draw_rect(Rect2(r.position + Vector2(1.5, 5), Vector2(w - 3, 4)), Color(P.SPORE_AMBER, 0.7))  # faixa de perigo
	draw_circle(r.position + Vector2(w * 0.5, 7), 1.2, Color.BLACK)


func _tire(c: Vector2, r: float) -> void:
	draw_circle(c, r, P.RUBBER)
	draw_arc(c, r - 1.2, 0, TAU, 14, Color("2b2d33"), 1.4)
	draw_circle(c, r * 0.45, Color("0b0c0e"))
	for i in 8:
		var a := i * TAU / 8.0
		draw_line(c + Vector2.from_angle(a) * (r - 0.5), c + Vector2.from_angle(a) * (r - 2.2), Color("33363d"), 1.0)


func _glass(broken: bool) -> void:
	# ponto de ônibus soviético: armação de metal + vidraça
	draw_rect(Rect2(-9, -24, 18, 2), P.STEEL.darkened(0.3))
	draw_line(Vector2(-9, -24), Vector2(-9, 0), P.STEEL.darkened(0.2), 1.5)
	draw_line(Vector2(9, -24), Vector2(9, 0), P.STEEL.darkened(0.2), 1.5)
	if broken:
		draw_colored_polygon(PackedVector2Array([Vector2(-8, -22), Vector2(-3, -22), Vector2(-8, -15)]), Color(0.7, 0.9, 1.0, 0.35))
		draw_colored_polygon(PackedVector2Array([Vector2(8, -6), Vector2(8, 0), Vector2(3, 0)]), Color(0.7, 0.9, 1.0, 0.35))
		return
	draw_rect(Rect2(-8, -22, 16, 21), Color(0.55, 0.78, 0.9, 0.38))
	draw_line(Vector2(-6, -19), Vector2(-1, -11), Color(1, 1, 1, 0.5), 1.0)
	draw_line(Vector2(2, -20), Vector2(6, -14), Color(1, 1, 1, 0.3), 1.0)
	draw_rect(Rect2(-6, -9, 6, 4), Color(0.75, 0.15, 0.1, 0.6))  # cartaz soviético rasgado


func _fence(broken: bool) -> void:
	var col := Color("6b5236")
	if broken:
		draw_line(Vector2(-13, 0), Vector2(-13, -6), col, 2.5)
		draw_line(Vector2(13, 0), Vector2(13, -4), col, 2.5)
		return
	for i in 6:
		var x := -12.5 + i * 5.0
		var top := -15.0 + (1.5 if i % 2 == 0 else 0.0)
		draw_rect(Rect2(x - 1.2, top, 2.4, -top), col.darkened(0.08 * (i % 3)))
	draw_line(Vector2(-13, -11), Vector2(13, -11), col.darkened(0.3), 1.6)
	draw_line(Vector2(-13, -4), Vector2(13, -4), col.darkened(0.3), 1.6)
