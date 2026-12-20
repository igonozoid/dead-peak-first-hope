extends CanvasLayer
## Ferramentas de teste do estúdio (autoload "DevMenu"). Uso interno.
## Ativação: em Configurações > Sobre, toque 10 vezes no ícone do jogo.
## Aparece então um botãozinho discreto na borda esquerda que abre o painel.
## Vale até fechar o jogo.

const P := preload("res://gfx/palette.gd")
const UiTheme := preload("res://ui/ui_theme.gd")
const UpgradeDefs := preload("res://core/upgrade_defs.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")
const Archives := preload("res://core/archives.gd")

const TAPS_TO_OPEN := 10

var active := false
var _taps := 0
var _toggle: Button
var _panel: PanelContainer
var _body: VBoxContainer
var _stretch: SpinBox
var _status: Label
var _was_paused := false


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _game() -> Node:
	return get_node_or_null("/root/Game")


## Chamado pelo Sobre a cada toque no ícone do jogo.
func tap(from: Control) -> void:
	if active:
		return
	_taps += 1
	var game := _game()
	if game != null:
		game.vibrate(12 if _taps < TAPS_TO_OPEN else 60)
	_show_tap(from, _taps)
	if _taps >= TAPS_TO_OPEN:
		activate()


func reset_taps() -> void:
	_taps = 0


func activate() -> void:
	if active:
		return
	active = true
	_toggle = Button.new()
	_toggle.text = "•"
	_toggle.theme = UiTheme.get_theme()
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.modulate = Color(1, 1, 1, 0.5)
	_toggle.custom_minimum_size = Vector2(18, 26)
	_toggle.position = Vector2(0, 167)
	_toggle.pressed.connect(toggle)
	add_child(_toggle)
	_build_panel()


func is_open() -> bool:
	return _panel != null and _panel.visible


func toggle() -> void:
	if _panel == null:
		return
	_panel.visible = not _panel.visible
	if _panel.visible:
		_was_paused = get_tree().paused
		get_tree().paused = true
		_refresh()
	else:
		get_tree().paused = _was_paused


func close() -> void:
	if is_open():
		toggle()


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.04, 0.06, 0.96)
	st.border_color = P.SPORE_CYAN
	st.set_border_width_all(1)
	st.set_content_margin_all(6)
	_panel.add_theme_stylebox_override("panel", st)
	_panel.position = Vector2(22, 8)
	_panel.size = Vector2(596, 344)
	_panel.visible = false
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(584, 332)
	_panel.add_child(scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 4)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	var head := HBoxContainer.new()
	_body.add_child(head)
	var title := Label.new()
	title.text = "DEV"
	title.add_theme_color_override("font_color", P.SPORE_CYAN)
	head.add_child(title)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 8)
	_status.add_theme_color_override("font_color", P.STEEL)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_status)
	head.add_child(_btn("Fechar", close, 70))
	# corrida
	_row([
		_btn("Vencer este trecho", _win_level),
		_btn("God liga/desliga", func() -> void: _cmd("god")),
		_btn("Encher combustível", func() -> void: _cmd("combustivel")),
	])
	var go := HBoxContainer.new()
	go.add_theme_constant_override("separation", 4)
	_body.add_child(go)
	var lbl := Label.new()
	lbl.text = "Trecho"
	go.add_child(lbl)
	_stretch = SpinBox.new()
	_stretch.min_value = 1
	_stretch.max_value = PhaseDefs.ORDER.size()
	_stretch.custom_minimum_size = Vector2(70, 20)
	go.add_child(_stretch)
	go.add_child(_btn("Jogar trecho", _play_stretch, 110))
	go.add_child(_btn("Liberar até ele", _unlock_to_stretch, 110))
	# campanha
	_row([
		_btn("Liberar tudo", func() -> void: _cmd("desbloquear_tudo")),
		_btn("Todos os arquivos", func() -> void: _cmd("arquivos")),
		_btn("Todos os veículos", _all_cars),
	])
	_row([
		_btn("+1000 sucata", _add_scrap),
		_btn("Resgatar todos", _rescue_all),
		_btn("Zerar progresso", _reset_progress),
	])
	# upgrades do veículo atual
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 4)
	_body.add_child(vrow)
	vrow.add_child(_btn("Trocar veículo", _cycle_vehicle, 120))
	vrow.add_child(_btn("Tudo no máximo", func() -> void: _set_all_upgrades(UpgradeDefs.MAX_LEVEL), 130))
	vrow.add_child(_btn("Tudo zerado", func() -> void: _set_all_upgrades(0), 120))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	_body.add_child(grid)
	for slot: StringName in UpgradeDefs.SLOTS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		grid.add_child(line)
		var name_l := Label.new()
		name_l.custom_minimum_size = Vector2(150, 0)
		name_l.name = "Slot_" + String(slot)
		name_l.add_theme_font_size_override("font_size", 9)
		line.add_child(name_l)
		line.add_child(_btn("−", func() -> void: _bump(slot, -1), 26))
		line.add_child(_btn("+", func() -> void: _bump(slot, 1), 26))


