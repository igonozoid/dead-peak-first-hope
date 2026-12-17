extends SceneTree
## Suíte headless do DEAD PEAK: First Hope.
## Rodar (na raiz do repositório):
##   godot --headless --path app -s tests/test_runner.gd
## Termina com "RESULT: ALL PASS" (código de saída 0) ou "RESULT: N FAIL(S)" (1).
## Não toca no save do jogador: usa user://test_save.json e autosave desligado.

const Balance := preload("res://core/balance.gd")
const UpgradeDefs := preload("res://core/upgrade_defs.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")
const CampaignState := preload("res://core/campaign_state.gd")
const SaveSystem := preload("res://core/save_system.gd")
const ConsoleCommands := preload("res://core/console_commands.gd")
const InputSetup := preload("res://core/input_setup.gd")
const TerrainGen := preload("res://game/terrain_gen.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")
const Painter := preload("res://gfx/vehicle_painter.gd")
const EngineSynth := preload("res://audio/engine_synth.gd")

const TEST_SAVE := "user://test_save.json"

var fails := 0
var passes := 0
var catcher := ErrorCatcher.new()
var game: Node
var _section := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(catcher)
	game = root.get_node("Game")
	game.autosave = false
	game.reset_state(TEST_SAVE)
	# 8x mais rápido que o tempo real mantendo o passo de física do jogo (1/60 s):
	# 480 ticks por segundo real, cada um com delta escalado de volta para 1/60.
	Engine.max_physics_steps_per_frame = 32
	Engine.physics_ticks_per_second = 480
	Engine.time_scale = 8.0
	_test_balance()
	_test_upgrades()
	_test_profiles()
	_test_input()
	_test_campaign()
	_test_save()
	_test_console()
	_test_terrain()
	_test_painter()
	_test_i18n()
	_test_audio()
	await _test_car_physics()
	await _test_ramps_holding_throttle()
	await _test_autopilot()
	await _test_car_run()
	await _test_garage()
	await _test_hud_and_console_ui()
	await _test_flow()
	await _test_touch()
	await _test_settings_and_about()
	SaveSystem.erase(TEST_SAVE)
	section("erros de script")
	check(catcher.script_errors.is_empty(), "nenhum erro de script durante a suíte (%d)" % catcher.script_errors.size())
	for e in catcher.script_errors.slice(0, 10):
		print("  ", e)
	print("")
	print("%d checagens, %d falhas" % [passes + fails, fails])
	print("RESULT: " + ("ALL PASS" if fails == 0 else "%d FAIL(S)" % fails))
	quit(0 if fails == 0 else 1)


## Conta erros de script/engine (não os avisos esperados) como falhas.
class ErrorCatcher extends Logger:
	var script_errors: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		if (code + rationale).contains("Parse JSON failed"):
			return  # teste do save corrompido
		_mutex.lock()
		script_errors.append("%s:%d %s %s %s" % [file, line, function, code, rationale])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


func section(name: String) -> void:
	_section = name
	print("--- " + name)


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("PASS " + label)
	else:
		fails += 1
		print("FAIL [%s] %s" % [_section, label])


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func clear_screen() -> void:
	InputSetup.release_all()
	paused = false
	if game.current != null and is_instance_valid(game.current):
		game.current.queue_free()
		game.current = null
		game.level = null
	await frames(2)


# ------------------------------------------------------------ núcleo puro

func _test_balance() -> void:
	section("economia")
	check(Balance.run_reward(0, 0, 0) == 0, "corrida vazia não rende sucata")
	check(Balance.run_reward(100.0, 2, 1) == 50 + 12 + 15, "100 m + 2 abates + 1 caixa = 77")
	check(Balance.run_reward(-50.0, -1, -1) == 0, "valores negativos não geram sucata")
	check(is_equal_approx(Balance.to_kmh(100.0), 36.0), "100 px/s = 36 km/h")
	var first_run := Balance.run_reward(250.0, 8, 2)
	check(first_run >= UpgradeDefs.cost(&"pneus", 1), "primeira corrida típica paga ao menos um upgrade (%d)" % first_run)


func _test_upgrades() -> void:
	section("upgrades")
	check(UpgradeDefs.SLOTS.size() == 7, "existem 7 categorias de upgrade")
	check(UpgradeDefs.cost(&"motor", 1) == 120, "motor nível 1 custa 120")
	check(UpgradeDefs.cost(&"motor", 0) == -1 and UpgradeDefs.cost(&"motor", 5) == -1, "níveis fora do intervalo custam -1")
	check(UpgradeDefs.cost(&"inexistente", 1) == -1, "slot inválido custa -1")
	var mono := true
	for s in UpgradeDefs.SLOTS:
		check(UpgradeDefs.NAMES.has(s) and UpgradeDefs.DESCRIPTIONS.has(s), "slot %s tem nome e descrição" % s)
		for l in range(2, UpgradeDefs.MAX_LEVEL + 1):
			if UpgradeDefs.cost(s, l) <= UpgradeDefs.cost(s, l - 1) or UpgradeDefs.cost(s, l) % 5 != 0:
				mono = false
	check(mono, "custos crescem a cada nível e são múltiplos de 5")
	var full := UpgradeDefs.empty_levels()
	for s in UpgradeDefs.SLOTS:
		full[s] = UpgradeDefs.MAX_LEVEL
	check(UpgradeDefs.total_spent(full) > 5000, "garagem completa custa mais de 5000 (%d)" % UpgradeDefs.total_spent(full))


