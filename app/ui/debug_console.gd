extends CanvasLayer
## Console de debug na tecla `=` (autoload "DebugConsole"). Pausa o jogo
## enquanto aberto. Comandos em core/console_commands.gd.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")

var panel: Control
var input: LineEdit
var log_label: Label
var lines: PackedStringArray = []
var _was_paused := false


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = Control.new()
	panel.theme = UiTheme.get_theme()
	panel.position = Vector2(0, 0)
	panel.size = Vector2(640, 176)
	panel.visible = false
	add_child(panel)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.04, 0.05, 0.88)
	bg.size = panel.size
	panel.add_child(bg)
	log_label = Label.new()
	log_label.position = Vector2(6, 4)
	log_label.size = Vector2(628, 144)
	log_label.add_theme_font_size_override("font_size", 8)
	log_label.add_theme_color_override("font_color", P.SPORE_CYAN)
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	log_label.clip_text = true
	panel.add_child(log_label)
	input = LineEdit.new()
	input.position = Vector2(4, 152)
	input.size = Vector2(632, 20)
	input.placeholder_text = tr("comando (ajuda)")
	input.text_submitted.connect(_submit)
	panel.add_child(input)
	_print("DEAD PEAK console — digite ajuda")


func is_open() -> bool:
	return panel.visible


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_EQUAL or event.unicode == 61:
			toggle()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and is_open():
			toggle()
			get_viewport().set_input_as_handled()


func toggle() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		_was_paused = get_tree().paused
		get_tree().paused = true
		input.clear()
		input.grab_focus()
	else:
		input.release_focus()
		get_tree().paused = _was_paused


func run(cmd: String) -> String:
	var out: String = get_node("/root/Game").run_console(cmd)
	_print("> " + cmd)
	if out != "":
		_print(out)
	return out


func _submit(text: String) -> void:
	input.clear()
	if text.strip_edges() == "":
		return
	run(text)


func _print(text: String) -> void:
	for l in text.split("\n"):
		lines.append(l)
	while lines.size() > 12:
		lines.remove_at(0)
	log_label.text = "\n".join(lines)
