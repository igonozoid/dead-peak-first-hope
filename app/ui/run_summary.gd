extends Control
## Resumo da corrida: contagem animada de metros, infectados e sucata.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const Balance := preload("res://core/balance.gd")
const Archives := preload("res://core/archives.gd")

var result: Dictionary = {}
var reward := 0
var stretch_complete := false
var t := 0.0


func setup(run_result: Dictionary, scrap_reward: int, completed: bool) -> void:
	result = run_result
	reward = scrap_reward
	stretch_complete = completed


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var b := UiTheme.button(tr("Continuar") if stretch_complete else tr("Garagem"), _continue, 140.0)
	b.position = Vector2(250, 300)
	add_child(b)
	b.grab_focus()


func _continue() -> void:
	get_node("/root/Game").after_summary(stretch_complete)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	var font := ThemeDB.fallback_font
	var title := tr("Trecho concluído!") if stretch_complete else tr("Fim da tentativa")
	draw_string(font, Vector2(0, 70), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, P.BONE)
	var k := clampf(t / 1.5, 0.0, 1.0)
	var rows := [
		[tr("Metros subidos"), "%d m" % int(float(result.get("distance_m", 0.0)) * k)],
		[tr("Infectados abatidos"), "%d" % int(int(result.get("kills", 0)) * k)],
		[tr("Caixas destruídas"), "%d" % int(int(result.get("crates", 0)) * k)],
		[tr("Sucata convertida"), "$ %d" % int(reward * clampf((t - 1.5) / 1.0, 0.0, 1.0))],
	]
	if int(result.get("bonus", 0)) > 0:
		rows[3][1] = "$ %d" % int(reward * clampf((t - 1.5) / 1.0, 0.0, 1.0))
		draw_string(font, Vector2(0, 100), tr("Sucata de chegada") + " +$%d" % int(result["bonus"]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, P.SPORE_AMBER)
	if int(result.get("saved", 0)) > 0:
		rows.append([tr("Sobreviventes resgatados"), "+%d" % int(result["saved"])])
	if int(result.get("lost_aboard", 0)) > 0:
		rows.append([tr("Perdidos no acidente"), "%d" % int(result["lost_aboard"])])
	if str(result.get("tip", "")) != "" and not stretch_complete:
		draw_string(font, Vector2(0, 284), str(result["tip"]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, P.SPORE_CYAN)
	var found: Array = result.get("new_archives", [])
	if not found.is_empty():
		rows.append([tr("Arquivos Soviéticos"), "+%d" % found.size()])
	for i in rows.size():
		var y := 120.0 + i * (28.0 if rows.size() <= 5 else 22.0)
		draw_string(font, Vector2(170, y), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, P.HUD_TEXT)
		draw_string(font, Vector2(0, y), rows[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 470, 12, P.SPORE_AMBER if i == 3 else (P.SPORE_CYAN if i >= 4 else P.HUD_TEXT))
	if str(result.get("reason", "")) != "" and not stretch_complete:
		draw_string(font, Vector2(0, 100), tr(str(result["reason"])), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, P.STEEL)
	if bool(result.get("unlocked", false)):
		draw_string(font, Vector2(0, 286), tr("Novo trecho liberado!"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, P.SPORE_AMBER)
