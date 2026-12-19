extends Node2D
## Infectado: anda sobre o terreno em direção ao jogador. Lógica cinemática
## (sem corpo físico) para centenas poderem existir; a fase resolve colisões.
## Tipos: comum, gordo (lento, pesado, mais sangue), corredor (rápido, vem de
## longe) e rastejante. Roupas e pele variam por semente.
## Atropelado com gore ligado: desmembra em cabeça, tronco, braços e pernas que
## quicam e deixam manchas (sinal `splattered`). Gore desligado: o corpo cai
## inteiro, acinzentado, com poeira.

signal splattered(at: Vector2, radius: float)

const Painter := preload("res://gfx/vehicle_painter.gd")
const P := preload("res://gfx/palette.gd")
const TerrainGen := preload("res://game/terrain_gen.gd")
const Fx := preload("res://gfx/fx.gd")

enum State { IDLE, WALK, DEAD }

const TYPES := ["comum", "gordo", "corredor", "rastejante"]
const TYPE_WEIGHTS := [0.55, 0.15, 0.18, 0.12]
const TOPS := ["4b4237", "5a2e2e", "2e3f5a", "5d5a3a", "6b6b6b", "3a4a3a", "7a4f2a", "8a8273", "2a2a30"]
const LEGS := ["38332c", "2b3445", "3d3d3d", "4a3b2b", "2f3b2f"]
const SKINS := ["7d8b6a", "8a8f76", "6e7d64", "9a9a84", "75806a"]
const RADIUS := 7.0
const BLOOD_RED := Color("7a0d0b")

var terrain_points := PackedVector2Array()
var state := State.IDLE
var type := "comum"
var speed := 26.0
var aggro := 260.0
var target: Node2D
var anim := 0.0
var gore := true
var skin := Color("7d8b6a")
var top := Color("4b4237")
var legs := Color("38332c")
var girth := 4.0
var head_r := 3.0
## pedaços do corpo depois de atropelado: [pos, vel, rot, spin, tipo, quicadas]
var pieces: Array = []
var _fade := 1.0
var _dead_time := 0.0
var _limp := 0.0


## `uniform` 0..1: chance de ser um soldado soviético (farda verde-oliva),
## nos trechos perto do bunker.
func setup(points: PackedVector2Array, x: float, rng: RandomNumberGenerator, uniform: float = 0.0) -> void:
	terrain_points = points
	anim = rng.randf() * TAU
	_limp = rng.randf_range(0.0, 0.6)
	var roll := rng.randf()
	var acc := 0.0
	for i in TYPES.size():
		acc += TYPE_WEIGHTS[i]
		if roll <= acc:
			type = TYPES[i]
			break
	skin = Color(SKINS[rng.randi() % SKINS.size()])
	top = Color(TOPS[rng.randi() % TOPS.size()])
	legs = Color(LEGS[rng.randi() % LEGS.size()])
	if rng.randf() < uniform:
		top = Color("4a5232").lerp(Color("3c4029"), rng.randf())
		legs = Color("3a3f28")
	match type:
		"gordo":
			speed = rng.randf_range(12.0, 20.0)
			girth = 7.0
			head_r = 3.4
		"corredor":
			speed = rng.randf_range(55.0, 75.0)
			aggro = 340.0
			girth = 3.2
			head_r = 2.8
		"rastejante":
			speed = rng.randf_range(9.0, 15.0)
			aggro = 200.0
		_:
			speed = rng.randf_range(18.0, 34.0)
			girth = rng.randf_range(3.6, 4.6)
	position = Vector2(x, TerrainGen.height_at(points, x))


func is_alive() -> bool:
	return state != State.DEAD


## Peso relativo no atropelamento (gordo segura mais o carro).
func heft() -> float:
	return 1.7 if type == "gordo" else (0.6 if type == "rastejante" else 1.0)


func body_center() -> Vector2:
	return global_position + (Vector2(0, -4) if type == "rastejante" else Vector2(0, -11))


