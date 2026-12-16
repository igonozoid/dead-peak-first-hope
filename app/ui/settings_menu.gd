extends Control
## Configurações: idioma, resolução Leve/Nítida, gore, efeitos e volume.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")

const LOCALES := ["pt_BR", "en", "es"]
const LOCALE_NAMES := {"pt_BR": "Português", "en": "English", "es": "Español"}

var rows: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var box := VBoxContainer.new()
	box.position = Vector2(200, 90)
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	for key in ["locale", "resolution", "gore", "effects", "volume"]:
		var b := UiTheme.button("", _cycle.bind(key), 240.0)
		rows[key] = b
		box.add_child(b)
	var back := UiTheme.button(tr("Voltar"), get_node("/root/Game").goto_menu, 240.0)
	box.add_child(back)
	_refresh()
	rows["locale"].grab_focus()


func _settings() -> Dictionary:
	return get_node("/root/Game").state.settings


func _cycle(key: String) -> void:
	var s := _settings()
	match key:
		"locale":
			s["locale"] = LOCALES[(LOCALES.find(s["locale"]) + 1) % LOCALES.size()]
		"resolution":
			s["resolution"] = "nitida" if s["resolution"] == "leve" else "leve"
		"gore", "effects":
			s[key] = not bool(s[key])
		"volume":
			s["volume"] = snappedf(fmod(float(s["volume"]) + 0.2, 1.2), 0.2)
	var game := get_node("/root/Game")
	game.apply_settings()
	game.save()
	_refresh()


func _refresh() -> void:
	var s := _settings()
	rows["locale"].text = tr("Idioma") + ": " + LOCALE_NAMES.get(s["locale"], s["locale"])
	rows["resolution"].text = tr("Resolução") + ": " + (tr("Leve") if s["resolution"] == "leve" else tr("Nítida"))
	rows["gore"].text = tr("Gore") + ": " + (tr("Ligado") if s["gore"] else tr("Desligado"))
	rows["effects"].text = tr("Efeitos") + ": " + (tr("Ligado") if s["effects"] else tr("Desligado"))
	rows["volume"].text = tr("Volume") + ": %d%%" % int(round(float(s["volume"]) * 100.0))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	draw_string(ThemeDB.fallback_font, Vector2(0, 60), tr("Configurações"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, P.BONE)
