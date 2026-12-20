extends Control
## HUD minimalista (MAPA_TELAS.md §5), todo desenhado por código:
## topo esquerdo integridade do carro/combustível/propulsor, topo centro progresso,
## topo direito sucata e pausa, inferior direito velocímetro analógico com marcha/RPM.

signal pause_pressed

const P := preload("res://gfx/palette.gd")

const PAUSE_RECT := Rect2(616, 6, 18, 16)
## Área de toque da pausa, maior que o desenho para caber o dedo.
const PAUSE_HIT := Rect2(596, 0, 44, 34)

var data: Dictionary = {}
## Com controles por toque, o velocímetro desce para o centro (os cantos
## inferiores ficam com os botões).
var touch_layout := false
var message := ""
var message_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS


func update_data(d: Dictionary) -> void:
	data = d
	queue_redraw()


func show_message(text: String, seconds: float) -> void:
	message = text
	message_t = seconds
	queue_redraw()


func _process(delta: float) -> void:
	if message_t > 0.0:
		message_t -= delta
		if message_t <= 0.0:
			message = ""
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and PAUSE_HIT.has_point(event.position):
		pause_pressed.emit()
		accept_event()


func _bar(pos: Vector2, label: String, value: float, max_value: float, col: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := 96.0
	draw_rect(Rect2(pos, Vector2(w + 40, 11)), P.HUD_BG)
	draw_string(font, pos + Vector2(3, 9), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P.HUD_TEXT)
	var frac := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
	var bar := Rect2(pos + Vector2(38, 2), Vector2(w, 7))
	draw_rect(bar, Color(0, 0, 0, 0.5))
	var c := col if frac > 0.2 else P.DANGER
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), c)
	draw_rect(bar, P.HUD_TEXT.darkened(0.5), false, 1.0)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# topo esquerdo
	var row := 6.0
	if data.has("integrity"):
		var frac := float(data["integrity"])
		var col := Color("7fc46a") if frac > 0.5 else (P.FUEL if frac > 0.25 else P.DANGER)
		_bar(Vector2(6, row), tr("CARRO"), frac, 1.0, col)
		if frac <= 0.25 and fmod(Time.get_ticks_msec() * 0.004, 1.0) > 0.5:
			draw_rect(Rect2(Vector2(5, row - 1), Vector2(138, 13)), P.DANGER, false, 1.0)
		row += 13.0
	if data.has("fuel"):
		_bar(Vector2(6, row), tr("COMB"), data.get("fuel", 0.0), data.get("fuel_max", 1.0), P.FUEL)
		row += 13.0
		if float(data.get("boost_max", 0.0)) > 0.0:
			_bar(Vector2(6, row), tr("PROP"), data.get("boost", 0.0), data.get("boost_max", 1.0), P.BOOST)
	# topo centro: o trecho inteiro, com postos, perigos, sobreviventes e a água atrás
	if data.has("trip"):
		var pw := 200.0
		var px := (size.x - pw) * 0.5
		draw_rect(Rect2(px - 4, 4, pw + 8, 17), P.HUD_BG)
		draw_rect(Rect2(px, 11, pw, 4), Color(0, 0, 0, 0.5))
		var trip := float(data["trip"])
		draw_rect(Rect2(px, 11, pw * trip, 4), P.SPORE_CYAN.darkened(0.15))
		var water := float(data.get("water", -1.0))
		if water > 0.0:
			draw_rect(Rect2(px, 11, pw * minf(water, 1.0), 4), Color(0.25, 0.45, 0.7, 0.85))
		for m: Array in data.get("marks", []):
			var mx := px + pw * float(m[0])
			match str(m[1]):
				"posto":
					draw_rect(Rect2(mx - 1, 7, 3, 12), P.SPORE_AMBER)
				"manada":
					var mx1 := px + pw * minf(float(m[2]), 1.0)
					draw_rect(Rect2(mx, 12, mx1 - mx, 2), Color(P.DANGER, 0.7))
					draw_colored_polygon(PackedVector2Array([Vector2(mx, 7), Vector2(mx + 3.5, 13), Vector2(mx - 3.5, 13)]), P.DANGER)
				"horda":
					draw_circle(Vector2(mx, 13), 2.5, P.DANGER)
				"ponte", "viaduto", "tunel":
					draw_colored_polygon(PackedVector2Array([Vector2(mx, 7), Vector2(mx + 3.5, 13), Vector2(mx - 3.5, 13)]), P.DANGER)
				"sobrevivente":
					draw_circle(Vector2(mx, 17), 2.0, P.SPORE_CYAN)
				"salvo":
					draw_arc(Vector2(mx, 17), 2.0, 0, TAU, 8, Color(P.SPORE_CYAN, 0.5), 1.0)
		var marker := px + pw * trip
		draw_colored_polygon(PackedVector2Array([Vector2(marker, 10), Vector2(marker + 3, 5), Vector2(marker - 3, 5)]), P.HUD_TEXT)
		draw_string(font, Vector2(px + pw + 8, 16), str(data.get("progress_label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P.HUD_TEXT)
		draw_string(font, Vector2(px, 31), str(data.get("stretch", "")), HORIZONTAL_ALIGNMENT_CENTER, pw, 7, Color(P.HUD_TEXT, 0.7))
	# topo direito: sucata e pausa
	var scrap_text := "$ %d" % int(data.get("scrap", 0))
	draw_rect(Rect2(size.x - 92, 6, 70, 16), P.HUD_BG)
	draw_string(font, Vector2(size.x - 88, 18), scrap_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, P.SPORE_AMBER)
	draw_rect(PAUSE_RECT, P.HUD_BG)
	draw_rect(Rect2(PAUSE_RECT.position + Vector2(5, 4), Vector2(3, 8)), P.HUD_TEXT)
	draw_rect(Rect2(PAUSE_RECT.position + Vector2(10, 4), Vector2(3, 8)), P.HUD_TEXT)
	# inferior direito: velocímetro analógico
	if touch_layout:
		_speedometer(Vector2(size.x * 0.5, size.y - 30), 26.0)
	else:
		_speedometer(Vector2(size.x - 44, size.y - 30), 30.0)
	if message != "":
		var lines := message.split("\n")
		var h := 16.0 * lines.size() + 8.0
		var top := size.y * 0.2
		draw_rect(Rect2(0, top, size.x, h), Color(0, 0, 0, 0.45))
		for i in lines.size():
			var fs := 13 if i == 0 else 9
			draw_string(font, Vector2(0, top + 16 + i * 16), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, P.HUD_TEXT)


func _speedometer(c: Vector2, r: float) -> void:
	var font := ThemeDB.fallback_font
	var kmh: float = data.get("speed_kmh", 0.0)
	var max_kmh := 140.0
	var a0 := PI * 0.8
	var a1 := PI * 2.2
	draw_circle(c, r + 3, P.HUD_BG)
	draw_arc(c, r, a0, a1, 24, P.HUD_TEXT.darkened(0.4), 1.5)
	for i in 8:
		var a := lerpf(a0, a1, i / 7.0)
		var d := Vector2.from_angle(a)
		draw_line(c + d * (r - 4), c + d * r, P.HUD_TEXT, 1.0)
	var rpm: float = data.get("rpm", 0.0)
	if data.has("rpm"):
		var rf := clampf(rpm / 8000.0, 0.0, 1.0)
		draw_arc(c, r - 7, a0, lerpf(a0, a1, rf), 20, P.DANGER if rf > 0.85 else P.FUEL, 2.0)
		draw_string(font, c + Vector2(-r + 6, 12), "%d" % int(data.get("gear", 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, P.SPORE_CYAN)
		draw_string(font, c + Vector2(4, 12), "%.1fk" % (rpm / 1000.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, P.HUD_TEXT)
	var na := lerpf(a0, a1, clampf(kmh / max_kmh, 0.0, 1.0))
	draw_line(c, c + Vector2.from_angle(na) * (r - 3), P.DANGER, 2.0)
	draw_circle(c, 2.5, P.HUD_TEXT)
	draw_string(font, c + Vector2(-r, -r * 0.25 - 2), "%d" % int(kmh), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 10, P.HUD_TEXT)
	draw_string(font, c + Vector2(-r, 2), "km/h", HORIZONTAL_ALIGNMENT_CENTER, r * 2, 6, P.HUD_TEXT.darkened(0.3))