func kill(impact: Vector2) -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	var dir := impact.normalized() if impact.length() > 1.0 else Vector2.RIGHT
	var strength := clampf(impact.length() / 260.0, 0.2, 1.2) * heft()
	var c := body_center()
	if gore:
		var parts := ["tronco", "cabeca", "braco", "braco", "perna", "perna"]
		for i in parts.size():
			var off := Vector2(randf_range(-3, 3), -16.0 + i * 2.5) if parts[i] != "cabeca" else Vector2(1, -21)
			var vel := impact * randf_range(0.5, 1.2) + Vector2(randf_range(-70, 70), randf_range(-260, -80))
			if parts[i] == "cabeca":
				vel += Vector2(0, -120)
			pieces.append([off, vel, randf() * TAU, randf_range(-16.0, 16.0), parts[i], 0])
		Fx.blood_spray(get_parent(), c, dir + Vector2.UP * 0.5, minf(strength, 1.0), true)
		splattered.emit(c + Vector2(dir.x * 10.0, 11.0), 5.0 + 4.0 * strength)
	else:
		pieces.append([Vector2(0, -10), impact * 0.5 + Vector2(0, -140), 0.0, signf(impact.x + 0.01) * 7.0, "corpo", 0])
		Fx.blood_spray(get_parent(), c, dir + Vector2.UP * 0.5, minf(strength, 1.0), false)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		_dead_time += delta
		if _dead_time > 3.5:
			_fade = maxf(_fade - delta * 0.6, 0.0)
		for pc: Array in pieces:
			pc[1].y += 650.0 * delta
			pc[0] += pc[1] * delta
			pc[2] += pc[3] * delta
			var ground := TerrainGen.height_at(terrain_points, global_position.x + pc[0].x) - global_position.y - 1.0
			if pc[0].y > ground:
				pc[0].y = ground
				if pc[1].y > 120.0 and pc[5] < 2:
					pc[5] += 1
					if gore:
						splattered.emit(global_position + pc[0], 2.5 + randf() * 2.5)
					pc[1].y = -pc[1].y * 0.35
				else:
					pc[1].y = 0.0
				pc[1].x *= 0.55
				pc[3] *= 0.5
		if _fade <= 0.0:
			queue_free()
		if _on_screen():
			queue_redraw()
		return
	if target != null and is_instance_valid(target):
		var dx := target.global_position.x - global_position.x
		if absf(dx) < aggro:
			if state != State.WALK and _on_screen():
				_groan()
			state = State.WALK
			position.x += signf(dx) * speed * delta
	var rate := 6.0
	if type == "corredor":
		rate = 14.0
	elif type == "gordo":
		rate = 4.0
	anim += delta * (rate if state == State.WALK else 1.6)
	if state == State.WALK and randf() < delta * 0.25 and _on_screen():
		_groan()
	position.y = TerrainGen.height_at(terrain_points, position.x)
	if _on_screen():
		queue_redraw()


func _groan() -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("play_voice"):
		var pitch := 0.8 if type == "gordo" else (1.2 if type == "corredor" else 1.0)
		sfx.play_voice("gemido", randf_range(-12.0, -6.0), pitch)


## Só redesenha quem está perto da tela (no celular, desenhar os 40 infectados
## a cada quadro custava mais que todo o resto do jogo).
func _on_screen() -> bool:
	var vp := get_viewport()
	if vp == null:
		return true
	var left := -vp.get_canvas_transform().origin.x
	var x := global_position.x
	return x > left - 120.0 and x < left + vp.get_visible_rect().size.x + 120.0


