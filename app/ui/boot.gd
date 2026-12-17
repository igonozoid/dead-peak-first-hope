extends Control
## Boot (1,5 s): logo da IGNF Lab num cartão claro (a mesma marca da tela
## Sobre e do OverFlow). Cena principal do projeto.

const P := preload("res://gfx/palette.gd")
const IGNF := preload("res://gfx/marca/ignf_lab.png")
const DURATION := 1.5

var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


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
	var w := 200.0
	var h := w * IGNF.get_height() / IGNF.get_width()
	var card := Rect2(size * 0.5 - Vector2(w + 32, h + 24) * 0.5, Vector2(w + 32, h + 24))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Color("f4f3ee"), a)
	box.set_corner_radius_all(8)
	draw_style_box(box, card)
	draw_texture_rect(IGNF, Rect2(card.position + Vector2(16, 12), Vector2(w, h)), false, Color(1, 1, 1, a))
