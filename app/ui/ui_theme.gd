extends RefCounted
## Tema de interface gerado por código (sem .tres nem fontes externas).

const P := preload("res://gfx/palette.gd")

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 10
	var normal := _box(P.SLATE_LIGHT, P.SLATE_LIGHT.lightened(0.15))
	var hover := _box(P.SLATE_LIGHT.lightened(0.12), P.SPORE_AMBER.darkened(0.2))
	var pressed := _box(P.OCHRE.darkened(0.2), P.SPORE_AMBER)
	var focus := _box(Color(0, 0, 0, 0), P.SPORE_AMBER, 1)
	var disabled := _box(P.SLATE.darkened(0.2), P.SLATE)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_color("font_color", "Button", P.HUD_TEXT)
	t.set_color("font_hover_color", "Button", P.SPORE_AMBER)
	t.set_color("font_focus_color", "Button", P.SPORE_AMBER)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", P.STEEL.darkened(0.4))
	t.set_color("font_color", "Label", P.HUD_TEXT)
	t.set_stylebox("normal", "LineEdit", _box(Color(0, 0, 0, 0.7), P.SPORE_CYAN.darkened(0.3)))
	t.set_stylebox("focus", "LineEdit", _box(Color(0, 0, 0, 0.7), P.SPORE_CYAN, 1))
	t.set_color("font_color", "LineEdit", P.SPORE_CYAN)
	_theme = t
	return t


static func _box(bg: Color, border: Color, width: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(4)
	s.content_margin_left = 8
	s.content_margin_right = 8
	return s


static func button(text: String, on_press: Callable, min_w: float = 150.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 20)
	b.pressed.connect(on_press)
	b.pressed.connect(func() -> void:
		var sfx := b.get_node_or_null("/root/Sfx")
		if sfx != null:
			sfx.play("click", -8.0))
	return b
