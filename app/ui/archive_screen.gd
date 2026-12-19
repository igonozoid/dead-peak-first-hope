extends Control
## Arquivo Soviético (MAPA_TELAS.md §2): as 24 fitas, fichas e relatórios do
## Projeto Grib. Os achados mostram o texto; os que faltam mostram em que
## trecho estão.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const Archives := preload("res://core/archives.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")

var entry_buttons: Array = []
var _shown := 0
var back_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 40)
	scroll.size = Vector2(200, 270)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	var st: RefCounted = get_node("/root/Game").state
	for i in Archives.LIST.size():
		var a: Array = Archives.LIST[i]
		var got: bool = st.has_archive(a[0])
		var b := UiTheme.button(tr(a[2]) if got else "· · ·", _show.bind(i), 186.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 8)
		b.focus_entered.connect(_show.bind(i))
		b.mouse_entered.connect(_show.bind(i))
		b.modulate = Color.WHITE if got else Color(0.6, 0.6, 0.6)
		list.add_child(b)
		entry_buttons.append(b)
	back_button = UiTheme.button(tr("Voltar"), go_back, 120.0)
	back_button.position = Vector2(14, 322)
	add_child(back_button)
	entry_buttons[0].grab_focus()


func go_back() -> void:
	get_node("/root/Game").goto_menu()


func _show(i: int) -> void:
	_shown = i
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	var font := ThemeDB.fallback_font
	var st: RefCounted = get_node("/root/Game").state
	draw_string(font, Vector2(14, 26), tr("ARQUIVO SOVIÉTICO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, P.BONE)
	draw_string(font, Vector2(0, 26), tr("%d de %d achados") % [st.archives.size(), Archives.LIST.size()],
		HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14, 10, P.SPORE_CYAN)
	# papel envelhecido com o texto do arquivo escolhido
	var r := Rect2(228, 40, 398, 270)
	draw_rect(r, Color("d8cfb4"))
	draw_rect(r.grow(-4), Color("cfc5a6"), false, 1.0)
	draw_rect(Rect2(r.position + Vector2(r.size.x - 70, 10), Vector2(58, 14)), Color(P.DANGER, 0.25))
	draw_string(font, r.position + Vector2(r.size.x - 66, 21), tr("SECRETO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(P.DANGER, 0.8))
	var a: Array = Archives.LIST[_shown]
	var ink := Color("2a2622")
	if not st.has_archive(a[0]):
		var where: String = tr(PhaseDefs.get_phase(String(a[0]).split("-")[0])["title"])
		draw_string(font, r.position + Vector2(18, 40), tr("Arquivo não encontrado"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
		draw_string(font, r.position + Vector2(18, 64), tr("Está em algum lugar do trecho: %s") % where, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 9, Color(ink, 0.7))
		draw_string(font, r.position + Vector2(18, 80), tr("Quase sempre no alto de um salto."), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 9, Color(ink, 0.7))
		return
	draw_string(font, r.position + Vector2(18, 24), tr(a[1]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(ink, 0.6))
	draw_string(font, r.position + Vector2(18, 44), tr(a[2]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 90, 12, ink)
	draw_multiline_string(font, r.position + Vector2(18, 72), tr(a[3]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 10, -1, ink)
	draw_string(font, r.position + Vector2(18, r.size.y - 14), "Projeto Grib · 4625 kHz", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(ink, 0.5))
