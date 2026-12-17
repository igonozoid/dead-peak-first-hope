extends CanvasLayer
## Sobre (padrão do estúdio, o mesmo do OverFlow): ícone e nome do jogo com a
## versão; "Desenvolvido por" com a logo da IGNF Lab num cartão claro (a marca
## é preta e azul), CNPJ e cidade; atalho de suporte e contato.
## A logo da IGNF Lab é a única imagem de fora do código: é a marca do estúdio.

signal closed

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const Empresa := preload("res://core/empresa.gd")
const ICON := preload("res://icon.svg")
const IGNF := preload("res://gfx/marca/ignf_lab.png")

var contact_button: Button
var back_button: Button


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = P.SLATE_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	# esquerda: o jogo
	var game_col := _column(Vector2(20, 40), Vector2(290, 230))
	root.add_child(game_col)
	var icon := TextureRect.new()
	icon.texture = ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.custom_minimum_size = Vector2(76, 76)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	game_col.add_child(icon)
	game_col.add_child(_label("DEAD PEAK", 30, P.BONE))
	game_col.add_child(_label("First Hope", 13, P.SPORE_AMBER))
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	game_col.add_child(_label(tr("versão %s") % version, 9, P.STEEL))
	# direita: o estúdio
	var studio_col := _column(Vector2(330, 40), Vector2(290, 230))
	root.add_child(studio_col)
	studio_col.add_child(_label(tr("Desenvolvido por"), 9, P.STEEL))
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f4f3ee")
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	card.add_theme_stylebox_override("panel", style)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var mark := TextureRect.new()
	mark.name = "IgnfLab"
	mark.texture = IGNF
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var w := 150.0
	mark.custom_minimum_size = Vector2(w, w * IGNF.get_height() / IGNF.get_width())
	card.add_child(mark)
	studio_col.add_child(card)
	studio_col.add_child(_label("CNPJ %s" % Empresa.CNPJ, 9, P.HUD_TEXT.darkened(0.15)))
	studio_col.add_child(_label(Empresa.CIDADE, 9, P.STEEL))
	# embaixo: contato e voltar
	var bottom := HBoxContainer.new()
	bottom.position = Vector2(66, 292)
	bottom.add_theme_constant_override("separation", 8)
	root.add_child(bottom)
	contact_button = UiTheme.button(tr("Suporte e contato"), func() -> void: OS.shell_open(Empresa.CONTATO), 250.0)
	contact_button.custom_minimum_size.y = 28
	bottom.add_child(contact_button)
	back_button = UiTheme.button(tr("Voltar"), close, 250.0)
	back_button.custom_minimum_size.y = 28
	bottom.add_child(back_button)
	back_button.grab_focus()


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa"):
		close()
		get_viewport().set_input_as_handled()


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
