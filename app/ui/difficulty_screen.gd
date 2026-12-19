extends Control
## Começo da campanha: quanto a água aperta (CampaignState.DIFFICULTIES).

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")

var OPTIONS: Array = []

var buttons: Dictionary = {}
var _hover := "normal"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	OPTIONS = [
		["tranquila", tr("Tranquila"), tr("A água não sobe. Para subir no seu tempo e achar tudo.")],
		["normal", tr("Normal"), tr("A água sobe 0,8 km de estrada por dia, e mais a cada dia. Se alcançar o comboio, gente se perde, mas a subida continua.")],
		["cruel", tr("Cruel"), tr("A água sobe 1,1 km por dia, e mais a cada dia. Se alcançar o comboio, a subida recomeça da cidade.")],
	]
	for i in OPTIONS.size():
		var o: Array = OPTIONS[i]
		var b := UiTheme.button(o[1], _pick.bind(o[0]), 150.0)
		b.position = Vector2(60, 120 + i * 62)
		b.focus_entered.connect(func() -> void: _show(o[0]))
		b.mouse_entered.connect(func() -> void: _show(o[0]))
		add_child(b)
		buttons[o[0]] = b
	buttons["normal"].grab_focus()


func _show(d: String) -> void:
	_hover = d
	queue_redraw()


func _pick(d: String) -> void:
	get_node("/root/Game").choose_difficulty(d)


func go_back() -> void:
	_pick("normal")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, 46), tr("As chuvas chegaram"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, P.BONE)
	var lead := TextParagraph.new()
	lead.width = 520
	lead.alignment = HORIZONTAL_ALIGNMENT_CENTER
	lead.add_string(tr("O comboio da Primeira Esperança só anda pela estrada que o seu carro abre. A cada dia a água sobe pela montanha."), font, 9)
	lead.draw(get_canvas_item(), Vector2(60, 62), P.HUD_TEXT)
	for i in OPTIONS.size():
		var o: Array = OPTIONS[i]
		var para := TextParagraph.new()
		para.width = 360
		para.add_string(o[2], font, 9)
		var col := P.SPORE_AMBER if _hover == o[0] else P.HUD_TEXT
		para.draw(get_canvas_item(), Vector2(226, 124 + i * 62), col)
