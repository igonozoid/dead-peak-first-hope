extends Control
## Controles por toque (celular): botões desenhados por código que apertam e
## soltam as mesmas ações do InputMap (core/input_setup.gd), então a moto, a
## bicicleta e o Kaelen a pé não sabem se o comando veio do teclado ou do dedo.
## Multitoque: cada dedo segura um botão e pode deslizar entre ◀ e ▶.
## Aparece conforme Configurações › Controles na tela (automático = só em tela
## de toque). O mouse físico também aperta (para testar no PC).

const P := preload("res://gfx/palette.gd")

const SIDE := 62.0
const GAP := 8.0
const MARGIN := 10.0
const MOUSE_FINGER := -100

## id -> {action, rect, modes}; rect é recalculado pelo tamanho da tela.
var buttons: Dictionary = {}
var mode := "moto"
var _fingers: Dictionary = {}  # índice do dedo -> id do botão
var _held: Dictionary = {}  # ação -> quantos dedos seguram


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons = {
		"frear": {"action": "frear", "modes": ["moto", "leve", "pe"]},
		"acelerar": {"action": "acelerar", "modes": ["moto", "leve", "pe"]},
		"baixo": {"action": "baixo", "modes": ["moto", "leve"]},
		"cima": {"action": "cima", "modes": ["moto", "leve", "pe"]},
		"propulsor": {"action": "propulsor", "modes": ["moto", "leve", "pe"]},
	}
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var w := size.x if size.x > 0.0 else 640.0
	var h := size.y if size.y > 0.0 else 360.0
	var y := h - MARGIN - SIDE
	buttons["frear"]["rect"] = Rect2(MARGIN, y, SIDE, SIDE)
	buttons["acelerar"]["rect"] = Rect2(MARGIN + SIDE + GAP, y, SIDE, SIDE)
	buttons["cima"]["rect"] = Rect2(w - MARGIN - SIDE, y, SIDE, SIDE)
	buttons["baixo"]["rect"] = Rect2(w - MARGIN - SIDE * 2.0 - GAP, y, SIDE, SIDE)
	buttons["propulsor"]["rect"] = Rect2(w - MARGIN - SIDE, y - SIDE - GAP, SIDE, SIDE)
	queue_redraw()


func set_mode(m: String) -> void:
	if m == mode or m == "":
		return
	mode = m
	release_all()
	queue_redraw()


## Botão sob o ponto (já no espaço da tela base de 640×360), ou "".
## A área de toque é um pouco maior que o desenho, para o dedo não escorregar.
func button_at(pos: Vector2) -> String:
	for id: String in buttons:
		var b: Dictionary = buttons[id]
		if mode in b["modes"] and (b["rect"] as Rect2).grow(GAP * 0.5).has_point(pos):
			return id
	return ""


func is_held(id: String) -> bool:
	return id in _fingers.values()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		_finger(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_finger(event.index, event.position, true)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_finger(MOUSE_FINGER, event.position, event.pressed)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION \
			and _fingers.has(MOUSE_FINGER):
		_finger(MOUSE_FINGER, event.position, true)


## Um dedo tocou, arrastou ou soltou. Público para os testes.
func _finger(index: int, pos: Vector2, down: bool) -> void:
	var old: String = _fingers.get(index, "")
	var now := button_at(pos) if down else ""
	if old == now:
		return
	if old != "":
		_fingers.erase(index)
		_release(buttons[old]["action"])
	if now != "":
		_fingers[index] = now
		_press(buttons[now]["action"])
	queue_redraw()


func _press(action: String) -> void:
	var n: int = _held.get(action, 0)
	_held[action] = n + 1
	if n == 0:
		Input.action_press(action)


func _release(action: String) -> void:
	var n: int = _held.get(action, 0)
	if n <= 1:
		_held.erase(action)
		Input.action_release(action)
	else:
		_held[action] = n - 1


func release_all() -> void:
	for action: String in _held:
		Input.action_release(action)
	_held.clear()
	_fingers.clear()
	queue_redraw()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_EXIT_TREE, NOTIFICATION_APPLICATION_FOCUS_OUT, \
				NOTIFICATION_VISIBILITY_CHANGED:
			if not _held.is_empty() or not _fingers.is_empty():
				release_all()


func _label(id: String) -> String:
	match id:
		"cima":
			return tr("Pular") if mode == "pe" else tr("Empinar")
		"baixo":
			return tr("Inclinar")
		"propulsor":
			match mode:
				"pe":
					return tr("Golpe")
				"leve":
					return tr("Arrancar")
			return tr("Propulsor")
	return ""


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for id: String in buttons:
		var b: Dictionary = buttons[id]
		if not mode in b["modes"]:
			continue
		var r: Rect2 = b["rect"]
		var held := is_held(id)
		var c := r.get_center()
		var rad := r.size.x * 0.5
		draw_circle(c, rad, Color(P.SPORE_AMBER, 0.28) if held else Color(P.HUD_BG, 0.45))
		draw_arc(c, rad - 1.0, 0.0, TAU, 40, Color(P.SPORE_AMBER if held else P.HUD_TEXT, 0.75 if held else 0.35), 1.5)
		var ink := Color(P.HUD_TEXT, 0.95 if held else 0.7)
		_icon(id, c, rad * 0.42, ink)
		var text := _label(id)
		if text != "":
			draw_string(font, Vector2(r.position.x, r.end.y - 9.0), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 7, Color(ink, 0.8))


func _icon(id: String, c: Vector2, s: float, ink: Color) -> void:
	match id:
		"frear":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(s * 0.7, -s), c + Vector2(s * 0.7, s)]), ink)
		"acelerar":
			draw_colored_polygon(PackedVector2Array([c + Vector2(s, 0), c + Vector2(-s * 0.7, -s), c + Vector2(-s * 0.7, s)]), ink)
		"cima":
			if mode == "pe":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, s * 0.6), c + Vector2(-s, s * 0.6)]), ink)
			else:
				_turn_arrow(c, s, -1.0, ink)
		"baixo":
			_turn_arrow(c, s, 1.0, ink)
		"propulsor":
			if mode == "pe":
				# golpe: barra de ferro em diagonal com rastro
				draw_line(c + Vector2(-s, s), c + Vector2(s, -s), ink, 3.0)
				draw_arc(c, s * 1.1, -PI * 0.9, -PI * 0.2, 12, Color(ink, 0.5), 1.5)
			else:
				# chama do propulsor
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s * 0.7, s * 0.2),
					c + Vector2(0, s), c + Vector2(-s * 0.7, s * 0.2)]), ink)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.3), c + Vector2(s * 0.3, s * 0.3),
					c + Vector2(0, s * 0.7), c + Vector2(-s * 0.3, s * 0.3)]), Color(P.BOOST, ink.a))


## Seta curva: dir -1 gira para trás (empinar), +1 para frente.
func _turn_arrow(c: Vector2, s: float, dir: float, ink: Color) -> void:
	var a0 := -PI * 0.15 if dir < 0.0 else PI * 1.15
	var a1 := -PI * 0.85 if dir < 0.0 else PI * 1.85
	draw_arc(c + Vector2(0, s * 0.25), s, a0, a1, 16, ink, 2.5)
	var tip := c + Vector2(0, s * 0.25) + Vector2.from_angle(a1) * s
	var tangent := Vector2.from_angle(a1 + (PI * 0.5 if a1 > a0 else -PI * 0.5))
	var side := tangent.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip + tangent * s * 0.5, tip + side * s * 0.4, tip - side * s * 0.4]), ink)
