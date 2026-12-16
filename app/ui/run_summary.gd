extends Control
## Resumo da corrida: contagem animada de metros, infectados e sucata.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const Balance := preload("res://core/balance.gd")

var result: Dictionary = {}
var reward := 0
var act_complete := false
var t := 0.0


func setup(run_result: Dictionary, scrap_reward: int, completed: bool) -> void:
	result = run_result
	reward = scrap_reward
	act_complete = completed


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var b := UiTheme.button(tr("Garagem"), _continue, 140.0)
	b.position = Vector2(250, 300)
	add_child(b)
	b.grab_focus()


func _continue() -> void:
	get_node("/root/Game").after_summary(act_complete)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	var font := ThemeDB.fallback_font
	var title := tr("Trecho concluído!") if act_complete else tr("Fim da tentativa")
	draw_string(font, Vector2(0, 70), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, P.BONE)
	var k := clampf(t / 1.5, 0.0, 1.0)
	var rows := [
		[tr("Metros subidos"), "%d m" % int(float(result.get("distance_m", 0.0)) * k)],
		[tr("Infectados abatidos"), "%d" % int(int(result.get("kills", 0)) * k)],
		[tr("Caixas destruídas"), "%d" % int(int(result.get("crates", 0)) * k)],
		[tr("Sucata convertida"), "$ %d" % int(reward * clampf((t - 1.5) / 1.0, 0.0, 1.0))],
	]
	for i in rows.size():
		var y := 130.0 + i * 30.0
		draw_string(font, Vector2(170, y), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, P.HUD_TEXT)
		draw_string(font, Vector2(0, y), rows[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 470, 12, P.SPORE_AMBER if i == 3 else P.HUD_TEXT)
