extends Node
## Autoload "Game": dono do estado da campanha e do fluxo de telas
## (Boot → Menu → Prólogo 0.1–0.4 → Oficina → Garagem ⇄ Ato I → Resumo).

const CampaignState := preload("res://core/campaign_state.gd")
const SaveSystem := preload("res://core/save_system.gd")
const InputSetup := preload("res://core/input_setup.gd")
const ConsoleCommands := preload("res://core/console_commands.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")
const LevelScript := preload("res://game/level.gd")
const MainMenu := preload("res://ui/main_menu.gd")
const Garage := preload("res://ui/garage.gd")
const StoryCard := preload("res://ui/story_card.gd")
const RunSummary := preload("res://ui/run_summary.gd")
const SettingsMenu := preload("res://ui/settings_menu.gd")
const PauseMenu := preload("res://ui/pause_menu.gd")

var state: RefCounted
var save_path := SaveSystem.DEFAULT_PATH
var autosave := true
var god_mode := false
var current: Node
var level: Node2D
var last_result: Dictionary = {}
var _pause_menu: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.register()
	state = SaveSystem.load_state(save_path)
	apply_settings()


## Troca o estado por um novo (testes e "novo jogo").
func reset_state(path: String = save_path) -> void:
	save_path = path
	state = CampaignState.new()


func save() -> void:
	if autosave:
		SaveSystem.save(state, save_path)


func has_progress() -> bool:
	return state.prologue_phase > 0 or state.runs > 0


func apply_settings() -> void:
	var s: Dictionary = state.settings
	TranslationServer.set_locale(s.get("locale", "pt_BR"))
	var win := get_window()
	if win != null:
		if s.get("resolution", "leve") == "nitida":
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		else:
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	var vol := clampf(float(s.get("volume", 0.8)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
	AudioServer.set_bus_mute(0, vol <= 0.001)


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


func goto_garage() -> void:
	set_screen(Garage.new())


func show_card(title: String, body: String, next: Callable) -> void:
	var card := StoryCard.new()
	card.setup(title, body, next)
	set_screen(card)


func start_game() -> void:
	if state.is_prologue_done():
		goto_garage()
	else:
		_intro_phase(state.current_phase_id())


func _intro_phase(id: String) -> void:
	var p := PhaseDefs.get_phase(id)
	var body := tr(p["subtitle"])
	if id == "0.1":
		body = tr("Dia 0. Os esporos chegaram à cidade.") + "\n" + tr("Kaelen Vance precisa sair antes que a rua feche.") + "\n\n" + body
	show_card(tr(p["title"]), body, start_phase.bind(id))


func start_phase(id: String) -> void:
	var lv := LevelScript.new()
	lv.setup(id, state.levels_for("moto"), state.settings)
	lv.god = god_mode
	lv.finished.connect(_on_level_finished)
	set_screen(lv)


func start_act_run() -> void:
	start_phase(str(state.act) if state.act == 1 else "1")


func restart_level() -> void:
	if level != null:
		start_phase(level.phase_id)


func _on_level_finished(result: Dictionary) -> void:
	last_result = result
	var id: String = result["phase"]
	var outcome: String = result["outcome"]
	if id.begins_with("0."):
		if outcome == "complete":
			state.complete_prologue_phase()
			save()
			if state.is_prologue_done():
				show_card(tr("A Oficina"),
					tr("Entre ferramentas enferrujadas, uma moto velha ainda pega no tranco.") + "\n"
					+ tr("O rádio chia: 4625 kHz... Monte Kholodny... Setor 4.") + "\n\n"
					+ tr("Use a sucata para melhorar a moto e suba a serra."), goto_garage)
			else:
				_intro_phase(state.current_phase_id())
		else:
			start_phase(id)
		return
	var reward: int = state.record_run(float(result["distance_m"]), int(result["kills"]), int(result["crates"]))
	save()
	var summary := RunSummary.new()
	summary.setup(result, reward, outcome == "complete")
	set_screen(summary)


func after_summary(act_complete: bool) -> void:
	if act_complete:
		show_card(tr("Ato I concluído"), tr("Fim do vertical slice.") + "\n" + tr("A Serra Esporulada espera no Marco 2."), goto_garage)
	else:
		goto_garage()


# ------------------------------------------------------------ pausa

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


func goto_act(_n: int) -> void:
	goto_garage()


func goto_phase(i: int) -> void:
	start_phase(CampaignState.PROLOGUE_PHASES[i])
