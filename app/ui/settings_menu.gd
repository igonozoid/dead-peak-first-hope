extends Control
## Configurações no padrão do estúdio (o mesmo do OverFlow): idioma com opção
## automática, controles na tela, sons, volume dos efeitos e da música, vibração, efeitos de tela, gore,
## resolução Leve/Nítida e o botão Sobre (marca da IGNF Lab e contato).
## Abre como tela a partir do menu principal ou por cima da pausa (on_back).

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")

const LOCALES := ["auto", "pt_BR", "en", "es"]
const LOCALE_NAMES := {"pt_BR": "Português", "en": "English", "es": "Español"}
const TOUCH_MODES := ["auto", "on", "off"]
const KEYS := ["locale", "touch", "sound", "volume", "music", "vibration", "effects", "gore", "resolution"]

## Chamado pelo Voltar; vazio = voltar ao menu principal.
var on_back: Callable
var rows: Dictionary = {}
var about_button: Button
var back_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.get_theme()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(66, 70)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)
	for key: String in KEYS:
		var b := UiTheme.button("", _cycle.bind(key), 250.0)
		b.custom_minimum_size.y = 28
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rows[key] = b
		grid.add_child(b)
	var bottom := HBoxContainer.new()
	bottom.position = Vector2(66, 252)
	bottom.add_theme_constant_override("separation", 8)
	add_child(bottom)
	about_button = UiTheme.button(tr("Sobre"), _open_about, 250.0)
	about_button.custom_minimum_size.y = 28
	bottom.add_child(about_button)
	back_button = UiTheme.button(tr("Voltar"), go_back, 250.0)
	back_button.custom_minimum_size.y = 28
	bottom.add_child(back_button)
	_refresh()
	rows["locale"].grab_focus()


func go_back() -> void:
	if on_back.is_valid():
		on_back.call()
	else:
		get_node("/root/Game").goto_menu()


func _open_about() -> void:
	var about: CanvasLayer = get_node("/root/Game").open_about()
	about.closed.connect(func() -> void:
		if is_instance_valid(about_button):
			about_button.grab_focus())


func _settings() -> Dictionary:
	return get_node("/root/Game").state.settings


func _cycle(key: String) -> void:
	var s := _settings()
	match key:
		"locale":
			s["locale"] = LOCALES[(LOCALES.find(str(s["locale"])) + 1) % LOCALES.size()]
		"touch":
			s["touch"] = TOUCH_MODES[(TOUCH_MODES.find(str(s["touch"])) + 1) % TOUCH_MODES.size()]
		"resolution":
			s["resolution"] = "nitida" if s["resolution"] == "leve" else "leve"
		"gore", "effects", "sound", "vibration":
			s[key] = not bool(s[key])
		"volume", "music":
			s[key] = snappedf(fmod(float(s.get(key, 0.6)) + 0.2, 1.2), 0.2)
	var game := get_node("/root/Game")
	game.apply_settings()
	game.save()
	if key == "vibration" and s["vibration"]:
		game.vibrate(60)
	_refresh()


func _on_off(v: bool) -> String:
	return tr("Ligado") if v else tr("Desligado")


func _refresh() -> void:
	var s := _settings()
	var loc := str(s["locale"])
	var loc_name: String = tr("Automático") if loc == "auto" else LOCALE_NAMES.get(loc, loc)
	rows["locale"].text = tr("Idioma") + ": " + loc_name
	var touch_name := {"auto": tr("Automático"), "on": tr("Ligado"), "off": tr("Desligado")}
	rows["touch"].text = tr("Controles na tela") + ": " + str(touch_name.get(str(s["touch"]), s["touch"]))
	rows["sound"].text = tr("Sons") + ": " + _on_off(bool(s["sound"]))
	rows["volume"].text = tr("Volume dos efeitos") + ": %d%%" % int(round(float(s["volume"]) * 100.0))
	rows["music"].text = tr("Música") + ": %d%%" % int(round(float(s.get("music", 0.6)) * 100.0))
	rows["vibration"].text = tr("Vibração") + ": " + _on_off(bool(s["vibration"]))
	rows["effects"].text = tr("Efeitos de tela") + ": " + _on_off(bool(s["effects"]))
	rows["gore"].text = tr("Gore") + ": " + _on_off(bool(s["gore"]))
	rows["resolution"].text = tr("Resolução") + ": " + (tr("Leve") if s["resolution"] == "leve" else tr("Nítida"))
	about_button.text = tr("Sobre")
	back_button.text = tr("Voltar")
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, 50), tr("Configurações"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, P.BONE)
	draw_line(Vector2(size.x * 0.5 - 60, 60), Vector2(size.x * 0.5 + 60, 60), Color(P.SPORE_AMBER, 0.6), 1.0)
	draw_string(font, Vector2(0, size.y - 10), "IGNF LAB", HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, P.STEEL.darkened(0.3))
