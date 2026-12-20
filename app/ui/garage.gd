extends Control
## Garagem (MAPA_TELAS.md §4): o carro em vista lateral à esquerda, 7 slots de
## upgrade à direita. Cada compra redesenha o carro na hora com as peças novas.
## É o acampamento do comboio: em cima, o dia, a água e os sobreviventes; o
## mapinha da montanha abre o Mapa da Montanha; ‹ › escolhem de que posto
## liberado largar.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const UpgradeDefs := preload("res://core/upgrade_defs.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")
const Painter := preload("res://gfx/vehicle_painter.gd")

const CampaignState := preload("res://core/campaign_state.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")
const Archives := preload("res://core/archives.gd")

const VEHICLE := CampaignState.VEHICLE

var slot_buttons: Dictionary = {}
var info: Label
var showcase: Control
var run_button: Button
var prev_button: Button
var next_button: Button
var stretch_label: Label
var map_button: Button
var car_prev: Button
var car_next: Button
var _focused: StringName = &"motor"
var _flash := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	showcase = Showcase.new()
	showcase.garage = self
	showcase.position = Vector2(10, 40)
	showcase.size = Vector2(300, 220)
	add_child(showcase)
	var list := VBoxContainer.new()
	list.position = Vector2(330, 40)
	list.add_theme_constant_override("separation", 3)
	add_child(list)
	for slot in UpgradeDefs.SLOTS:
		var b := UiTheme.button("", _buy.bind(slot), 296.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_entered.connect(func() -> void: _focus(slot))
		b.mouse_entered.connect(func() -> void: _focus(slot))
		list.add_child(b)
		slot_buttons[slot] = b
	info = Label.new()
	info.position = Vector2(330, 236)
	info.size = Vector2(296, 30)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.add_theme_font_size_override("font_size", 9)
	add_child(info)
	var game := get_node("/root/Game")
	prev_button = UiTheme.button("‹", func() -> void: _cycle(-1), 26.0)
	prev_button.position = Vector2(330, 284)
	add_child(prev_button)
	next_button = UiTheme.button("›", func() -> void: _cycle(1), 26.0)
	next_button.position = Vector2(600, 284)
	add_child(next_button)
	stretch_label = Label.new()
	stretch_label.position = Vector2(360, 286)
	stretch_label.size = Vector2(236, 20)
	stretch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stretch_label.add_theme_font_size_override("font_size", 10)
	add_child(stretch_label)
	run_button = UiTheme.button(tr("Partir!"), game.start_run, 130.0)
	run_button.position = Vector2(496, 318)
	add_child(run_button)
	var back := UiTheme.button(tr("Menu"), game.goto_menu, 70.0)
	back.position = Vector2(330, 318)
	add_child(back)
	map_button = UiTheme.button(tr("Mapa"), game.goto_map, 80.0)
	map_button.position = Vector2(408, 318)
	add_child(map_button)
	# troca de veículo (só aparece com mais de um no acampamento)
	car_prev = UiTheme.button("‹", func() -> void: _cycle_car(-1), 24.0)
	car_prev.position = Vector2(12, 44)
	add_child(car_prev)
	car_next = UiTheme.button("›", func() -> void: _cycle_car(1), 24.0)
	car_next.position = Vector2(284, 44)
	add_child(car_next)
	refresh()
	slot_buttons[UpgradeDefs.SLOTS[0]].grab_focus()


func _cycle_car(step: int) -> void:
	var st := state()
	var order: Array = RideProfiles.KINDS.map(func(k: StringName) -> String: return String(k)).filter(func(k: String) -> bool: return st.has_car(k))
	if order.size() < 2:
		return
	st.set_vehicle(order[(order.find(st.vehicle) + step + order.size()) % order.size()])
	info.text = tr(RideProfiles.BLURBS[StringName(st.vehicle)])
	get_node("/root/Game").save()
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play("thud", -8.0)
	_flash = 0.6
	refresh()
	info.text = tr(RideProfiles.BLURBS[StringName(st.vehicle)])


func state() -> RefCounted:
	return get_node("/root/Game").state


func levels() -> Dictionary:
	return state().levels_for(state().vehicle)


func _cycle(step: int) -> void:
	get_node("/root/Game").cycle_start(step)
	get_node("/root/Game").save()
	refresh()


func _gui_input(event: InputEvent) -> void:
	# tocar no mapinha abre o Mapa da Montanha
	if event is InputEventMouseButton and event.pressed and Rect2(96, 0, 210, 44).has_point(event.position):
		get_node("/root/Game").goto_map()
		accept_event()


func refresh() -> void:
	var st := state()
	var game := get_node("/root/Game")
	var options: Array = PhaseDefs.all_postos().filter(func(pid: String) -> bool: return st.can_start_from(pid))
	var at := options.find(st.start_posto)
	stretch_label.text = tr("Largada: %s") % game.posto_label(st.start_posto)
	car_prev.visible = st.cars.size() > 1
	car_next.visible = st.cars.size() > 1
	prev_button.disabled = at <= 0
	next_button.disabled = at < 0 or at >= options.size() - 1
	for slot in UpgradeDefs.SLOTS:
		var lv: int = st.level_of(st.vehicle, slot)
		var pips := ""
		for i in UpgradeDefs.MAX_LEVEL:
			pips += "■" if i < lv else "□"
		var cost: int = st.next_cost(st.vehicle, slot)
		var price := tr("MÁX") if cost < 0 else "$%d" % cost
		var b: Button = slot_buttons[slot]
		b.text = "%-22s %s  %s" % [tr(UpgradeDefs.NAMES[slot]), pips, price]
		b.modulate = Color.WHITE if (cost > 0 and st.scrap >= cost) else Color(0.7, 0.7, 0.7)
	_focus(_focused)
	showcase.queue_redraw()
	queue_redraw()


func _focus(slot: StringName) -> void:
	_focused = slot
	if info != null:
		info.text = tr(UpgradeDefs.DESCRIPTIONS[slot])


## Compra o próximo nível do slot. Retorna true se comprou.
func _buy(slot: StringName) -> bool:
	var ok: bool = state().buy(state().vehicle, slot)
	var sfx := get_node_or_null("/root/Sfx")
	if ok:
		_flash = 1.0
		get_node("/root/Game").save()
		if sfx != null:
			sfx.play("buy")
	elif sfx != null:
		sfx.play("thud", -6.0)
	refresh()
	return ok


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 2.0, 0.0)
		showcase.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.SLATE_DARK)
	# parede da oficina com ferramentas
	draw_rect(Rect2(0, 0, size.x, 270), Color("1e2229"))
	for x in range(0, int(size.x), 32):
		draw_line(Vector2(x, 0), Vector2(x, 270), Color("232831"), 1.0)
	draw_rect(Rect2(0, 270, size.x, 90), Color("15181d"))
	var font := ThemeDB.fallback_font
	var st := state()
	draw_string(font, Vector2(12, 20), tr("ACAMPAMENTO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, P.BONE)
	draw_string(font, Vector2(12, 33), tr("Dia %d") % st.day, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, P.STEEL)
	var line := tr("Sobreviventes %d") % st.survivors
	var col := P.HUD_TEXT
	if not st.campaign_done and st.difficulty != "tranquila":
		var gap: float = st.water_gap_m()
		line += "  ·  " + tr("Água a %.1f km") % (gap / 1000.0)
		if gap < CampaignState.WATER_WARN_M:
			col = P.DANGER
	draw_string(font, Vector2(330, 34), line, HORIZONTAL_ALIGNMENT_LEFT, 296, 9, col)
	draw_string(font, Vector2(0, 22), "$ %d" % state().scrap, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14, 14, P.SPORE_AMBER)
	draw_string(font, Vector2(0, 22), tr("Arquivos %d/%d") % [state().archives.size(), Archives.LIST.size()],
		HORIZONTAL_ALIGNMENT_RIGHT, size.x - 110, 9, P.SPORE_CYAN.darkened(0.1))
	_draw_mountain(Rect2(104, 10, 190, 28))
	var prof := RideProfiles.build(StringName(state().vehicle), levels())
	var stats := [
		[tr("Velocidade"), float(prof["max_speed"]) / 360.0],
		[tr("Aceleração"), float(prof["drive_force"]) / 860.0],
		[tr("Tração"), float(prof["grip"]) / 2.6],
		[tr("Combustível"), float(prof["fuel"]) / 260.0],
		[tr("Blindagem"), float(prof["armor"]) / 0.72],
		[tr("Propulsor"), float(prof["boost"]) / 8.0],
	]
	for i in stats.size():
		var y := 276.0 + i * 13.0
		draw_string(font, Vector2(14, y + 9), stats[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P.HUD_TEXT)
		draw_rect(Rect2(90, y + 2, 200, 7), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(90, y + 2, 200 * clampf(stats[i][1], 0.0, 1.0), 7), P.SPORE_CYAN.darkened(0.2))


## Mapa da montanha: a estrada sobe da cidade (esquerda) ao bunker (pico).
## Trecho escolhido em âmbar, liberados claros, bloqueados apagados.
func _draw_mountain(r: Rect2) -> void:
	var st := state()
	var sel := PhaseDefs.index_of(get_node("/root/Game").selected_id())
	var total := PhaseDefs.total_m()
	# silhueta da montanha (sem repetir o primeiro ponto: a triangulação falha)
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(Vector2(r.position.x + r.size.x * t, r.end.y - r.size.y * pow(t, 1.3) - 3.0))
	pts.append(Vector2(r.end.x, r.end.y + 2.0))
	pts.append(Vector2(r.position.x, r.end.y + 2.0))
	draw_colored_polygon(pts, Color("2a313c"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(r.position.x, r.end.y + 10.0), tr("Cidade"), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, P.STEEL)
	draw_string(font, Vector2(r.end.x - 60.0, r.position.y - 2.0), tr("Setor 4"), HORIZONTAL_ALIGNMENT_RIGHT, 50, 7, P.STEEL)
	var at := func(m: float) -> Vector2:
		var t := clampf(m / total, 0.0, 1.0)
		return Vector2(r.position.x + r.size.x * t, r.end.y - r.size.y * pow(t, 1.3))
	for i in PhaseDefs.count():
		var id := PhaseDefs.id_at(i + 1)
		var a: Vector2 = at.call(PhaseDefs.start_m(id))
		var b: Vector2 = at.call(PhaseDefs.start_m(id) + float(PhaseDefs.get_phase(id)["length_m"]))
		var col := P.SPORE_AMBER if i + 1 == sel else (P.BONE.darkened(0.2) if i + 1 <= st.stretch else Color("444b55"))
		draw_line(a, b, col, 3.0 if i + 1 == sel else 2.0)
		draw_circle(a, 2.0, col)
	if not st.campaign_done and st.difficulty != "tranquila" and st.water_m > 0.0:
		var w: Vector2 = at.call(st.water_m)
		draw_rect(Rect2(r.position.x, w.y, w.x - r.position.x + 2.0, r.end.y + 2.0 - w.y), Color(0.25, 0.45, 0.6, 0.6))
	var cv: Vector2 = at.call(st.convoy_m())
	draw_rect(Rect2(cv + Vector2(-3, -6), Vector2(6, 4)), P.BONE)
	var peak: Vector2 = at.call(total)
	draw_rect(Rect2(peak + Vector2(-6, -7), Vector2(10, 6)), P.SLATE_DARK)
	draw_circle(peak + Vector2(2, -8), 1.4, P.DANGER if not st.campaign_done else P.SPORE_CYAN)


class Showcase extends Control:
	var garage: Control

	func _draw() -> void:
		var kind := StringName(garage.state().vehicle)
		var prof := RideProfiles.build(kind, garage.levels())
		var r: float = prof["wheel_radius"]
		var rest: float = float(prof["ride_height"]) - r
		var wb: float = prof["wheelbase"]
		var k := 2.7 * minf(1.0, 50.0 / wb)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(0, 18), tr(RideProfiles.NAMES[kind]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, P.BONE)
		if garage.state().cars.size() > 1:
			draw_string(font, Vector2(0, 30), "%d/%d" % [garage.state().cars.find(String(kind)) + 1, garage.state().cars.size()], HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, P.STEEL)
		var c := Vector2(size.x * 0.5 + 14.0, size.y - 34.0 - (rest + r) * k)
		draw_rect(Rect2(Vector2(0, c.y + (rest + r) * k), Vector2(size.x, 6)), P.STEEL.darkened(0.6))
		var light := P.SPORE_AMBER
		light.a = 0.08 + garage._flash * 0.25
		draw_circle(c + Vector2(0, -20), 110.0, light)
		draw_set_transform(c, 0.0, Vector2(k, k))
		Painter.draw_car(self, {"kind": kind, "wheels": [Vector2(-wb * 0.5, rest), Vector2(wb * 0.5, rest)], "wheel_r": r, "rest": rest,
			"wheelbase": wb, "levels": garage.levels()})
		draw_set_transform(Vector2.ZERO)