func _test_profiles() -> void:
	section("perfil do carro")
	check(RideProfiles.KINDS == [RideProfiles.CARRO], "o carro é o único veículo")
	var lv := UpgradeDefs.empty_levels()
	var base := RideProfiles.build(RideProfiles.CARRO, lv)
	check(base["kind"] == RideProfiles.CARRO and float(base["ride_height"]) > float(base["wheel_radius"]), "perfil do carro válido")
	check(float(base["wheelbase"]) >= 40.0 and float(base["wheel_radius"]) >= 8.0, "carro: entre-eixos longo (%.0f px) e rodas de %.0f px" % [base["wheelbase"], base["wheel_radius"]])
	check(float(base["air_assist"]) > 1.5, "assistência de pouso mais forte que a da moto (%.1f > 1.5)" % base["air_assist"])
	var effects := {&"motor": "max_speed", &"transmissao": "drive_force", &"pneus": "grip", &"tanque": "fuel",
		&"grade": "armor", &"propulsor": "boost", &"arma": "gun_rate"}
	for s: StringName in effects:
		var up := lv.duplicate()
		up[s] = 2
		var p := RideProfiles.build(RideProfiles.CARRO, up)
		check(float(p[effects[s]]) > float(base[effects[s]]), "upgrade %s melhora %s" % [s, effects[s]])
	check(float(RideProfiles.build(RideProfiles.CARRO, {&"pneus": 3})["wheel_radius"]) > float(base["wheel_radius"]), "pneus maiores com upgrade")
	check(float(base["boost"]) == 0.0 and float(base["gun_rate"]) == 0.0, "carro de fábrica sem propulsor nem arma")


func _test_input() -> void:
	section("só 3 comandos de jogo")
	var actions: Array = InputSetup.ACTIONS.keys()
	actions.sort()
	check(actions == ["acelerar", "frear", "pausa", "propulsor"], "ações: frente, trás, propulsor e pausa (%s)" % str(actions))
	check(InputSetup.GAME_ACTIONS == ["acelerar", "frear", "propulsor"], "3 ações de jogo")
	check(not InputMap.has_action("cima") and not InputMap.has_action("baixo"), "sem ações cima/baixo (inclinar por tecla)")
	for a: String in InputSetup.GAME_ACTIONS:
		var keys := 0
		var pads := 0
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				keys += 1
			elif ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				pads += 1
		check(keys >= 2 and pads >= 1, "%s tem teclado (%d) e gamepad (%d)" % [a, keys, pads])


func _test_campaign() -> void:
	section("campanha")
	var s := CampaignState.new()
	check(not s.intro_seen and s.upgrades.keys() == ["carro"], "novo jogo: cartela de abertura pendente e garagem do carro")
	check(not s.buy("carro", &"motor"), "sem sucata não compra")
	s.scrap = 1000
	check(s.buy("carro", &"motor") and s.level_of("carro", &"motor") == 1 and s.scrap == 880, "compra motor 1 por 120")
	check(not s.buy("carro", &"xyz"), "slot inválido não compra")
	s.scrap = 100000
	for i in 10:
		s.buy("carro", &"motor")
	check(s.level_of("carro", &"motor") == UpgradeDefs.MAX_LEVEL, "nível para no máximo")
	check(s.next_cost("carro", &"motor") == -1 and not s.can_buy("carro", &"motor"), "nível máximo não tem próximo custo")
	var before := s.scrap
	var reward := s.record_run(200.0, 5, 1)
	check(reward == 100 + 30 + 15 and s.scrap == before + reward and s.runs == 1 and s.best_distance_m == 200.0, "registra corrida e soma sucata")
	s.set_act(9)
	check(s.act == CampaignState.MAX_ACT, "ato limitado a 3")


