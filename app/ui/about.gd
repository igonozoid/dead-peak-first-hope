extends CanvasLayer
## Sobre (padrão do estúdio, o mesmo do OverFlow): à esquerda o jogo (ícone,
## nome, versão e como foi feito); à direita quem desenvolve: a logo da IGNF Lab
## sem fundo, com um contorno branco que pulsa devagar para ler no escuro
## (parado com "Efeitos de tela" desligado), CNPJ, cidade e contato.
## As imagens da marca são as únicas de fora do código: são a marca do estúdio.

signal closed

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const Empresa := preload("res://core/empresa.gd")
const ICON := preload("res://icons/icone_1024.png")
const HALO := preload("res://gfx/marca/ignf_lab_halo.png")
const TRACO := preload("res://gfx/marca/ignf_lab_traco.png")
const PULSE_PERIOD := 2.4

var contact_button: Button
var site_button: Button
var back_button: Button
var _halo: TextureRect
var _t := 0.0
var _pulse := true


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var game := get_node_or_null("/root/Game")
	if game != null:
		_pulse = bool(game.state.settings.get("effects", true))
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	# esquerda: o jogo
	var game_col := _column(Vector2(20, 22), Vector2(290, 250))
	root.add_child(game_col)
	var icon := TextureRect.new()
	icon.texture = ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.custom_minimum_size = Vector2(96, 96)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.name = "LogoJogo"
	game_col.add_child(icon)
	var dev := get_node_or_null("/root/DevMenu")
	if dev != null:
		dev.reset_taps()
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.gui_input.connect(func(e: InputEvent) -> void:
			# toque vira clique de mouse (emulação padrão do Godot): conta uma vez só
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				dev.tap(icon))
	game_col.add_child(_label("DEAD PEAK", 30, P.BONE))
	game_col.add_child(_label("First Hope", 13, P.SPORE_AMBER))
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	game_col.add_child(_label(tr("versão %s") % version, 9, P.STEEL))
	var made := _label(tr("Arte, som e música gerados por código · Godot 4.7"), 8, P.STEEL.darkened(0.25))
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size = Vector2(250, 0)
	game_col.add_child(made)
	# direita: o estúdio
	var studio_col := _column(Vector2(330, 22), Vector2(290, 250))
	root.add_child(studio_col)
	studio_col.add_child(_label(tr("Desenvolvido por"), 9, P.STEEL))
	var w := 190.0
	var mark_box := Control.new()
	mark_box.custom_minimum_size = Vector2(w, w * TRACO.get_height() / TRACO.get_width())
	mark_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mark_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	studio_col.add_child(mark_box)
	_halo = _brand_rect(HALO, "IgnfLabHalo")
	mark_box.add_child(_halo)
	mark_box.add_child(_brand_rect(TRACO, "IgnfLab"))
	studio_col.add_child(_label(Empresa.NOME, 8, P.HUD_TEXT.darkened(0.1)))
	studio_col.add_child(_label("CNPJ %s" % Empresa.CNPJ, 9, P.HUD_TEXT.darkened(0.15)))
	studio_col.add_child(_label(Empresa.CIDADE, 9, P.STEEL))
	studio_col.add_child(_label(Empresa.EMAIL, 9, P.SPORE_CYAN.darkened(0.15)))
	# embaixo: contato, site e voltar
	var bottom := HBoxContainer.new()
	bottom.position = Vector2(40, 300)
	bottom.add_theme_constant_override("separation", 8)
	root.add_child(bottom)
	contact_button = UiTheme.button(tr("Suporte e contato"), func() -> void: OS.shell_open(Empresa.CONTATO), 180.0)
	contact_button.custom_minimum_size.y = 28
	bottom.add_child(contact_button)
	site_button = UiTheme.button("IGNF LAB", func() -> void: OS.shell_open(Empresa.LAB), 180.0)
	site_button.custom_minimum_size.y = 28
	bottom.add_child(site_button)
	back_button = UiTheme.button(tr("Voltar"), close, 180.0)
	back_button.custom_minimum_size.y = 28
	bottom.add_child(back_button)
	back_button.grab_focus()


func _process(delta: float) -> void:
	_t += delta
	if _halo != null:
		var a := 0.85
		if _pulse:
			a = 0.3 + 0.7 * (0.5 + 0.5 * sin(_t * TAU / PULSE_PERIOD))
		_halo.modulate.a = a


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa"):
		close()
		get_viewport().set_input_as_handled()


func _brand_rect(tex: Texture2D, node_name: String) -> TextureRect:
	var r := TextureRect.new()
	r.name = node_name
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _column(pos: Vector2, sz: Vector2) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.position = pos
	box.size = sz
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 5)
	return box


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
