extends Control
## Boot (1,5 s): logotipo procedural da IGNF LAB. Cena principal do projeto.

const P := preload("res://gfx/palette.gd")
const DURATION := 1.5

var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if t >= DURATION:
		set_process(false)
		get_node("/root/Game").goto_menu()


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and t > 0.2:
		t = DURATION


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	var a := clampf(minf(t / 0.4, (DURATION - t) / 0.3), 0.0, 1.0)
	var c := size * 0.5 + Vector2(0, -16)
	# marca: hexágono com faísca
	var hex := PackedVector2Array()
	for i in 6:
		hex.append(c + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * 26.0)
	hex.append(hex[0])
	draw_polyline(hex, Color(P.SPORE_AMBER, a), 2.0)
	var bolt := PackedVector2Array([c + Vector2(-4, -16), c + Vector2(4, -2), c + Vector2(-2, 0), c + Vector2(5, 15)])
	draw_polyline(bolt, Color(P.SPORE_CYAN, a), 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, c.y + 50), "IGNF LAB", HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(P.HUD_TEXT, a))