func _test_save() -> void:
	section("save")
	var s := CampaignState.new()
	s.scrap = 321
	s.intro_seen = true
	s.upgrades["carro"][&"grade"] = 3
	s.settings["locale"] = "es"
	var d := s.to_dict()
	check(not d.has("prologue_phase") and int(d["version"]) == CampaignState.SAVE_VERSION, "save novo sem prólogo (versão %d)" % d["version"])
	var r: RefCounted = CampaignState.from_dict(JSON.parse_string(JSON.stringify(d)))
	check(r.scrap == 321 and r.intro_seen and r.level_of("carro", &"grade") == 3 and r.settings["locale"] == "es",
		"to_dict/from_dict preserva o estado via JSON")
	check(SaveSystem.save(s, TEST_SAVE) and SaveSystem.exists(TEST_SAVE), "salva em arquivo")
	var loaded: RefCounted = SaveSystem.load_state(TEST_SAVE)
	check(loaded.scrap == 321 and loaded.level_of("carro", &"grade") == 3, "carrega do arquivo")
	# save antigo (versão 1, com prólogo a pé e upgrades da moto)
	var errors_before := catcher.script_errors.size()
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "scrap": 75, "prologue_phase": 2, "act": 1,
		"upgrades": {"moto": {"motor": 2, "grade": 1, "propulsor": 1}}, "runs": 0, "settings": {"locale": "en"}}))
	f.close()
	var old: RefCounted = SaveSystem.load_state(TEST_SAVE)
	check(catcher.script_errors.size() == errors_before and old.scrap == 75 and old.settings["locale"] == "en", "save antigo com prologue_phase carrega sem erro")
	check(old.intro_seen, "quem já tinha começado o prólogo não vê a cartela de novo")
	check(old.level_of("carro", &"motor") == 2 and old.level_of("carro", &"propulsor") == 1 and not old.upgrades.has("moto"),
		"upgrades da moto passam para o carro")
	var fresh_v1: RefCounted = CampaignState.from_dict({"version": 1, "prologue_phase": 0, "runs": 0})
	check(not fresh_v1.intro_seen, "save antigo sem progresso ainda mostra a cartela")
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{isto não é json")
	f.close()
	var fresh: RefCounted = SaveSystem.load_state(TEST_SAVE)
	check(fresh.scrap == 0 and not fresh.intro_seen, "save corrompido vira jogo novo")
	var hacked: RefCounted = CampaignState.from_dict({"scrap": -50, "upgrades": {"carro": {"motor": 99}, "moto": 3}})
	check(hacked.scrap == 0 and hacked.level_of("carro", &"motor") == 4, "valores absurdos são limitados")
	SaveSystem.erase(TEST_SAVE)
	check(not SaveSystem.exists(TEST_SAVE), "apaga o save de teste")


class FakeHost extends RefCounted:
	var god_mode := false
	var refilled := 0
	var act_goto := 0

	func set_god(on: bool) -> void:
		god_mode = on

	func refill_fuel() -> void:
		refilled += 1

	func goto_act(n: int) -> void:
		act_goto = n


func _test_console() -> void:
	section("comandos do console")
	var s := CampaignState.new()
	var h := FakeHost.new()
	check(ConsoleCommands.execute("ajuda", s, h).contains("desbloquear_tudo"), "ajuda lista os comandos")
	ConsoleCommands.execute("god", s, h)
	check(h.god_mode, "god liga")
	ConsoleCommands.execute("god", s, h)
	check(not h.god_mode, "god desliga")
	ConsoleCommands.execute("combustivel", s, h)
	check(h.refilled == 1, "combustivel reabastece")
	ConsoleCommands.execute("sucata 777", s, h)
	check(s.scrap == 777, "sucata N define a sucata")
	check(ConsoleCommands.execute("sucata abc", s, h).begins_with("uso"), "sucata sem número mostra uso")
	ConsoleCommands.execute("ato 2", s, h)
	check(s.act == 2 and h.act_goto == 2 and s.intro_seen, "ato N muda o ato e pula a abertura")
	check(ConsoleCommands.execute("ato 7", s, h).begins_with("uso") and s.act == 2, "ato inválido é recusado")
	check(ConsoleCommands.execute("fase 0.3", s, h).contains("desconhecido"), "comando fase (prólogo) não existe mais")
	ConsoleCommands.execute("desbloquear_tudo", s, h)
	check(s.unlocked_all and s.intro_seen, "desbloquear_tudo")
	check(ConsoleCommands.execute("voar", s, h).contains("desconhecido"), "comando desconhecido avisa")
	check(ConsoleCommands.execute("   ", s, h) == "", "linha vazia não faz nada")
	check(ConsoleCommands.execute("SUCATA 5", s, null).contains("5") and s.scrap == 5, "funciona sem host e sem diferenciar maiúsculas")


func _test_terrain() -> void:
	section("terreno procedural")
	var cfg := {"length_px": 3000.0, "slope": 0.1, "amp": 20.0, "ramps": 3}
	var a := TerrainGen.generate(42, cfg)
	var b := TerrainGen.generate(42, cfg)
	var c := TerrainGen.generate(43, cfg)
	check(a["points"] == b["points"], "mesma semente gera o mesmo terreno")
	check(a["points"] != c["points"], "semente diferente gera outro terreno")
	var pts: PackedVector2Array = a["points"]
	check(pts.size() == int(ceil(3000.0 / TerrainGen.STEP)) + 1, "quantidade de pontos correta")
	var spaced := true
	for i in range(1, pts.size()):
		if not is_equal_approx(pts[i].x - pts[i - 1].x, TerrainGen.STEP):
			spaced = false
	check(spaced, "pontos espaçados de STEP")
	check(pts[0].y == pts[5].y, "início plano para o nascimento")
	check(pts[pts.size() - 1].y < pts[0].y - 200.0, "terreno inclinado sobe a montanha")
	check((a["ramps"] as PackedFloat32Array).size() == 3, "3 rampas geradas")
	check(is_equal_approx(TerrainGen.height_at(pts, 8.0), lerpf(pts[0].y, pts[1].y, 0.5)), "height_at interpola")
	check(TerrainGen.height_at(pts, -100.0) == pts[0].y and TerrainGen.height_at(pts, 1e6) == pts[pts.size() - 1].y, "height_at limita nas bordas")
	check(TerrainGen.normal_at(pts, 10.0).y < -0.9, "normal aponta para cima no plano")
	for id in PhaseDefs.PHASES:
		var r := TerrainGen.generate(int(PhaseDefs.PHASES[id]["seed"]), PhaseDefs.terrain_config(id))
		var worst := TerrainGen.max_step_delta(r)
		check(worst < TerrainGen.STEP * 0.8, "fase %s sem degraus impossíveis (%.1f px)" % [id, worst])


func _test_painter() -> void:
	section("visual do carro por upgrades")
	var lv := UpgradeDefs.empty_levels()
	var ids := func(levels: Dictionary) -> Array:
		return Painter.car_parts(levels).map(func(p: Dictionary) -> String: return "%s%d" % [p["id"], p["level"]])
	var base: Array = ids.call(lv)
	check(not base.has("grade1") and not base.has("arma1") and not base.has("propulsor1"), "carro de fábrica sem grade, arma e propulsor")
	for s in UpgradeDefs.SLOTS:
		var up := lv.duplicate()
		up[s] = 1
		check(ids.call(up) != base, "upgrade %s muda o desenho" % s)


func _test_i18n() -> void:
	section("traduções .po")
	var keys := _po_keys("res://i18n/pt_BR.po")
	check(keys.size() > 50, "pt_BR.po tem %d textos" % keys.size())
	for lang in ["en", "es"]:
		var other := _po_entries("res://i18n/%s.po" % lang)
		var missing := 0
		for k in keys:
			if not other.has(k) or other[k] == "":
				missing += 1
		check(missing == 0, "%s.po traduz todos os textos (%d faltando)" % [lang, missing])
	var old := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	check(TranslationServer.translate("Motor") == "Engine", "inglês: Motor -> Engine")
	TranslationServer.set_locale("es")
	check(TranslationServer.translate("Garagem") == "Garaje", "espanhol: Garagem -> Garaje")
	TranslationServer.set_locale("pt_BR")
	check(TranslationServer.translate("Garagem") == "Garagem", "pt_BR é o idioma-fonte")
	TranslationServer.set_locale(old)
	# todo tr("...") do código precisa estar no .po
	var untranslated := 0
	var re := RegEx.create_from_string('tr\\("((?:[^"\\\\]|\\\\.)*)"\\)')
	for path in _gd_files("res://"):
		if path.begins_with("res://tests") or path.begins_with("res://tools"):
			continue
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			var k := m.get_string(1).replace("\\n", "\n")
			if not keys.has(k):
				untranslated += 1
				print("  sem .po: ", k)
	check(untranslated == 0, "todo tr() do código está nos .po (rode tools/i18n.py)")
	# e nenhum texto dos .po sobra sem uso no código (chaves órfãs)
	var src := ""
	for path in _gd_files("res://"):
		if not (path.begins_with("res://tests") or path.begins_with("res://tools")):
			src += FileAccess.get_file_as_string(path)
	var orphans := 0
	for k: String in keys:
		if not src.contains(k.replace("\n", "\\n")):
			orphans += 1
			print("  órfã: ", k)
	check(orphans == 0, "nenhuma chave órfã nos .po (%d)" % orphans)


func _po_entries(path: String) -> Dictionary:
	var out := {}
	var id := ""
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("msgid \""):
			id = line.substr(7, line.length() - 8).replace("\\n", "\n").replace("\\\"", "\"")
		elif line.begins_with("msgstr \"") and id != "":
			out[id] = line.substr(8, line.length() - 9)
			id = ""
	return out


func _po_keys(path: String) -> Array:
	return _po_entries(path).keys()


func _gd_files(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			out.append_array(_gd_files(dir.path_join(d)))
	return out


func _test_audio() -> void:
	section("áudio procedural")
	var sfx := root.get_node("Sfx")
	for s in ["thud", "splat", "crash", "crate", "gun", "buy", "click", "vento"]:
		check(sfx.has_sound(s), "som sintetizado: " + s)
	var eng := EngineSynth.new()
	var peak_idle := 0.0
	var peak_full := 0.0
	for i in 2000:
		peak_idle = maxf(peak_idle, absf(eng.sample(900.0, 0.0, true, 0.0)))
	for i in 2000:
		peak_full = maxf(peak_full, absf(eng.sample(7000.0, 1.0, true, 0.0)))
	check(peak_full > peak_idle and peak_full <= 1.0, "motor ronca mais alto acelerando (%.2f > %.2f)" % [peak_full, peak_idle])
	var zero_crossings := func(rpm: float) -> int:
		var e := EngineSynth.new()
		var prev := 0.0
		var n := 0
		for i in 4410:
			var v := e.sample(rpm, 0.0, true, 0.0)
			if prev < 0.0 and v >= 0.0:
				n += 1
			prev = v
		e.free()
		return n
	check(zero_crossings.call(6000.0) > zero_crossings.call(1500.0), "frequência do ronco sobe com o RPM")
	eng.free()


# ------------------------------------------------------------ cenas

func load_level(id: String, levels: Dictionary = {}) -> Node2D:
	await clear_screen()
	var lv: Node2D = load("res://game/level.gd").new()
	lv.setup(id, levels, {"gore": true})
	root.add_child(lv)
	game.current = lv
	game.level = lv
	await frames(30)
	return lv


## Coloca o carro parado no ar, alto o bastante para ~1 s de queda.
func _launch(v: RigidBody2D, lv: Node2D, height: float = 500.0) -> void:
	var x: float = v.global_position.x
	v.global_position = Vector2(x, lv.terrain.height_at(x) - height)
	v.linear_velocity = Vector2(60, 0)
	v.angular_velocity = 0.0
	v.rotation = 0.0
	await frames(3)


func _test_car_physics() -> void:
	section("física do carro")
	var lv := await load_level("1")
	var v: RigidBody2D = lv.avatar
	check(v.kind == RideProfiles.CARRO, "Ato I usa o carro")
	await frames(30)
	check(v.wheel_contact[0] and v.wheel_contact[1], "assenta com as 4 rodas (2 eixos)")
	var gap: float = lv.terrain.height_at(v.global_position.x) - v.global_position.y
	check(gap > float(v.profile["wheel_radius"]) and gap < float(v.profile["ride_height"]) + 4.0,
		"suspensão sustenta a carroceria (%.1f px acima do chão)" % gap)
	await frames(180)
	check(absf(v.rotation) < 0.1 and not v.is_crashed and v.wheel_contact[0] and v.wheel_contact[1],
		"parado 3 s não capota nem tomba (%.2f rad)" % v.rotation)
	# no chão o acelerador não empina
	var x0 := v.global_position.x
	var max_pitch := 0.0
	Input.action_press("acelerar")
	for i in 90:
		await frames(1)
		max_pitch = maxf(max_pitch, absf(v.rotation - lv.terrain.normal_at(v.global_position.x).angle() - PI * 0.5))
	check(v.speed_along > 60.0 and v.global_position.x > x0 + 50.0, "acelera (%.0f px/s)" % v.speed_along)
	check(max_pitch < 0.2, "acelerar no chão não empina (máx %.2f rad)" % max_pitch)
	check(v.fuel < v.fuel_max, "gasta combustível (%.1f)" % v.fuel)
	check(v.rpm > 1000.0 and v.gear >= 1, "RPM e marcha calculados (%.0f rpm, %dª)" % [v.rpm, v.gear])
	Input.action_release("acelerar")
	v.fuel = 0.0
	check(not v.can_drive(), "sem combustível não acelera")
	v.refill()
	check(v.fuel == v.fuel_max, "combustivel enche o tanque")
	Input.action_press("frear")
	await frames(70)
	check(v.speed_along < 40.0, "trás freia (%.0f px/s)" % v.speed_along)
	await frames(90)
	check(v.speed_along < -10.0, "segurar trás depois de parar dá ré (%.0f px/s)" % v.speed_along)
	Input.action_release("frear")
	await frames(60)
	# no ar: frente gira o nariz para cima, trás para baixo
	await _launch(v, lv)
	Input.action_press("acelerar")
	await frames(12)
	Input.action_release("acelerar")
	check(v.angular_velocity < -0.5, "frente no ar gira o nariz para cima (%.2f)" % v.angular_velocity)
	await _launch(v, lv)
	Input.action_press("frear")
	await frames(12)
	Input.action_release("frear")
	check(v.angular_velocity > 0.5, "trás no ar gira o nariz para baixo (%.2f)" % v.angular_velocity)
	# sem comando, a assistência nivela
	await _launch(v, lv)
	v.rotation = 0.7
	await frames(36)
	check(absf(v.rotation) < 0.25, "sem comando no ar o carro nivela sozinho (%.2f rad)" % v.rotation)
	# segurar frente no ar não vira cambalhota sem querer
	await _launch(v, lv, 900.0)
	var most := 0.0
	Input.action_press("acelerar")
	for i in 70:
		await frames(1)
		most = minf(most, v.rotation)
	Input.action_release("acelerar")
	check(most > -1.4, "segurar frente no ar inclina até um limite (%.2f rad)" % most)
	await frames(120)
	await clear_screen()


func _first_ramps(lv: Node2D, n: int) -> Array:
	var out: Array = []
	for r in lv.terrain.ramps:
		if out.size() < n:
			out.append(float(r))
	return out


func _test_ramps_holding_throttle() -> void:
	section("rampas só com o acelerador")
	var lv := await load_level("1")
	var v: RigidBody2D = lv.avatar
	var ramps := _first_ramps(lv, 2)
	check(ramps.size() == 2, "Ato I tem rampas (%s)" % str(ramps))
	var goal: float = ramps[-1] + 400.0
	var n := 0
	Input.action_press("acelerar")
	while v.global_position.x < goal and not v.is_crashed and not lv.ended and n < 60 * 60:
		v.fuel = v.fuel_max
		await frames(5)
		n += 5
	Input.action_release("acelerar")
	check(not v.is_crashed and v.global_position.x >= goal,
		"segurando frente passa as 2 primeiras rampas sem capotar (%d m em %.1f s)" % [int(lv.distance_m()), n / 60.0])
	await clear_screen()


## Pilota o Ato I como um jogador simples: segura frente; no ar, se o nariz
## sobe demais aperta trás, se desce demais aperta frente, senão solta e deixa a
## assistência nivelar. Sem modo god: combustível e capotagem valem.
func _autopilot_run(levels: Dictionary) -> Dictionary:
	var lv := await load_level("1", levels)
	var result := [{}]
	lv.finished.connect(func(r: Dictionary) -> void: result[0] = r)
	var v: RigidBody2D = lv.avatar
	var n := 0
	while result[0].is_empty() and n < 60 * 150:
		await frames(3)
		n += 3
		var rot := wrapf(v.rotation, -PI, PI)
		var want := "acelerar"
		if not v.is_grounded():
			want = ""
			if rot < -0.35:
				want = "frear"
			elif rot > 0.35:
				want = "acelerar"
		for a in ["acelerar", "frear"]:
			if a == want:
				Input.action_press(a)
			else:
				Input.action_release(a)
		if v.boost_max > 0.0 and v.is_grounded() and absf(rot) < 0.5 and v.speed_along < float(v.profile["max_speed"]) * 0.9:
			Input.action_press("propulsor")
		else:
			Input.action_release("propulsor")
	InputSetup.release_all()
	var out := {"outcome": result[0].get("outcome", ""), "distance": lv.distance_m(), "crashed": v.is_crashed,
		"ramps": _first_ramps(lv, 6), "x": v.global_position.x, "time": n / 60.0}
	await clear_screen()
	return out


func _test_autopilot() -> void:
	section("piloto automático no Ato I")
	var factory := await _autopilot_run({})
	var ramps: Array = factory["ramps"]
	var passed := 0
	for r in ramps:
		if float(factory["x"]) > float(r) + 200.0 or float(factory["distance"]) * Balance.PX_PER_M + 80.0 > float(r) + 200.0:
			passed += 1
	print("  carro de fábrica: %d m, %d rampas, %s em %.1f s" % [int(factory["distance"]), passed, factory["outcome"], factory["time"]])
	check(not factory["crashed"], "carro de fábrica não capota no piloto automático")
	check(passed >= 2, "carro de fábrica passa das 2 primeiras rampas (%d)" % passed)
	check(float(factory["distance"]) >= 300.0 and float(factory["distance"]) < Balance.ACT1_LENGTH_M,
		"carro de fábrica vai longe mas não termina o Ato I na primeira (%d m)" % int(factory["distance"]))
	var mid := {&"motor": 2, &"transmissao": 2, &"pneus": 2, &"tanque": 2}
	var upgraded := await _autopilot_run(mid)
	print("  carro com upgrades nível 2: %d m, %s" % [int(upgraded["distance"]), upgraded["outcome"]])
	check(float(upgraded["distance"]) > float(factory["distance"]) * 1.3,
		"upgrades levam mais longe (%d m > %d m)" % [int(upgraded["distance"]), int(factory["distance"])])
	var full := UpgradeDefs.empty_levels()
	for s in UpgradeDefs.SLOTS:
		full[s] = UpgradeDefs.MAX_LEVEL
	var maxed := await _autopilot_run(full)
	print("  carro completo: %d m, %s" % [int(maxed["distance"]), maxed["outcome"]])
	check(maxed["outcome"] == "complete", "carro com tudo no máximo termina o Ato I (%d m)" % int(maxed["distance"]))


func _test_car_run() -> void:
	section("corrida de carro no Ato I")
	game.reset_state(TEST_SAVE)
	game.state.intro_seen = true
	await clear_screen()
	game.start_phase("1")
	await frames(20)
	var lv: Node2D = game.level
	check(lv != null and lv.phase_id == "1", "Ato I carregado pelo Game")
	var v: RigidBody2D = lv.avatar
	# atropelar um infectado em velocidade
	var z: Node2D = lv.infected[0]
	Input.action_press("acelerar")
	await frames(120)
	z.position.x = v.global_position.x + 34.0
	var speed_before := v.linear_velocity.length()
	await frames(10)
	check(not z.is_alive(), "carro em velocidade atropela infectado")
	check(lv.kills >= 1, "abate contado")
	check(v.linear_velocity.length() < speed_before * 1.05, "atropelar custa velocidade")
	# caixa de sucata
	var c: Dictionary = lv.crates[0]
	c["x"] = v.global_position.x + 28.0
	c["y"] = lv.terrain.height_at(c["x"])
	await frames(15)
	check(c["broken"] and lv.crates_broken == 1, "caixa destruída ao passar")
	# acabar o combustível encerra a corrida
	v.fuel = 0.0
	Input.action_release("acelerar")
	Input.action_press("frear")
	var waited := 0
	while game.level != null and waited < 600:
		await frames(10)
		waited += 10
	Input.action_release("frear")
	Input.action_release("acelerar")
	await frames(5)
	check(game.current != null and game.current.get_script() == load("res://ui/run_summary.gd"), "sem combustível vai para o resumo")
	check(game.state.runs == 1 and game.state.scrap > 0, "sucata creditada (%d)" % game.state.scrap)
	check(int(game.last_result.get("kills", 0)) >= 1 and float(game.last_result.get("distance_m", 0.0)) > 10.0,
		"resultado com metros e abates (%s)" % str(game.last_result))
	await frames(120)
	game.current._continue()
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd"), "resumo volta para a garagem")
	# capotar (teto no chão) encerra a corrida
	game.start_phase("1")
	await frames(20)
	lv = game.level
	v = lv.avatar
	v.global_position += Vector2(0, -60)
	v.rotation = PI
	v.linear_velocity = Vector2.ZERO
	v.angular_velocity = 0.0
	waited = 0
	while not v.is_crashed and waited < 240:
		await frames(5)
		waited += 5
	check(v.is_crashed, "teto no chão = capotou")
	await clear_screen()


func _test_garage() -> void:
	section("garagem")
	game.reset_state(TEST_SAVE)
	game.state.intro_seen = true
	await clear_screen()
	game.goto_garage()
	await frames(3)
	var g: Control = game.current
	check(g.slot_buttons.size() == 7, "7 slots na tela")
	check(not g._buy(&"grade"), "sem sucata a compra falha")
	game.state.scrap = 2000
	g.refresh()
	var before := Painter.car_parts(game.state.levels_for("carro")).size()
	check(g._buy(&"grade"), "compra grade frontal")
	check(game.state.level_of("carro", &"grade") == 1 and game.state.scrap == 2000 - UpgradeDefs.cost(&"grade", 1), "nível e sucata atualizados")
	check(Painter.car_parts(game.state.levels_for("carro")).size() == before + 1, "a grade aparece no carro")
	check(g.slot_buttons[&"grade"].text.contains("■"), "botão mostra o nível comprado")
	check(g._buy(&"arma") and g._buy(&"propulsor") and g._buy(&"motor"), "compra arma, propulsor e motor")
	await frames(2)
	var prof := RideProfiles.build(RideProfiles.CARRO, game.state.levels_for("carro"))
	check(float(prof["gun_rate"]) > 0.0 and float(prof["boost"]) > 0.0, "upgrades valem na próxima corrida")
	# a corrida com a arma de teto atira sozinha e o propulsor empurra
	g.run_button.emit_signal("pressed")
	await frames(30)
	var lv: Node2D = game.level
	check(lv != null and lv.phase_id == "1", "Correr! inicia o Ato I")
	var v: RigidBody2D = lv.avatar
	check(v.boost_max > 0.0, "carro chega com propulsor")
	var z: Node2D = lv.infected[0]
	z.position.x = v.global_position.x + 120.0
	await frames(60)
	check(not z.is_alive(), "arma de teto abate infectado à frente")
	var vx := v.linear_velocity.x
	Input.action_press("propulsor")
	await frames(30)
	Input.action_release("propulsor")
	check(v.boost_left < v.boost_max and v.linear_velocity.x > vx + 30.0, "propulsor gasta carga e acelera")


func _test_hud_and_console_ui() -> void:
	section("HUD, pausa e console")
	var lv: Node2D = game.level
	if lv == null:
		lv = await load_level("1")
	await frames(5)
	var d: Dictionary = lv.hud.data
	for key in ["fuel", "fuel_max", "boost", "progress", "scrap", "speed_kmh", "rpm", "gear"]:
		check(d.has(key), "HUD recebe " + key)
	check(float(d["progress"]) >= 0.0 and float(d["progress"]) <= 1.0, "progresso entre 0 e 1")
	game.toggle_pause()
	await process_frame
	check(paused, "pausa congela o jogo")
	var x: float = lv.avatar.global_position.x
	await process_frame
	await process_frame
	check(is_equal_approx(lv.avatar.global_position.x, x), "nada se move pausado")
	game.toggle_pause()
	check(not paused, "despausa")
	var console := root.get_node("DebugConsole")
	var ev := InputEventKey.new()
	ev.keycode = KEY_EQUAL
	ev.unicode = 61
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	check(console.is_open() and paused, "tecla = abre o console e pausa")
	console.run("sucata 4242")
	check(game.state.scrap == 4242, "console altera a sucata")
	console.run("god")
	check(game.god_mode and lv.avatar.god, "god chega ao veículo")
	lv.avatar.fuel = 0.0
	console.run("combustivel")
	check(lv.avatar.fuel == lv.avatar.fuel_max, "combustivel reabastece o carro")
	console.run("god")
	console.toggle()
	check(not console.is_open() and not paused, "console fecha e despausa")


func _test_flow() -> void:
	section("fluxo de telas")
	await clear_screen()
	game.reset_state(TEST_SAVE)
	game.goto_menu()
	await frames(3)
	check(game.current.get_script() == load("res://ui/main_menu.gd"), "menu principal")
	check(game.current.buttons["missoes"].disabled, "modos fora do slice desabilitados")
	game.start_game()
	await frames(3)
	check(game.current.get_script() == load("res://ui/story_card.gd") and game.current.title == tr("Dia 0"), "novo jogo abre a cartela Dia 0")
	check(game.current.body.contains("4625 kHz") and game.current.body.contains("Kaelen"), "cartela fala de Kaelen e do rádio 4625 kHz")
	game.current._go()
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd") and game.state.intro_seen, "cartela leva à garagem do carro")
	game.goto_menu()
	await frames(2)
	game.start_game()
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd"), "Continuar vai direto à garagem")
	game.current.run_button.emit_signal("pressed")
	await frames(5)
	check(game.level != null and game.level.phase_id == "1", "garagem → Ato I")
	game.goto_settings()
	await frames(2)
	check(game.state.settings["locale"] == "auto", "idioma começa automático (idioma do celular)")
	check(game.resolve_locale("auto") in ["pt_BR", "en", "es"], "automático resolve para um idioma traduzido")
	game.current._cycle("locale")
	game.current._cycle("locale")
	check(TranslationServer.get_locale().begins_with("en"), "configuração troca idioma")
	game.current._cycle("resolution")
	check(game.state.settings["resolution"] == "nitida", "resolução Nítida")
	game.current._cycle("locale")
	game.current._cycle("locale")
	game.current._cycle("locale")
	game.current._cycle("resolution")
	check(TranslationServer.get_locale().begins_with("pt"), "volta ao português")
	await clear_screen()


# ------------------------------------------------------------ celular

func _tap(touch: Control, index: int, id: String, down: bool = true) -> void:
	touch._finger(index, (touch.buttons[id]["rect"] as Rect2).get_center(), down)


func _test_touch() -> void:
	section("controles por toque")
	game.reset_state(TEST_SAVE)
	game.state.settings["touch"] = "on"
	var lv := await load_level("1")
	var touch: Control = lv.touch
	check(touch != null and touch.visible and lv.hud.touch_layout, "controles aparecem com a opção ligada")
	check(touch.buttons.keys() == ["frear", "acelerar", "propulsor"], "exatamente 3 botões: trás, frente e propulsor")
	var back: Rect2 = touch.buttons["frear"]["rect"]
	var fwd: Rect2 = touch.buttons["acelerar"]["rect"]
	var boost: Rect2 = touch.buttons["propulsor"]["rect"]
	check(back.position.x < 40.0 and back.end.y > 330.0, "◀ Trás no canto inferior esquerdo")
	check(fwd.end.x > 600.0 and fwd.end.y > 330.0, "▶ Frente no canto inferior direito")
	check(boost.end.y < fwd.position.y and absf(boost.get_center().x - fwd.get_center().x) < 20.0, "propulsor logo acima do ▶")
	check(not touch.has_boost, "sem propulsor instalado o botão fica apagado")
	_tap(touch, 0, "acelerar")
	check(Input.is_action_pressed("acelerar"), "▶ aperta acelerar")
	_tap(touch, 1, "propulsor")
	check(Input.is_action_pressed("acelerar") and Input.is_action_pressed("propulsor"), "dois dedos ao mesmo tempo")
	await frames(10)
	check(lv.avatar.throttle > 0.5 and lv.avatar.boost_held, "o carro lê o toque como lê o teclado")
	_tap(touch, 1, "propulsor", false)
	_tap(touch, 0, "frear")
	check(not Input.is_action_pressed("acelerar") and Input.is_action_pressed("frear"), "deslizar o dedo troca ▶ por ◀")
	await frames(3)
	check(lv.avatar.throttle < -0.5, "◀ é trás para o carro")
	_tap(touch, 2, "frear")
	_tap(touch, 0, "frear", false)
	check(Input.is_action_pressed("frear"), "ação segue apertada enquanto outro dedo segura")
	_tap(touch, 2, "frear", false)
	check(not Input.is_action_pressed("frear") and not Input.is_action_pressed("propulsor"), "soltar libera as ações")
	touch._finger(3, Vector2(320, 180), true)
	check(touch._held.is_empty(), "toque fora dos botões não aperta nada")
	touch._finger(3, Vector2(320, 180), false)
	_tap(touch, 0, "acelerar")
	game.toggle_pause()
	await process_frame
	check(not Input.is_action_pressed("acelerar"), "pausar solta os botões")
	game.toggle_pause()
	game.state.settings["touch"] = "off"
	await frames(3)
	check(not touch.visible and not lv.hud.touch_layout, "opção desligada esconde os controles")
	game.state.settings["touch"] = "on"
	lv = await load_level("1", {&"propulsor": 1})
	await frames(3)
	check(lv.touch.has_boost and lv.touch.boost_ready, "com propulsor o botão acende")
	await clear_screen()


func _test_settings_and_about() -> void:
	section("configurações e sobre")
	game.reset_state(TEST_SAVE)
	game.goto_settings()
	await frames(2)
	var menu: Control = game.current
	for key in ["locale", "touch", "sound", "volume", "vibration", "effects", "gore", "resolution"]:
		check(menu.rows.has(key) and menu.rows[key].text != "", "linha de configuração: " + key)
	menu._cycle("touch")
	check(game.state.settings["touch"] == "on" and game.touch_controls_enabled(), "controles na tela: ligado")
	menu._cycle("touch")
	check(not game.touch_controls_enabled(), "controles na tela: desligado")
	menu._cycle("touch")
	menu._cycle("sound")
	check(AudioServer.is_bus_mute(0), "sons desligados silenciam o jogo")
	menu._cycle("sound")
	check(not AudioServer.is_bus_mute(0), "sons voltam")
	menu._open_about()
	await frames(2)
	var about: CanvasLayer = null
	for n in root.get_children():
		if n.get_script() == load("res://ui/about.gd"):
			about = n
	check(about != null, "Sobre abre por cima das configurações")
	var mark: TextureRect = about.find_child("IgnfLab", true, false) if about != null else null
	check(mark != null and mark.texture != null and mark.texture.get_width() > 0, "Sobre mostra a logo da IGNF Lab")
	game.go_back()
	await frames(2)
	check(about == null or not is_instance_valid(about), "Voltar fecha o Sobre")
	check(game.current == menu, "e continua nas configurações")
	game.go_back()
	await frames(2)
	check(game.current.get_script() == load("res://ui/main_menu.gd"), "Voltar das configurações leva ao menu")
	var lv := await load_level("1")
	game.go_back()
	await process_frame
	check(paused, "Voltar do Android pausa a fase")
	game._pause_menu.open_settings()
	await process_frame
	check(game._pause_menu.settings != null, "configurações abrem por cima da pausa")
	game.go_back()
	await process_frame
	check(game._pause_menu.settings == null and paused, "Voltar fecha as configurações e mantém a pausa")
	game.go_back()
	await process_frame
	check(not paused and lv.is_inside_tree(), "Voltar de novo despausa")
	await clear_screen()
