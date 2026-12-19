extends Node
## Autoload "Game": dono do estado da campanha e do fluxo de telas
## (Boot → Menu → cartela "Dia 0" → Garagem ⇄ trecho da subida → Resumo →
## cartela do trecho seguinte … → portão do Setor 4 → final).

const CampaignState := preload("res://core/campaign_state.gd")
const SaveSystem := preload("res://core/save_system.gd")
const InputSetup := preload("res://core/input_setup.gd")
const ConsoleCommands := preload("res://core/console_commands.gd")
const LevelScript := preload("res://game/level.gd")
const MainMenu := preload("res://ui/main_menu.gd")
const Garage := preload("res://ui/garage.gd")
const StoryCard := preload("res://ui/story_card.gd")
const RunSummary := preload("res://ui/run_summary.gd")
const SettingsMenu := preload("res://ui/settings_menu.gd")
const PauseMenu := preload("res://ui/pause_menu.gd")
const AboutScreen := preload("res://ui/about.gd")
const ArchiveScreen := preload("res://ui/archive_screen.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")
const Archives := preload("res://core/archives.gd")

const LOCALES := ["pt_BR", "en", "es"]
## Sucata extra ao vencer um trecho pela primeira vez (× número do trecho).
const STRETCH_BONUS := 250

var state: RefCounted
var save_path := SaveSystem.DEFAULT_PATH
var autosave := true
var god_mode := false
var current: Node
var level: Node2D
var last_result: Dictionary = {}
## trecho escolhido na garagem (id de PhaseDefs.ORDER)
var selected_stretch := "1"
var _pause_menu: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.register()
	# O botão Voltar do Android pausa/volta em vez de fechar o jogo.
	get_tree().set_quit_on_go_back(false)
	state = SaveSystem.load_state(save_path)
	apply_settings()


## Relatório de desempenho no logcat (só APK de depuração no Android):
## a cada 2 s, FPS médio e pior quadro.
var _perf_t := 0.0
var _perf_n := 0
var _perf_worst := 0.0


