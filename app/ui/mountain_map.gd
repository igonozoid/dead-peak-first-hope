extends Control
## Mapa da Montanha (MAPA_TELAS.md §3): a carta militar da subida, onde se
## decide o dia. A estrada sobe em zigue-zague da cidade ao Setor 4; a água
## pinta a montanha de baixo para cima (tracejado = amanhã); o comboio fica no
## posto onde acampou; os Arquivos Soviéticos aparecem no ponto exato da
## estrada (os que faltam com a dica de como pegar); cruzes marcam onde o carro
## parou. Tocar num posto liberado escolhe a largada; Partir! começa o dia.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")
const Archives := preload("res://core/archives.gd")
const TerrainGen := preload("res://game/terrain_gen.gd")
const LevelScript := preload("res://game/level.gd")
const CampaignState := preload("res://core/campaign_state.gd")

const PAPER := Color("d6cba8")
const PAPER_DARK := Color("b9ab83")
const INK := Color("3a3128")
const INK_SOFT := Color("7d6c55")
const STAMP := Color("a8392c")
const WATER := Color(0.22, 0.4, 0.55)
## Cantos da estrada: cidade, fim de cada trecho, portão.
const CORNERS := [Vector2(48, 322), Vector2(412, 284), Vector2(60, 240), Vector2(412, 196),
	Vector2(60, 152), Vector2(412, 108), Vector2(236, 62)]

## {id: [ {id, k, ramp, m}, … ]} (calculado uma vez: gera os terrenos)
static var _archive_cache: Dictionary = {}

var items: Array = []  # {kind: posto|arquivo|portao, pos, id}
var selected: Dictionary = {}
var start_button: Button
var back_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var game := get_node("/root/Game")
	start_button = UiTheme.button(tr("Partir!"), _start, 170.0)
	start_button.position = Vector2(456, 286)
	add_child(start_button)
	back_button = UiTheme.button(tr("Acampamento"), go_back, 170.0)
	back_button.position = Vector2(456, 318)
	add_child(back_button)
	_build_items()
	_select_posto(game.state.start_posto)
	start_button.grab_focus()


func state() -> RefCounted:
	return get_node("/root/Game").state


func go_back() -> void:
	get_node("/root/Game").goto_garage()


func _start() -> void:
	var game := get_node("/root/Game")
	if selected.get("kind", "") == "posto" and state().can_start_from(selected["id"]):
		state().start_posto = selected["id"]
	game.save()
	game.start_run()


## Ponto da estrada no mapa, por metros desde a cidade.
static func road_pos(abs_m: float) -> Vector2:
	for i in PhaseDefs.count():
		var id := PhaseDefs.id_at(i + 1)
		var a := PhaseDefs.start_m(id)
		var seg_len := float(PhaseDefs.get_phase(id)["length_m"])
		if abs_m <= a + seg_len or i == PhaseDefs.count() - 1:
			var t := clampf((abs_m - a) / seg_len, 0.0, 1.0)
			return (CORNERS[i] as Vector2).lerp(CORNERS[i + 1], t)
	return CORNERS[CORNERS.size() - 1]


## Arquivos do trecho com metros e rampa (para as dicas).
static func archives_of(id: String) -> Array:
	if not _archive_cache.has(id):
		var gen := TerrainGen.generate(int(PhaseDefs.get_phase(id)["seed"]), PhaseDefs.terrain_config(id))
		_archive_cache[id] = LevelScript.archive_layout(id, gen["points"], gen["ramps"])
	return _archive_cache[id]


## Como pegar o arquivo (dica no mapa).
func archive_hint(a: Dictionary) -> String:
	match int(a["k"]):
		0:
			return tr("No chão, perto do meio do trecho")
		1:
			return tr("No voo da %dª rampa") % int(a["ramp"])
		2:
			return tr("No alto da %dª rampa: precisa de velocidade") % int(a["ramp"])
	return tr("Bem acima da %dª rampa: só com propulsor") % int(a["ramp"])


func _build_items() -> void:
	items.clear()
	for pid in PhaseDefs.all_postos():
		items.append({"kind": "posto", "id": pid, "pos": road_pos(PhaseDefs.posto_abs_m(pid))})
	for id in PhaseDefs.ORDER:
		for a: Dictionary in archives_of(id):
			var m := PhaseDefs.start_m(id) + float(a["m"])
			items.append({"kind": "arquivo", "id": a["id"], "pos": road_pos(m) + Vector2(0, -9), "data": a, "m": a["m"]})
	items.append({"kind": "portao", "id": "portao", "pos": CORNERS[CORNERS.size() - 1]})


