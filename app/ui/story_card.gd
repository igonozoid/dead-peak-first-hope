extends Control
## Cartela de texto entre fases (título da fase, achado da oficina, fim do slice).

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")

var title := ""
var body := ""
var on_continue: Callable
var _t := 0.0


func setup(card_title: String, card_body: String, next: Callable) -> void:
	title = card_title
	body = card_body
	on_continue = next


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var b := UiTheme.button(tr("Continuar"), _go, 120.0)
	b.position = Vector2(260, 290)
	add_child(b)
	b.grab_focus()


func _go() -> void:
	if on_continue.is_valid():
		var c := on_continue
		on_continue = Callable()
		c.call()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	var font := ThemeDB.fallback_font
	var a := clampf(_t / 0.5, 0.0, 1.0)
	draw_string(font, Vector2(0, 120), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(P.BONE, a))
	var lines := body.split("\n")
	for i in lines.size():
		draw_string(font, Vector2(60, 160 + i * 16), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x - 120, 10, Color(P.HUD_TEXT, a))
