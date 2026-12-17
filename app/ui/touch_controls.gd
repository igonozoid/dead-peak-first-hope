extends Control
## Controles por toque (celular), estilo Earn to Die: exatamente 3 botões
## desenhados por código que apertam e soltam as mesmas ações do InputMap
## (core/input_setup.gd), então o carro não sabe se o comando veio do teclado
## ou do dedo.
##   ◀ Trás (frear/ré) no canto inferior esquerdo
##   ▶ Frente (acelerar) no canto inferior direito
##   Propulsor logo acima do ▶ (apagado se o carro ainda não tem propulsor)
## No ar, ▶ e ◀ também giram o carro. Multitoque: cada dedo segura um botão.
## Aparece conforme Configurações › Controles na tela (automático = só em tela
## de toque). O mouse físico também aperta (para testar no PC).

const P := preload("res://gfx/palette.gd")

const SIDE := 66.0
const BOOST_SIDE := 54.0
const GAP := 8.0
const MARGIN := 10.0
const MOUSE_FINGER := -100

## id -> {action, rect}; rect é recalculado pelo tamanho da tela.
var buttons: Dictionary = {}
## O carro tem propulsor instalado / ainda tem carga.
var has_boost := false
var boost_ready := false
var _fingers: Dictionary = {}  # índice do dedo -> id do botão
var _held: Dictionary = {}  # ação -> quantos dedos seguram


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons = {
		"frear": {"action": "frear"},
		"acelerar": {"action": "acelerar"},
		"propulsor": {"action": "propulsor"},
	}
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var w := size.x if size.x > 0.0 else 640.0
	var h := size.y if size.y > 0.0 else 360.0
	var y := h - MARGIN - SIDE
	buttons["frear"]["rect"] = Rect2(MARGIN, y, SIDE, SIDE)
	buttons["acelerar"]["rect"] = Rect2(w - MARGIN - SIDE, y, SIDE, SIDE)
	var bx := w - MARGIN - SIDE + (SIDE - BOOST_SIDE) * 0.5
	buttons["propulsor"]["rect"] = Rect2(bx, y - GAP - BOOST_SIDE, BOOST_SIDE, BOOST_SIDE)
	queue_redraw()


## O nível mostra o propulsor apagado até o carro ter um (e sem carga).
func set_boost(installed: bool, ready: bool) -> void:
	if installed == has_boost and ready == boost_ready:
		return
	has_boost = installed
	boost_ready = ready
	queue_redraw()


## Botão sob o ponto (já no espaço da tela base de 640×360), ou "".
## A área de toque é um pouco maior que o desenho, para o dedo não escorregar.
func button_at(pos: Vector2) -> String:
	for id: String in buttons:
		if (buttons[id]["rect"] as Rect2).grow(GAP * 0.5).has_point(pos):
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
		"frear":
			return tr("Trás")
		"acelerar":
			return tr("Frente")
		"propulsor":
			return tr("Propulsor")
	return ""


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for id: String in buttons:
		var r: Rect2 = buttons[id]["rect"]
		var held := is_held(id)
		# propulsor apagado: sem peça instalada ou sem carga
		var dim := id == "propulsor" and not (has_boost and boost_ready)
		var c := r.get_center()
		var rad := r.size.x * 0.5
		var alpha := 0.35 if dim else 1.0
		draw_circle(c, rad, Color(P.SPORE_AMBER, 0.28) if held and not dim else Color(P.HUD_BG, 0.45 * alpha))
		draw_arc(c, rad - 1.0, 0.0, TAU, 40, Color(P.SPORE_AMBER if held else P.HUD_TEXT, (0.75 if held else 0.35) * alpha), 1.5)
		var ink := Color(P.HUD_TEXT, (0.95 if held else 0.7) * alpha)
		_icon(id, c, rad * 0.4, ink)
		draw_string(font, Vector2(r.position.x, r.end.y - 8.0), _label(id), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 7, Color(ink, ink.a * 0.85))


func _icon(id: String, c: Vector2, s: float, ink: Color) -> void:
	c += Vector2(0, -s * 0.2)
	match id:
		"frear":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(s * 0.7, -s), c + Vector2(s * 0.7, s)]), ink)
		"acelerar":
			draw_colored_polygon(PackedVector2Array([c + Vector2(s, 0), c + Vector2(-s * 0.7, -s), c + Vector2(-s * 0.7, s)]), ink)
		"propulsor":
			# chama do propulsor
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s * 0.7, s * 0.2),
				c + Vector2(0, s), c + Vector2(-s * 0.7, s * 0.2)]), ink)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.3), c + Vector2(s * 0.3, s * 0.3),
				c + Vector2(0, s * 0.7), c + Vector2(-s * 0.3, s * 0.3)]), Color(P.BOOST, ink.a))