func _process(delta: float) -> void:
	if not (OS.is_debug_build() and OS.has_feature("android")):
		return
	_perf_t += delta
	_perf_n += 1
	_perf_worst = maxf(_perf_worst, delta)
	if _perf_t >= 2.0:
		print("PERF fps=%.1f worst=%.0fms draws=%d objs=%d nodes=%d" % [
			_perf_n / _perf_t, _perf_worst * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		_perf_t = 0.0
		_perf_n = 0
		_perf_worst = 0.0


## Troca o estado por um novo (testes e "novo jogo").
func reset_state(path: String = save_path) -> void:
	save_path = path
	state = CampaignState.new()


func save() -> void:
	if autosave:
		SaveSystem.save(state, save_path)


func has_progress() -> bool:
	return state.intro_seen or state.runs > 0


func apply_settings() -> void:
	var s: Dictionary = state.settings
	TranslationServer.set_locale(resolve_locale(str(s.get("locale", "auto"))))
	var win := get_window()
	if win != null:
		if s.get("resolution", "leve") == "nitida":
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		else:
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	preload("res://audio/sfx.gd").ensure_buses()
	AudioServer.set_bus_volume_db(0, 0.0)
	AudioServer.set_bus_mute(0, not bool(s.get("sound", true)))
	for pair in [["Efeitos", "volume", 0.8], ["Musica", "music", 0.6]]:
		var idx := AudioServer.get_bus_index(pair[0])
		var vol := clampf(float(s.get(pair[1], pair[2])), 0.0, 1.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(vol, 0.0001)))
		AudioServer.set_bus_mute(idx, vol <= 0.001)


## "auto" vira o idioma do sistema quando o jogo tem tradução; senão português.
static func resolve_locale(code: String) -> String:
	if code != "auto":
		return code
	var lang := OS.get_locale_language()
	if lang == "pt":
		return "pt_BR"
	return lang if lang in LOCALES else "en"


func touch_controls_enabled() -> bool:
	match str(state.settings.get("touch", "auto")):
		"on":
			return true
		"off":
			return false
	return DisplayServer.is_touchscreen_available()


func vibrate(ms: int) -> void:
	if bool(state.settings.get("vibration", true)) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


# ------------------------------------------------------------ telas

func set_screen(node: Node) -> void:
	get_tree().paused = false
	_close_pause()
	if current != null and is_instance_valid(current):
		current.queue_free()
	var cs := get_tree().current_scene
	if cs != null and cs != current and is_instance_valid(cs) and cs != node:
		cs.queue_free()
	level = node if node is Node2D and node.has_signal("finished") else null
	current = node
	get_tree().root.add_child(node)
	get_tree().current_scene = node
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		if level != null:
			sfx.start_wind()
		else:
			sfx.stop_wind()


func goto_menu() -> void:
	set_screen(MainMenu.new())


func goto_settings() -> void:
	set_screen(SettingsMenu.new())


## Sobre abre por cima da tela atual (Configurações, no menu ou na pausa).
func open_about() -> CanvasLayer:
	var about := AboutScreen.new()
	get_tree().root.add_child(about)
	return about


func goto_garage() -> void:
	set_screen(Garage.new())


func show_card(title: String, body: String, next: Callable) -> void:
	var card := StoryCard.new()
	card.setup(title, body, next)
	set_screen(card)


func start_game() -> void:
	if state.intro_seen:
		goto_garage()
	else:
		show_card(tr("Dia 0"),
			tr("Os esporos chegaram à cidade.") + "\n"
			+ tr("Kaelen Vance foge num carro velho tirado da oficina.") + "\n"
			+ tr("O rádio chia: 4625 kHz... Monte Kholodny... Setor 4.") + "\n\n"
			+ tr("Use a sucata para melhorar o carro e suba a serra."), _after_intro)


func _after_intro() -> void:
	state.intro_seen = true
	save()
	goto_garage()


func start_phase(id: String) -> void:
	var lv := LevelScript.new()
	lv.setup(id, state.levels_for(CampaignState.VEHICLE), state.settings)
	lv.god = god_mode
	lv.finished.connect(_on_level_finished)
	set_screen(lv)


## Correr! da garagem: o trecho escolhido (o mais alto liberado por padrão).
func start_run() -> void:
	start_phase(selected_id())


func selected_id() -> String:
	var n := clampi(PhaseDefs.index_of(selected_stretch), 1, state.stretch)
	selected_stretch = PhaseDefs.id_at(n)
	return selected_stretch


## Anda pela lista de trechos liberados na garagem (+1 / -1).
func cycle_stretch(step: int) -> void:
	var n := PhaseDefs.index_of(selected_id()) + step
	selected_stretch = PhaseDefs.id_at(clampi(n, 1, state.stretch))


func goto_archive() -> void:
	set_screen(ArchiveScreen.new())


func restart_level() -> void:
	if level != null:
		start_phase(level.phase_id)


func _on_level_finished(result: Dictionary) -> void:
	last_result = result
	var reward: int = state.record_run(float(result["distance_m"]), int(result["kills"]), int(result["crates"]))
	var id := str(result.get("phase", "1"))
	state.record_best(id, float(result["distance_m"]))
	var found: Array = []
	for a in result.get("archives", []):
		if state.add_archive(str(a)):
			found.append(str(a))
	result["new_archives"] = found
	var complete: bool = result["outcome"] == "complete"
	result["unlocked"] = complete and state.complete_stretch(PhaseDefs.index_of(id))
	# prêmio de chegada na primeira vez que vence o trecho
	if result["unlocked"]:
		var bonus: int = STRETCH_BONUS * PhaseDefs.index_of(id)
		state.scrap += bonus
		reward += bonus
		result["bonus"] = bonus
	save()
	var summary := RunSummary.new()
	summary.setup(result, reward, complete)
	set_screen(summary)


## Depois do resumo: trecho vencido mostra a cartela do caminho seguinte (ou o
## final, no portão do Setor 4); tentativa comum volta à garagem.
func after_summary(stretch_complete: bool) -> void:
	var id := str(last_result.get("phase", "1"))
	if not stretch_complete:
		goto_garage()
		return
	if PhaseDefs.is_final(id):
		show_ending()
		return
	var n := PhaseDefs.index_of(id)
	selected_stretch = PhaseDefs.id_at(n + 1)
	var next := PhaseDefs.get_phase(selected_stretch)
	show_card(tr(next["title"]), tr(PhaseDefs.get_phase(id)["story"]) + "\n\n" + tr("Próximo trecho: %s") % tr(next["title"]), goto_garage)


## Final pelo número de Arquivos Soviéticos (CANON.md §3).
func show_ending() -> void:
	var n: int = state.archives.size()
	var body: String
	var title: String
	if n >= Archives.TRUE_ENDING_AT:
		title = tr("Final: A Primeira Esperança")
		body = tr("Com o código do cofre das fitas, Kaelen abre o Setor 4 e religa o gerador.") + "\n" \
			+ tr("Os dados do marcador K vão para o ar em 4625 kHz, para quem ainda estiver ouvindo.") + "\n" \
			+ tr("Lá fora, a primeira tempestade começa a encher o vale.")
	else:
		title = tr("Final: Os Discos")
		body = tr("Sem o código do cofre, Kaelen arranca os discos dos escombros do Setor 4 e foge.") + "\n" \
			+ tr("As primeiras chuvas isolam a montanha. Os dados vão com ele, sem ninguém para ouvir.") + "\n" \
			+ tr("Com 20 Arquivos Soviéticos, o rádio teria contado o resto.")
	body += "\n\n" + tr("Arquivos Soviéticos: %d de %d") % [n, Archives.LIST.size()]
	show_card(title, body, _after_ending)


func _after_ending() -> void:
	show_card(tr("Continua em DEAD PEAK: Rising Tide"), tr("Obrigado por jogar.") + "\n" \
		+ tr("Todos os trechos ficam liberados na garagem para buscar os arquivos que faltam.") + "\n\n" \
		+ tr("IGNF LAB"), goto_garage)


# ------------------------------------------------------------ pausa

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


## Voltar do Android (e Esc fora das fases): fecha o que estiver por cima.
func go_back() -> void:
	for n in get_tree().root.get_children():
		if n is CanvasLayer and n.has_method("close") and n.get_script() == AboutScreen:
			n.close()
			return
	if _pause_menu != null and is_instance_valid(_pause_menu) and _pause_menu.has_method("go_back"):
		_pause_menu.go_back()
		return
	if level != null:
		toggle_pause()
	elif current is MainMenu:
		get_tree().quit()
	elif current != null and current.has_method("go_back"):
		current.go_back()
	else:
		goto_menu()


func _unhandled_input(event: InputEvent) -> void:
	if level != null and event.is_action_pressed("pausa"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	if level == null:
		return
	if get_tree().paused:
		get_tree().paused = false
		_close_pause()
	else:
		get_tree().paused = true
		_pause_menu = PauseMenu.new()
		get_tree().root.add_child(_pause_menu)


func _close_pause() -> void:
	if _pause_menu != null and is_instance_valid(_pause_menu):
		_pause_menu.queue_free()
	_pause_menu = null


# ------------------------------------------------------------ console

func run_console(line: String) -> String:
	var out := ConsoleCommands.execute(line, state, self)
	save()
	if current != null and is_instance_valid(current) and current.has_method("refresh"):
		current.refresh()
	return out


func set_god(on: bool) -> void:
	god_mode = on
	if level != null:
		level.set_god(on)


func refill_fuel() -> void:
	if level != null:
		level.refill_fuel()


func goto_stretch(n: int) -> void:
	selected_stretch = PhaseDefs.id_at(n)
	goto_garage()

