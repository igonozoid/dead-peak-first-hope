extends Control
## Menu principal (MAPA_TELAS.md §2). O Modo Livre abre depois de terminar a
## subida; o Modo Missões ainda não existe e aparece desabilitado.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")

var _t := 0.0
var _spores: Array = []
var buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var game := get_node("/root/Game")
	var box := VBoxContainer.new()
	box.position = Vector2(40, 150)
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var play_label := tr("Continuar") if game.has_progress() else tr("Jogar")
	buttons["jogar"] = UiTheme.button(play_label, game.start_game)
	buttons["missoes"] = UiTheme.button(tr("Modo Missões"), func() -> void: pass)
	buttons["livre"] = UiTheme.button(tr("Modo Livre"), game.goto_garage)
	buttons["arquivo"] = UiTheme.button(tr("Arquivo Soviético"), game.goto_archive)
	buttons["config"] = UiTheme.button(tr("Configurações"), game.goto_settings)
	buttons["sair"] = UiTheme.button(tr("Sair"), func() -> void: get_tree().quit())
	buttons["missoes"].disabled = true
	buttons["missoes"].tooltip_text = tr("Em breve")
	# Modo Livre: rejogar qualquer trecho, depois de terminar a subida
	buttons["livre"].disabled = not game.state.campaign_done
	buttons["livre"].tooltip_text = tr("Termine a subida para liberar")
	for k in buttons:
		box.add_child(buttons[k])
	buttons["jogar"].grab_focus()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1986
	for i in 40:
		_spores.append([Vector2(rng.randf() * 640, rng.randf() * 360), rng.randf_range(4, 14), rng.randf() < 0.5])


func _process(delta: float) -> void:
	_t += delta
	for s in _spores:
		s[0].y -= s[1] * delta
		s[0].x += sin(_t + s[1]) * 4.0 * delta
		if s[0].y < -4:
			s[0].y = 364
	queue_redraw()


func _draw() -> void:
	for i in 12:
		var t := i / 12.0
		draw_rect(Rect2(0, size.y * t, size.x, size.y / 12.0 + 1), P.SKY_TOP.lerp(P.SKY_LOW, t))
	# o Monte Kholodny ao fundo, com o bunker no topo
	var peak := PackedVector2Array([Vector2(180, 360), Vector2(330, 150), Vector2(380, 95), Vector2(410, 120),
		Vector2(470, 80), Vector2(560, 190), Vector2(640, 230), Vector2(640, 360)])
	draw_colored_polygon(peak, Color("232b36"))
	draw_colored_polygon(PackedVector2Array([Vector2(380, 95), Vector2(398, 112), Vector2(366, 112)]), P.SNOW.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(470, 80), Vector2(494, 108), Vector2(448, 106)]), P.SNOW.darkened(0.2))
	draw_rect(Rect2(462, 72, 16, 8), P.SLATE_DARK)
	var blink := 0.5 + 0.5 * sin(_t * 3.0)
	draw_circle(Vector2(476, 70), 1.5, Color(P.DANGER, blink))
	for s in _spores:
		draw_circle(s[0], 1.0, P.SPORE_CYAN if s[2] else P.SPORE_AMBER)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(40, 80), "DEAD PEAK", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, P.BONE)
	draw_string(font, Vector2(44, 104), "First Hope", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, P.SPORE_AMBER)
	draw_string(font, Vector2(44, 122), tr("4625 kHz · Monte Kholodny"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P.STEEL)
	draw_string(font, Vector2(0, size.y - 8), "IGNF LAB · v%s" % str(ProjectSettings.get_setting("application/config/version", "")), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 8, P.STEEL.darkened(0.3))
