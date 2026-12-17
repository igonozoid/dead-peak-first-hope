extends Control
## Garagem (MAPA_TELAS.md §4): o carro em vista lateral à esquerda, 7 slots de
## upgrade à direita. Cada compra redesenha o carro na hora com as peças novas.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const UpgradeDefs := preload("res://core/upgrade_defs.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")
const Painter := preload("res://gfx/vehicle_painter.gd")

const CampaignState := preload("res://core/campaign_state.gd")

const VEHICLE := CampaignState.VEHICLE

var slot_buttons: Dictionary = {}
var info: Label
var showcase: Control
var run_button: Button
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
	run_button = UiTheme.button(tr("Correr!"), game.start_act_run, 140.0)
	run_button.position = Vector2(486, 318)
	add_child(run_button)
	var back := UiTheme.button(tr("Menu"), game.goto_menu, 80.0)
	back.position = Vector2(330, 318)
	add_child(back)
	refresh()
	slot_buttons[UpgradeDefs.SLOTS[0]].grab_focus()


func state() -> RefCounted:
	return get_node("/root/Game").state


func levels() -> Dictionary:
	return state().levels_for(VEHICLE)


func refresh() -> void:
	var st := state()
	for slot in UpgradeDefs.SLOTS:
		var lv: int = st.level_of(VEHICLE, slot)
		var pips := ""
		for i in UpgradeDefs.MAX_LEVEL:
			pips += "■" if i < lv else "□"
		var cost: int = st.next_cost(VEHICLE, slot)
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
	var ok: bool = state().buy(VEHICLE, slot)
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
	draw_string(font, Vector2(12, 24), tr("GARAGEM — Ato %d") % state().act, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, P.BONE)
	draw_string(font, Vector2(0, 24), "$ %d" % state().scrap, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14, 14, P.SPORE_AMBER)
	var prof := RideProfiles.build(RideProfiles.CARRO, levels())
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


class Showcase extends Control:
	var garage: Control

	func _draw() -> void:
		var prof := RideProfiles.build(RideProfiles.CARRO, garage.levels())
		var r: float = prof["wheel_radius"]
		var rest: float = float(prof["ride_height"]) - r
		var wb: float = prof["wheelbase"]
		var k := 2.7
		var c := Vector2(size.x * 0.5 + 14.0, size.y - 34.0 - (rest + r) * k)
		draw_rect(Rect2(Vector2(0, c.y + (rest + r) * k), Vector2(size.x, 6)), P.STEEL.darkened(0.6))
		var light := P.SPORE_AMBER
		light.a = 0.08 + garage._flash * 0.25
		draw_circle(c + Vector2(0, -20), 110.0, light)
		draw_set_transform(c, 0.0, Vector2(k, k))
		Painter.draw_car(self, {"wheels": [Vector2(-wb * 0.5, rest), Vector2(wb * 0.5, rest)], "wheel_r": r, "rest": rest,
			"wheelbase": wb, "levels": garage.levels()})
		draw_set_transform(Vector2.ZERO)