func _draw() -> void:
	if state == State.DEAD:
		_draw_pieces()
		return
	var f := -1.0 if target != null and is_instance_valid(target) and target.global_position.x < global_position.x else 1.0
	var s := sin(anim)
	var c := cos(anim)
	var walking := state == State.WALK
	# sombra
	draw_colored_polygon(PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(5, 1.5), Vector2(-5, 1.5)]), Color(0, 0, 0, 0.3))
	var pose := {"skin": skin, "top": top, "legs": legs, "girth": girth, "head_r": head_r}
	match type:
		"rastejante":
			# arrasta-se de bruços puxando o corpo com os braços
			var hip := Vector2(-6.0 * f, -3)
			var sh := Vector2(3.0 * f, -4.5 + s * 0.6)
			pose.merge({"hip": hip, "shoulder": sh, "head": sh + Vector2(4.0 * f, -1.5),
				"foot_a": hip + Vector2(-7 * f, 2.5), "foot_b": hip + Vector2(-6 * f, 1.5 + c),
				"hand_a": sh + Vector2((6 + 3 * s) * f, 4), "hand_b": sh + Vector2((5 - 3 * s) * f, 4)})
		"corredor":
			var hip := Vector2(0, -11 + absf(c) * 1.5)
			var lean := 5.0 if walking else 2.0
			var sh := hip + Vector2(lean * f, -8)
			pose.merge({"hip": hip, "shoulder": sh, "head": sh + Vector2(3.5 * f, -2.5),
				"foot_a": Vector2(6 * s * f, -1 - maxf(c, 0.0) * 3.0), "foot_b": Vector2(-6 * s * f, -1 - maxf(-c, 0.0) * 3.0),
				"hand_a": sh + Vector2((8 + 2 * s) * f, 2), "hand_b": sh + Vector2((9 - 2 * s) * f, -1)})
		_:
			# arrastado e manco: um pé arrasta, tronco curvado, braços esticados
			var bob := absf(s) * (1.2 if type == "gordo" else 1.0)
			var hip := Vector2(0, -11 + bob * 0.5)
			var hunch := (3.0 if type == "gordo" else 2.5) + _limp * 2.0
			var sh := hip + Vector2(hunch * f, -8 + bob * 0.3 + _limp)
			var drag := 1.0 - _limp * 0.6
			pose.merge({"hip": hip, "shoulder": sh, "head": sh + Vector2(3.0 * f, -2.0 + 0.6 * c + _limp),
				"foot_a": Vector2(3.5 * s * f, -1 - maxf(c, 0.0) * 1.5), "foot_b": Vector2(-3.5 * s * f * drag, -0.5),
				"hand_a": sh + Vector2(9 * f, 1 + s), "hand_b": sh + Vector2(8 * f, 3 - s + _limp * 2.0)})
			if not walking:
				pose["hand_a"] = sh + Vector2(3 * f, 7 + s)
				pose["hand_b"] = sh + Vector2(-1 * f, 8 - s)
	Painter.draw_person(self, pose, true)
	# manchas de sangue seco e esporos na roupa
	draw_circle(pose["shoulder"].lerp(pose["hip"], 0.5) + Vector2(f, 0), 1.2, Color(BLOOD_RED, 0.8))
	if type == "gordo":
		draw_circle(pose["head"] + Vector2(-1.2 * f, -1.6), 1.3, P.SPORE_CYAN.darkened(0.3))


func _draw_pieces() -> void:
	var a := _fade
	var sk := Color(skin, a)
	var tp := Color(top, a)
	var lg := Color(legs, a)
	var red := Color(BLOOD_RED, a)
	for pc: Array in pieces:
		var pos: Vector2 = pc[0]
		var d := Vector2.from_angle(pc[2])
		# rastro de sangue enquanto voa rápido
		if gore and pc[4] != "corpo" and (pc[1] as Vector2).length() > 120.0:
			draw_line(pos, pos - (pc[1] as Vector2) * 0.03, Color(red, a * 0.8), 1.6)
		match pc[4]:
			"cabeca":
				draw_circle(pos, head_r, sk)
				draw_circle(pos + d * head_r * 0.8, 1.3, red)
				draw_circle(pos + d.orthogonal() * 1.2, 0.6, Color(P.SPORE_AMBER, a))
			"tronco":
				var w := d * 5.0
				draw_line(pos - w, pos + w, tp, girth + 0.6)
				draw_circle(pos + w, 1.8, red)
				draw_circle(pos - w, 1.5, red)
			"braco":
				draw_line(pos - d * 3.5, pos, tp, 2.0)
				draw_line(pos, pos + d * 3.5, sk, 1.6)
				draw_circle(pos - d * 3.5, 1.1, red)
			"perna":
				draw_line(pos - d * 4.5, pos + d * 3.0, lg, 2.4)
				draw_line(pos + d * 3.0, pos + d * 4.5, Color(P.RUBBER, a), 1.8)
				draw_circle(pos - d * 4.5, 1.2, red)
			"corpo":
				# gore desligado: corpo inteiro tombando, acinzentado
				var grey := func(col: Color) -> Color: return Color(col.lerp(Color(0.45, 0.45, 0.45), 0.6), a)
				draw_line(pos - d * 7.0, pos + d * 2.0, grey.call(legs), 2.4)
				draw_line(pos + d * 2.0, pos + d * 8.0, grey.call(top), girth)
				draw_circle(pos + d * 10.5, head_r, grey.call(skin))