func _btn(text: String, f: Callable, w: float = 180.0) -> Button:
	var b := UiTheme.button(text, f, w)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _row(buttons: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	_body.add_child(h)
	for b: Button in buttons:
		h.add_child(b)


func _refresh() -> void:
	var game := _game()
	if game == null or _panel == null:
		return
	var st: RefCounted = game.state
	_status.text = "  %s · trecho %d · sucata %d · arquivos %d · resgatados %d · god %s" % [
		st.vehicle, st.stretch, st.scrap, st.archives.size(), st.rescued.size(), "on" if game.god_mode else "off"]
	if game.level != null and is_instance_valid(game.level):
		_stretch.value = PhaseDefs.index_of(game.level.phase_id)
	else:
		_stretch.value = st.stretch
	for slot: StringName in UpgradeDefs.SLOTS:
		var l := _panel.find_child("Slot_" + String(slot), true, false) as Label
		if l != null:
			l.text = "%s  %d/%d" % [tr(UpgradeDefs.NAMES[slot]), st.level_of(st.vehicle, slot), UpgradeDefs.MAX_LEVEL]


## Salva e redesenha a tela atual depois de mexer no estado.
func _commit() -> void:
	var game := _game()
	if game == null:
		return
	game.save()
	var cur: Node = game.current
	if cur != null and is_instance_valid(cur) and cur.has_method("refresh"):
		cur.refresh()
	_refresh()


func _cmd(line: String) -> void:
	var game := _game()
	if game != null:
		game.run_console(line)
	_refresh()


func _win_level() -> void:
	var game := _game()
	if game == null or game.level == null or not is_instance_valid(game.level):
		return
	var lv: Node2D = game.level
	if lv.ended:
		return
	close()
	var x: float = lv.goal_x + 20.0
	lv.avatar.global_position = Vector2(x, lv.terrain.height_at(x) - 40.0)
	lv.avatar.linear_velocity = Vector2(80, 0)
	lv.avatar.angular_velocity = 0.0
	lv.avatar.rotation = 0.0


func _play_stretch() -> void:
	var game := _game()
	if game == null:
		return
	var n := int(_stretch.value)
	if n > int(game.state.stretch):
		game.state.set_stretch(n)
	game.save()
	close()
	get_tree().paused = false
	game.start_phase(PhaseDefs.id_at(n))


func _unlock_to_stretch() -> void:
	var game := _game()
	if game != null:
		game.state.set_stretch(int(_stretch.value))
	_commit()


func _all_cars() -> void:
	var game := _game()
	if game == null:
		return
	for k: StringName in RideProfiles.KINDS:
		if not String(k) in game.state.cars:
			game.state.cars.append(String(k))
	_commit()


func _add_scrap() -> void:
	var game := _game()
	if game != null:
		game.state.scrap += 1000
	_commit()


func _rescue_all() -> void:
	var game := _game()
	if game == null:
		return
	for id: String in PhaseDefs.survivor_ids():
		game.state.add_rescued(id)
	_commit()


func _reset_progress() -> void:
	var game := _game()
	if game == null:
		return
	close()
	get_tree().paused = false
	game._restart_campaign()
	_refresh()


func _cycle_vehicle() -> void:
	var game := _game()
	if game == null:
		return
	var st: RefCounted = game.state
	var i := RideProfiles.KINDS.find(StringName(st.vehicle))
	var next := String(RideProfiles.KINDS[(i + 1) % RideProfiles.KINDS.size()])
	if not next in st.cars:
		st.cars.append(next)
	st.set_vehicle(next)
	_commit()


func _bump(slot: StringName, d: int) -> void:
	var game := _game()
	if game == null:
		return
	var st: RefCounted = game.state
	st.levels_for(st.vehicle)[slot] = clampi(st.level_of(st.vehicle, slot) + d, 0, UpgradeDefs.MAX_LEVEL)
	_commit()


func _set_all_upgrades(v: int) -> void:
	var game := _game()
	if game == null:
		return
	var st: RefCounted = game.state
	for slot: StringName in UpgradeDefs.SLOTS:
		st.levels_for(st.vehicle)[slot] = v
	_commit()


## Número discreto que sobe e some a cada toque no ícone.
func _show_tap(from: Control, n: int) -> void:
	if from == null or not is_instance_valid(from):
		return
	var l := Label.new()
	l.text = str(n)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(P.SPORE_CYAN, 0.4))
	l.position = from.size * 0.5 - Vector2(6, 10)
	from.add_child(l)
	var t := l.create_tween()
	t.set_parallel()
	t.tween_property(l, "position:y", l.position.y - 24.0, 0.6)
	t.tween_property(l, "modulate:a", 0.0, 0.6)
	t.chain().tween_callback(l.queue_free)
