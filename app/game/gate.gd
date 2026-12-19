extends StaticBody2D
## Portão do Setor 4, no fim da subida: aço soviético encaixado na encosta do
## bunker. Segura o carro (camada 4) até ser arrombado: cada pancada tira
## resistência (`hit(dv)`); com o propulsor rende mais. Quebrado, a folha cai e
## a passagem abre.

signal broken

const P := preload("res://gfx/palette.gd")

const HP := 420.0
const W := 22.0
const H := 96.0

var hp := HP
var _shape: CollisionShape2D
var _shake := 0.0
var _t := 0.0


func setup(at: Vector2) -> void:
	position = at
	collision_layer = 4
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(W, H)
	_shape.shape = r
	_shape.position = Vector2(0, -H * 0.5 + 4.0)
	add_child(_shape)
	z_index = 3


func hp_frac() -> float:
	return clampf(hp / HP, 0.0, 1.0)


func is_broken() -> bool:
	return hp <= 0.0


## Pancada com variação de velocidade dv (px/s): só conta acima de ~90 px/s.
func hit(dv: float) -> void:
	if is_broken():
		return
	hp -= maxf(dv - 90.0, 0.0)
	_shake = 1.0
	if hp <= 0.0:
		hp = 0.0
		_shape.set_deferred("disabled", true)
		broken.emit()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 4.0, 0.0)
	queue_redraw()


func _draw() -> void:
	# fachada de concreto do bunker atrás do portão, entrando na montanha
	var concrete := Color("4a4f57")
	draw_colored_polygon(PackedVector2Array([Vector2(-30, 6), Vector2(-30, -H - 26), Vector2(140, -H - 60),
		Vector2(240, -H - 20), Vector2(240, 6)]), Color("2b3038"))
	draw_rect(Rect2(-34, -H - 26, 70, 22), concrete)
	draw_rect(Rect2(-34, -H - 26, 70, 22), Color("2f343b"), false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-28, -H - 10), "СЕКТОР 4", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, P.BONE.darkened(0.3))
	# luz de alerta piscando
	var blink := 0.5 + 0.5 * sin(_t * 5.0)
	draw_circle(Vector2(30, -H - 30), 3.0, Color(P.DANGER, 0.4 + 0.6 * blink))
	draw_circle(Vector2(30, -H - 30), 9.0, Color(P.DANGER, 0.12 * blink))
	# batentes laterais
	draw_rect(Rect2(-W * 0.5 - 8, -H - 4, 8, H + 10), concrete.darkened(0.2))
	draw_rect(Rect2(W * 0.5, -H - 4, 8, H + 10), concrete.darkened(0.2))
	if is_broken():
		# a folha arrancada, caída e torta
		draw_set_transform(Vector2(30, 0), 0.12, Vector2.ONE)
		draw_rect(Rect2(0, -10, H, 10), Color("5d636b"))
		for i in 6:
			draw_line(Vector2(6 + i * 15, -10), Vector2(6 + i * 15, 0), Color("3b4047"), 2.0)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(-W * 0.5, -H, W, H + 4), Color(0, 0, 0, 0.85))
		return
	var off := Vector2(sin(_t * 70.0) * 2.0 * _shake, 0)
	var dmg := 1.0 - hp_frac()
	var steel := Color("6b7179").lerp(Color("4a4e54"), dmg)
	draw_rect(Rect2(Vector2(-W * 0.5, -H) + off, Vector2(W, H + 4)), steel)
	for i in 7:
		var y := -H + 8 + i * 13.0
		draw_line(Vector2(-W * 0.5, y) + off, Vector2(W * 0.5, y) + off, steel.darkened(0.35), 2.0)
	# faixas de alerta e amassados que crescem com o dano
	for i in 4:
		var y := -24.0 - i * 6.0
		draw_line(Vector2(-W * 0.5, y) + off, Vector2(W * 0.5, y + 3) + off, P.SPORE_AMBER if i % 2 == 0 else Color("1a1a1a"), 3.0)
	if dmg > 0.2:
		draw_circle(Vector2(-4, -30) + off, 4.0 + dmg * 6.0, steel.darkened(0.45))
	if dmg > 0.5:
		draw_line(Vector2(-W * 0.5, -50) + off, Vector2(W * 0.5, -40) + off, Color(0, 0, 0, 0.7), 2.0)
		draw_circle(Vector2(3, -60) + off, 3.0 + dmg * 4.0, steel.darkened(0.5))