func _select_posto(pid: String) -> void:
	for it: Dictionary in items:
		if it["kind"] == "posto" and it["id"] == pid:
			_select(it)
			return


func _select(it: Dictionary) -> void:
	selected = it
	start_button.disabled = it["kind"] == "posto" and not state().can_start_from(it["id"])
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var best: Dictionary = {}
		var best_d := 14.0
		for it: Dictionary in items:
			var d: float = (it["pos"] as Vector2).distance_to(event.position)
			if d < best_d:
				best_d = d
				best = it
		if not best.is_empty():
			_select(best)
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	var step := 0
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_down"):
		step = -1
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_up"):
		step = 1
	if step == 0:
		return
	var postos: Array = PhaseDefs.all_postos().filter(func(pid: String) -> bool: return state().can_start_from(pid))
	if postos.is_empty():
		return
	var cur: String = selected.get("id", state().start_posto)
	var i := clampi(postos.find(cur) + step, 0, postos.size() - 1)
	_select_posto(postos[i])
	get_viewport().set_input_as_handled()


func _draw() -> void:
	var st: RefCounted = state()
	var font := ThemeDB.fallback_font
	var now := Time.get_ticks_msec() * 0.001
	draw_rect(Rect2(Vector2.ZERO, size), Color("15181d"))
	# folha da carta, com dobras e manchas
	var sheet := Rect2(10, 8, 432, 344)
	draw_rect(sheet, PAPER)
	for i in 7:
		var sx := sheet.position.x + 18.0 + float(i * 137 % 400)
		var sy := sheet.position.y + 30.0 + float(i * 89 % 300)
		draw_circle(Vector2(sx, sy), 10.0 + i * 3 % 14, Color(PAPER_DARK, 0.25))
	draw_line(Vector2(sheet.position.x + sheet.size.x * 0.5, sheet.position.y), Vector2(sheet.position.x + sheet.size.x * 0.5, sheet.end.y), Color(PAPER_DARK, 0.7), 1.0)
	draw_line(Vector2(sheet.position.x, sheet.position.y + sheet.size.y * 0.5), Vector2(sheet.end.x, sheet.position.y + sheet.size.y * 0.5), Color(PAPER_DARK, 0.7), 1.0)
	# grade militar e curvas de nível
	for gx in range(int(sheet.position.x) + 24, int(sheet.end.x), 48):
		draw_line(Vector2(gx, sheet.position.y), Vector2(gx, sheet.end.y), Color(INK_SOFT, 0.12), 1.0)
	for c in 9:
		var pts := PackedVector2Array()
		var base := 330.0 - c * 33.0
		for k in 23:
			var x := sheet.position.x + k * 20.0
			var ridge := 1.0 - absf(x - 236.0) / 240.0
			pts.append(Vector2(x, base - ridge * (18.0 + c * 6.0) + sin(k * 0.9 + c) * 3.0))
		draw_polyline(pts, Color(INK_SOFT, 0.22), 1.0)
	# água: tudo abaixo do nível de hoje; tracejado = amanhã
	var wet: bool = not st.campaign_done and st.difficulty != "tranquila"
	if wet:
		var wy: float = road_pos(maxf(st.water_m, 0.0)).y if st.water_m > 0.0 else 340.0 - clampf(st.water_m + 7000.0, 0.0, 7000.0) / 7000.0 * 18.0
		var wave := PackedVector2Array()
		var x := sheet.position.x
		while x <= sheet.end.x:
			wave.append(Vector2(x, wy + sin(x * 0.08 + now * 1.5) * 1.5))
			x += 6.0
		wave.append(Vector2(sheet.end.x, sheet.end.y))
		wave.append(Vector2(sheet.position.x, sheet.end.y))
		draw_colored_polygon(wave, Color(WATER, 0.42))
		var ty: float = road_pos(maxf(st.water_m + st.water_rate(), 0.0)).y
		var dx := sheet.position.x
		while dx < sheet.end.x:
			draw_line(Vector2(dx, ty), Vector2(dx + 6.0, ty), Color(WATER, 0.8), 1.0)
			dx += 11.0
		draw_string(font, Vector2(sheet.end.x - 120.0, ty - 3.0), tr("água amanhã"), HORIZONTAL_ALIGNMENT_RIGHT, 112, 7, Color(WATER, 0.95))
	# estrada: já aberta em tinta cheia, à frente tracejada
	var top_m: float = PhaseDefs.posto_abs_m(st.highest_posto())
	var step_m := 50.0
	var m := 0.0
	var total := PhaseDefs.total_m()
	while m < total:
		var a := road_pos(m)
		var b := road_pos(minf(m + step_m, total))
		if m < top_m:
			draw_line(a, b, INK, 2.5)
		elif int(m / step_m) % 2 == 0:
			draw_line(a, b, INK_SOFT, 1.5)
		m += step_m
	# nomes dos trechos
	for i in PhaseDefs.count():
		var id := PhaseDefs.id_at(i + 1)
		var mid := (CORNERS[i] as Vector2).lerp(CORNERS[i + 1], 0.5)
		var off := Vector2(0, -12) if i % 2 == 0 else Vector2(0, 16)
		draw_string(font, mid + off + Vector2(-80, 0), "%d · %s" % [i + 1, tr(PhaseDefs.get_phase(id)["title"])],
			HORIZONTAL_ALIGNMENT_CENTER, 160, 7, INK_SOFT)
	# cidade e portão
	var city: Vector2 = CORNERS[0]
	for k in 4:
		draw_rect(Rect2(city + Vector2(-22 + k * 7, -10 - k % 2 * 5), Vector2(6, 10 + k % 2 * 5)), INK_SOFT)
	draw_string(font, city + Vector2(-26, 14), tr("Cidade"), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, INK)
	var gate: Vector2 = CORNERS[CORNERS.size() - 1]
	draw_rect(Rect2(gate + Vector2(-12, -14), Vector2(24, 12)), INK)
	draw_rect(Rect2(gate + Vector2(-4, -9), Vector2(8, 7)), PAPER_DARK)
	draw_circle(gate + Vector2(10, -17), 1.8, STAMP if not st.campaign_done else Color(P.SPORE_CYAN))
	draw_string(font, gate + Vector2(-40, -20), tr("Setor 4"), HORIZONTAL_ALIGNMENT_CENTER, 80, 8, INK)
	# cruzes: onde o carro parou
	for mk in st.marks:
		var c: Vector2 = road_pos(float(mk)) + Vector2(0, 7)
		draw_line(c + Vector2(-2.5, -2.5), c + Vector2(2.5, 2.5), STAMP, 1.2)
		draw_line(c + Vector2(-2.5, 2.5), c + Vector2(2.5, -2.5), STAMP, 1.2)
	# postos
	for it: Dictionary in items:
		if it["kind"] != "posto":
			continue
		var p: Vector2 = it["pos"]
		var free: bool = st.posto_free(it["id"])
		var usable: bool = st.can_start_from(it["id"])
		if free:
			draw_circle(p, 3.6, INK if usable else INK_SOFT)
		else:
			draw_arc(p, 3.4, 0.0, TAU, 12, INK_SOFT, 1.0)
		if it["id"] == st.start_posto:
			draw_arc(p, 6.5, 0.0, TAU, 16, STAMP, 1.5)
	# arquivos
	for it: Dictionary in items:
		if it["kind"] != "arquivo":
			continue
		var p: Vector2 = it["pos"]
		if st.has_archive(it["id"]):
			draw_rect(Rect2(p + Vector2(-3.5, -2.5), Vector2(7, 5)), Color("2b6f74"))
			draw_rect(Rect2(p + Vector2(-3.5, -2.5), Vector2(7, 1.5)), STAMP)
		else:
			draw_circle(p, 3.8, Color(STAMP, 0.85))
			draw_string(font, p + Vector2(-2.2, 2.6), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, PAPER)
	# comboio
	var cv: Vector2 = road_pos(st.convoy_m())
	draw_rect(Rect2(cv + Vector2(-9, -15), Vector2(12, 6)), Color("4a5a3a"))
	draw_rect(Rect2(cv + Vector2(3, -13), Vector2(5, 4)), Color("4a5a3a"))
	draw_circle(cv + Vector2(-6, -8), 1.6, INK)
	draw_circle(cv + Vector2(5, -8), 1.6, INK)
	# seleção
	if not selected.is_empty():
		var sp: Vector2 = selected["pos"]
		var r := 9.0 + sin(now * 4.0) * 1.0
		draw_arc(sp, r, 0.0, TAU, 20, Color(STAMP, 0.9), 1.0)
	# carimbo e título da folha
	draw_set_transform(Vector2(372, 30), -0.18)
	draw_rect(Rect2(-40, -9, 80, 16), Color(STAMP, 0.7), false, 1.5)
	draw_string(font, Vector2(-37, 4), "СЕКРЕТНО", HORIZONTAL_ALIGNMENT_LEFT, 76, 10, Color(STAMP, 0.75))
	draw_set_transform(Vector2.ZERO)
	draw_string(font, Vector2(20, 24), tr("MAPA DA MONTANHA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	draw_string(font, Vector2(20, 36), tr("Monte Kholodny · carta 1:50 000"), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, INK_SOFT)
	_draw_panel(font)


## Painel da direita: o dia e o que foi tocado no mapa.
func _draw_panel(font: Font) -> void:
	var st: RefCounted = state()
	var game := get_node("/root/Game")
	var x := 456.0
	var w := 172.0
	draw_string(font, Vector2(x, 26), tr("Dia %d") % st.day, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, P.BONE)
	var y := 44.0
	draw_string(font, Vector2(x, y), tr("Sobreviventes no comboio: %d") % st.survivors, HORIZONTAL_ALIGNMENT_LEFT, w, 8, P.HUD_TEXT)
	y += 13.0
	if not st.campaign_done and st.difficulty != "tranquila":
		var gap: float = st.water_gap_m()
		var col: Color = P.DANGER if gap < CampaignState.WATER_WARN_M else P.HUD_TEXT
		draw_string(font, Vector2(x, y), tr("Água a %.1f km do acampamento") % (gap / 1000.0), HORIZONTAL_ALIGNMENT_LEFT, w, 8, col)
		y += 13.0
		draw_string(font, Vector2(x, y), tr("Sobe %.1f km por dia") % (st.water_rate() / 1000.0), HORIZONTAL_ALIGNMENT_LEFT, w, 8, P.STEEL)
		y += 13.0
	draw_string(font, Vector2(x, y), tr("Arquivos %d/%d") % [st.archives.size(), Archives.LIST.size()], HORIZONTAL_ALIGNMENT_LEFT, w, 8, P.SPORE_CYAN)
	y += 22.0
	draw_line(Vector2(x, y - 10), Vector2(x + w, y - 10), Color("2a313c"), 1.0)
	if selected.is_empty():
		return
	var lines: Array = []
	var head := ""
	match selected["kind"]:
		"posto":
			var pid: String = selected["id"]
			head = game.posto_label(pid)
			if pid == st.convoy_posto:
				lines.append(tr("O comboio está acampado aqui."))
			if st.can_start_from(pid):
				lines.append(tr("Liberado: toque em Partir! para largar daqui."))
			elif st.posto_free(pid) and PhaseDefs.posto_abs_m(pid) < st.water_m + CampaignState.WATER_HOLD_M:
				lines.append(tr("Debaixo d'água."))
			elif st.posto_free(pid):
				lines.append(tr("Acima do comboio: ele chega aqui amanhã."))
			else:
				lines.append(tr("Ainda não liberado: chegue até ele para reabastecer e trazer o comboio."))
		"arquivo":
			var a: Dictionary = selected["data"]
			var id: String = selected["id"]
			var entry := Archives.get_entry(id)
			var sid := id.split("-")[0]
			head = tr(entry[2]) if st.has_archive(id) else tr("Arquivo que falta")
			lines.append("%s · %d m" % [tr(PhaseDefs.get_phase(sid)["title"]), int(a["m"])])
			lines.append(tr("Já está no Arquivo Soviético.") if st.has_archive(id) else archive_hint(a))
		"portao":
			head = tr("Portão do Setor 4")
			lines.append(tr("O fim da subida: arrombe o portão com o comboio inteiro."))
	draw_string(font, Vector2(x, y), head, HORIZONTAL_ALIGNMENT_LEFT, w, 10, P.SPORE_AMBER)
	y += 16.0
	for l: String in lines:
		var para := TextParagraph.new()
		para.width = w
		para.add_string(l, font, 8)
		para.draw(get_canvas_item(), Vector2(x, y - 7), P.HUD_TEXT)
		y += para.get_size().y + 4.0


func _process(_d: float) -> void:
	queue_redraw()
