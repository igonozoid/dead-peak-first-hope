extends CanvasLayer
## Pausa (Esc, botão Voltar do Android ou botão do HUD): continuar, reiniciar a
## fase, configurações (por cima da pausa) ou voltar ao menu.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const SettingsMenu := preload("res://ui/settings_menu.gd")

var root: Control
var settings: Control


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_build()


func _build() -> void:
	if root != null:
		root.queue_free()
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var label := Label.new()
	label.text = tr("Pausa")
	label.position = Vector2(0, 90)
	label.size = Vector2(640, 30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	root.add_child(label)
	var box := VBoxContainer.new()
	box.position = Vector2(245, 136)
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	var game := get_node("/root/Game")
	var cont := UiTheme.button(tr("Continuar"), game.toggle_pause)
	for b: Button in [cont, UiTheme.button(tr("Reiniciar"), game.restart_level),
			UiTheme.button(tr("Configurações"), open_settings), UiTheme.button(tr("Menu"), game.goto_menu)]:
		b.custom_minimum_size.y = 28
		box.add_child(b)
	cont.grab_focus()


func open_settings() -> void:
	if settings != null and is_instance_valid(settings):
		return
	settings = SettingsMenu.new()
	settings.on_back = close_settings
	add_child(settings)


func close_settings() -> void:
	if settings != null and is_instance_valid(settings):
		settings.queue_free()
	settings = null
	_build()  # o idioma pode ter mudado


## Voltar do Android: fecha as configurações ou sai da pausa.
func go_back() -> void:
	if settings != null and is_instance_valid(settings):
		close_settings()
	else:
		get_node("/root/Game").toggle_pause()
