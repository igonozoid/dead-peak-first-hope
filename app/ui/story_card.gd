extends Control
## Cartela de texto entre trechos (abertura, caminho seguinte, final).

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
	var lines := body.split("\n")
	# quebra cada parágrafo na largura da cartela e centraliza o bloco
	var width := size.x - 120.0
	var wrapped: Array = []
	for l in lines:
		if l == "":
			wrapped.append("")
			continue
		var para := TextParagraph.new()
		para.add_string(l, font, 10)
		para.width = width
		para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
		for i in para.get_line_count():
			var r := para.get_line_range(i)
			wrapped.append(l.substr(r.x, r.y - r.x).strip_edges())
	var lh := 15.0
	var top := clampf(170.0 - wrapped.size() * lh * 0.5, 92.0, 170.0)
	draw_string(font, Vector2(0, top - 24.0), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(P.BONE, a))
	for i in wrapped.size():
		draw_string(font, Vector2(60, top + 12.0 + i * lh), wrapped[i], HORIZONTAL_ALIGNMENT_CENTER, width, 10, Color(P.HUD_TEXT, a))
