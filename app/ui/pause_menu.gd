extends CanvasLayer
## Pausa (Esc ou botão do HUD): continuar, reiniciar a fase ou voltar ao menu.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var label := Label.new()
	label.text = tr("Pausa")
	label.position = Vector2(0, 100)
	label.size = Vector2(640, 30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	root.add_child(label)
	var box := VBoxContainer.new()
	box.position = Vector2(245, 150)
	root.add_child(box)
	var game := get_node("/root/Game")
	var cont := UiTheme.button(tr("Continuar"), game.toggle_pause)
	box.add_child(cont)
	box.add_child(UiTheme.button(tr("Reiniciar"), game.restart_level))
	box.add_child(UiTheme.button(tr("Menu"), game.goto_menu))
	cont.grab_focus()
