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
const Archives := preload("res://core/archives.gd")
const Painter := preload("res://gfx/vehicle_painter.gd")
const EngineSynth := preload("res://audio/engine_synth.gd")
const Music := preload("res://audio/music.gd")
const DebrisScript := preload("res://game/debris.gd")
const CarPiece := preload("res://game/car_piece.gd")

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
	await _test_damage_and_parts()
	await _test_materials()
	await _test_gore()
	await _test_music()
	await _test_garage()
	await _test_hud_and_console_ui()
	await _test_flow()
	await _test_climb()
	await _test_convoy()
	await _test_cars()
	await _test_hazards()
	await _test_manada_tunnel()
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
	check(Balance.run_reward(100.0, 2, 1) == int(100 * Balance.SCRAP_PER_METER) + 2 * Balance.SCRAP_PER_KILL + Balance.SCRAP_PER_CRATE, "100 m + 2 abates + 1 caixa somam certo")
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
	check(RideProfiles.KINDS[0] == RideProfiles.CARRO and RideProfiles.KINDS.size() == 4, "o hatch é o primeiro de 4 veículos")
	for k: StringName in RideProfiles.KINDS:
		var pk := RideProfiles.build(k, {})
		check(pk["kind"] == k and float(pk["ride_height"]) > float(pk["wheel_radius"]) and (pk["cab"] as Array).size() >= 3 and RideProfiles.NAMES.has(k) and RideProfiles.BLURBS.has(k), "perfil válido: %s" % k)
	var tr_p := RideProfiles.build(RideProfiles.TRATOR, {})
	var tk_p := RideProfiles.build(RideProfiles.CAMINHAO, {})
	var pc_p := RideProfiles.build(RideProfiles.PICAPE, {})
	check(float(tr_p["grip"]) > float(pc_p["grip"]) and float(tr_p["max_speed"]) < float(pc_p["max_speed"]) and float(tr_p["air_spin"]) < 1.5, "trator: mais tração, menos velocidade, quase não gira no ar")
	check(float(tk_p["gate_mult"]) > 2.0 and float(tk_p["armor"]) > 0.0 and float(tk_p["fuel_per_s"]) > 5.0, "caminhão: arromba portão, blindado de fábrica, bebe muito")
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
	section("5 comandos de jogo")
	var actions: Array = InputSetup.ACTIONS.keys()
	actions.sort()
	check(actions == ["acelerar", "frear", "girar_frente", "girar_tras", "pausa", "propulsor"],
		"ações: acelerar, frear, girar ×2, propulsor e pausa (%s)" % str(actions))
	check(InputSetup.GAME_ACTIONS.size() == 5, "5 ações de jogo")
	var keys_of := func(a: String) -> Array:
		var out: Array = []
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				out.append((ev as InputEventKey).physical_keycode if (ev as InputEventKey).keycode == 0 else (ev as InputEventKey).keycode)
		return out
	check(KEY_W in keys_of.call("acelerar") and KEY_S in keys_of.call("frear") and KEY_A in keys_of.call("girar_tras")
		and KEY_D in keys_of.call("girar_frente") and KEY_SPACE in keys_of.call("propulsor"), "W acelera, S freia, A/D giram, Espaço propulsor")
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
	check(reward == Balance.run_reward(200.0, 5, 1) and s.scrap == before + reward and s.runs == 1 and s.best_distance_m == 200.0, "registra corrida e soma sucata")
	s.set_stretch(9)
	check(s.stretch == CampaignState.MAX_STRETCH, "trecho limitado a %d" % CampaignState.MAX_STRETCH)
	var c := CampaignState.new()
	check(c.stretch == 1 and c.complete_stretch(1) and c.stretch == 2, "vencer o trecho 1 libera o 2")
	check(not c.complete_stretch(1) and c.stretch == 2, "vencer de novo um trecho antigo não muda nada")
	check(c.complete_stretch(CampaignState.MAX_STRETCH) and c.campaign_done, "vencer o último termina a subida")
	check(c.add_archive("3-2") and not c.add_archive("3-2") and not c.add_archive("9-9") and c.archives == ["3-2"], "arquivo conta uma vez e só se existir")
	check(Archives.LIST.size() == 24 and Archives.of_stretch("6").size() == 4, "24 Arquivos Soviéticos, 4 por trecho")
	check(PhaseDefs.ORDER.size() == CampaignState.MAX_STRETCH, "um trecho para cada número da subida")
	for id in PhaseDefs.ORDER:
		check(not String(PhaseDefs.get_phase(id)["title"]).contains("Ato"), "trecho %s sem \"Ato\" no nome" % id)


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
	# save corrompido com cópia de segurança: volta a cópia
	SaveSystem.erase(TEST_SAVE)
	var good := CampaignState.new()
	good.scrap = 321
	SaveSystem.save(good, TEST_SAVE)
	good.scrap = 400
	SaveSystem.save(good, TEST_SAVE)
	check(FileAccess.file_exists(TEST_SAVE + ".bak") and not FileAccess.file_exists(TEST_SAVE + ".tmp"), "save grava pelo temporário e guarda o anterior")
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{isto não é json")
	f.close()
	check(SaveSystem.load_state(TEST_SAVE).scrap == 321, "save corrompido volta para a cópia de segurança")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE + ".bak"))
	var fresh: RefCounted = SaveSystem.load_state(TEST_SAVE)
	check(fresh.scrap == 0 and not fresh.intro_seen, "save corrompido sem cópia vira jogo novo")
	var hacked: RefCounted = CampaignState.from_dict({"scrap": -50, "upgrades": {"carro": {"motor": 99}, "moto": 3}})
	check(hacked.scrap == 0 and hacked.level_of("carro", &"motor") == 4, "valores absurdos são limitados")
	SaveSystem.erase(TEST_SAVE)
	check(not SaveSystem.exists(TEST_SAVE), "apaga o save de teste")


class FakeHost extends RefCounted:
	var god_mode := false
	var refilled := 0
	var stretch_goto := 0

	func set_god(on: bool) -> void:
		god_mode = on

	func refill_fuel() -> void:
		refilled += 1

	func goto_stretch(n: int) -> void:
		stretch_goto = n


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
	ConsoleCommands.execute("trecho 2", s, h)
	check(s.stretch == 2 and h.stretch_goto == 2 and s.intro_seen, "trecho N libera a subida e pula a abertura")
	check(ConsoleCommands.execute("trecho 7", s, h).begins_with("uso") and s.stretch == 2, "trecho inválido é recusado")
	check(ConsoleCommands.execute("ato 2", s, h).contains("desconhecido"), "comando ato não existe mais")
	ConsoleCommands.execute("arquivos", s, h)
	check(s.archives.size() == 24, "arquivos marca os 24")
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
	for s in ["thud", "splat", "crash", "crate", "gun", "buy", "click", "vento", "madeira", "barril", "pneu",
			"concreto", "vidro", "carcaca", "cerca", "osso", "metal_raspa", "pouso_metal", "explosao"]:
		check(sfx.has_sound(s), "som sintetizado: " + s)
	var lens := {}
	for s in ["vidro", "concreto", "barril", "pneu"]:
		lens[s] = (sfx.streams[s] as AudioStreamWAV).get_length()
	check(lens["vidro"] != lens["concreto"] and lens["barril"] != lens["pneu"], "cada material tem um som diferente")
	sfx.history.clear()
	sfx.play_impact("barril", 0.1)
	sfx.play_impact("barril", 1.0)
	check(sfx.history[1][1] > sfx.history[0][1] * 4.0, "pancada mais forte toca mais alto")
	sfx.play_material("infectado", 0.8)
	var ls: Array = sfx.last_sounds(3)
	check(ls.has("splat") and ls.has("osso") and ls.find("splat") < ls.find("osso"), "atropelar infectado = carne + osso (%s)" % str(ls))
	check(sfx.has_sound("gemido") and sfx.has_sound("grito") and sfx.variants["gemido"].size() >= 3, "infectados gemem e gritam (várias vozes)")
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

func load_level(id: String, levels: Dictionary = {}, settings: Dictionary = {"gore": true}, from_m: float = 0.0) -> Node2D:
	await clear_screen()
	var lv: Node2D = load("res://game/level.gd").new()
	lv.setup(id, levels, settings, from_m)
	lv.horde_ahead = 2500.0  # testes mexem nos primeiros infectados logo de cara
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
	v.ignore_impacts(6)
	await frames(3)


func _test_car_physics() -> void:
	section("física do carro")
	var lv := await load_level("1")
	var v: RigidBody2D = lv.avatar
	check(v.kind == RideProfiles.CARRO, "o trecho 1 usa o carro")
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
	# no ar: girar_tras levanta o nariz, girar_frente abaixa
	await _launch(v, lv)
	Input.action_press("girar_tras")
	await frames(12)
	Input.action_release("girar_tras")
	check(v.angular_velocity < -1.5, "A (girar para trás) no ar levanta o nariz (%.2f)" % v.angular_velocity)
	await _launch(v, lv)
	Input.action_press("girar_frente")
	await frames(12)
	Input.action_release("girar_frente")
	check(v.angular_velocity > 1.5, "D (girar para frente) no ar abaixa o nariz (%.2f)" % v.angular_velocity)
	# toque curto (celular): gira pouco e para logo ao soltar
	await _launch(v, lv, 1400.0)
	var r_tap := v.rotation
	Input.action_press("girar_frente")
	await frames(9)
	Input.action_release("girar_frente")
	await frames(8)
	var w_after := absf(v.angular_velocity)
	var tap_turn := absf(wrapf(v.rotation - r_tap, -PI, PI))
	check(w_after < 0.8, "soltar o giro no ar freia a rotação (%.2f rad/s)" % w_after)
	check(tap_turn > 0.1 and tap_turn < 0.6, "toque curto no giro mexe pouco o carro (%.2f rad)" % tap_turn)
	# acelerar e frear no ar giram igual a não apertar nada (só a assistência)
	await _launch(v, lv)
	await frames(12)
	var w_idle := v.angular_velocity
	await _launch(v, lv)
	Input.action_press("acelerar")
	await frames(12)
	Input.action_release("acelerar")
	check(absf(v.angular_velocity - w_idle) < 0.15, "acelerar no ar não gira o carro (%.2f vs %.2f)" % [v.angular_velocity, w_idle])
	await _launch(v, lv)
	Input.action_press("frear")
	await frames(12)
	Input.action_release("frear")
	check(absf(v.angular_velocity - w_idle) < 0.15, "frear no ar não gira o carro (%.2f vs %.2f)" % [v.angular_velocity, w_idle])
	# sem comando, a assistência alinha o carro para o pouso (no máximo ±0,35 rad do chão)
	await _launch(v, lv)
	v.rotation = 1.2
	await frames(40)
	check(v.rotation < 0.7, "sem comando no ar o carro se alinha para o pouso (%.2f rad)" % v.rotation)
	await _launch(v, lv)
	v.rotation = -0.9
	await frames(40)
	check(v.rotation > -0.3, "sem comando no ar a traseira não fica pendurada (%.2f rad)" % v.rotation)
	# segurar girar dá mortal completo, mas com velocidade angular limitada
	await _launch(v, lv, 1400.0)
	var turned := 0.0
	var fastest := 0.0
	Input.action_press("girar_tras")
	for i in 80:
		var r0 := v.rotation
		await frames(1)
		turned += wrapf(v.rotation - r0, -PI, PI)
		fastest = maxf(fastest, absf(v.angular_velocity))
	Input.action_release("girar_tras")
	check(turned < -PI, "segurar A no ar passa de meia volta, sem trava de ângulo (%.2f rad)" % turned)
	check(fastest < 7.0, "giro no ar tem velocidade máxima razoável (%.1f rad/s)" % fastest)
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
	check(ramps.size() == 2, "o trecho 1 tem rampas (%s)" % str(ramps))
	var goal: float = ramps[-1] + 400.0
	var n := 0
	var lip_dive := 0.0  # giro de bico para baixo com só a traseira no chão
	Input.action_press("acelerar")
	while v.global_position.x < goal and not v.is_crashed and not lv.ended and n < 60 * 60:
		v.fuel = v.fuel_max
		await frames(1)
		n += 1
		if v.wheel_contact[0] and not v.wheel_contact[1] and absf(v.global_position.x - ramps[0]) < 40.0:
			lip_dive = maxf(lip_dive, v.angular_velocity)
	Input.action_release("acelerar")
	check(lip_dive < 0.5, "no lábio da rampa o bico não despenca sozinho (%.2f rad/s)" % lip_dive)
	check(not v.is_crashed and v.global_position.x >= goal,
		"segurando o acelerador passa as 2 primeiras rampas sem capotar (%d m em %.1f s)" % [int(lv.distance_m()), n / 60.0])
	await clear_screen()


## Pilota o trecho 1 como um jogador simples: segura frente; no ar, se o nariz
## sobe demais aperta trás, se desce demais aperta frente, senão solta e deixa a
## assistência nivelar. Sem modo god: combustível e capotagem valem.
## Com `careful`, pilota como quem lê a estrada: freia antes das pontes fracas e
## do viaduto e para nos sinalizadores enquanto houver lugar no carro.
func _autopilot_run(levels: Dictionary, id: String = "1", careful: bool = false, from_m: float = 0.0, max_s: float = 200.0) -> Dictionary:
	# sem efeitos de tela: a pausa de impacto usa tempo real e deixaria a
	# simulação diferente a cada rodada
	var lv := await load_level(id, levels, {"gore": true, "effects": false}, from_m)
	var result := [{}]
	lv.finished.connect(func(r: Dictionary) -> void: result[0] = r)
	var v: RigidBody2D = lv.avatar
	var n := 0
	var backing := 0
	while result[0].is_empty() and n < 60 * max_s:
		await frames(3)
		n += 3
		var rot := wrapf(v.rotation, -PI, PI)
		var want := ["acelerar"]
		var limit := 1e9
		if careful:
			var x := v.global_position.x
			for it: Dictionary in lv.hazard_items:
				var x0: float = it["x"]
				match it["kind"]:
					"ponte":
						if not it["broken"] and x > x0 - 900.0 and x < float(it["x1"]):
							limit = minf(limit, 115.0)
					"viaduto":
						if x > x0 - TerrainGen.BUMP_BEFORE - 300.0 and x < float(it["x1"]):
							limit = minf(limit, 95.0)
					"tunel":
						if x > x0 - 300.0 and x < float(it["x1"]):
							limit = minf(limit, 95.0)
					"sobrevivente":
						if not lv.chasing and not it["done"] and lv.aboard.size() < int(v.profile.get("seats", 2)) and x > x0 - 420.0 and x < x0 + 30.0:
							limit = minf(limit, maxf(0.0, (x0 - x) * 0.9))
			if v.speed_along > limit + 8.0:
				want = ["frear"]
			elif v.speed_along > limit - 8.0:
				want = []
		# parado no portão do Setor 4: dá ré e toma distância para outra pancada
		if lv.gate != null and not lv.gate.is_broken() and absf(v.global_position.x - lv.gate.global_position.x) < 60.0 and v.speed_along < 25.0 and backing <= 0:
			backing = 50
		if backing > 0:
			backing -= 3
			want = ["frear"]
		if not v.is_grounded():
			var slope: float = lv.terrain.normal_at(v.global_position.x + v.linear_velocity.x * 0.25).angle() + PI * 0.5
			var err := wrapf(rot - slope, -PI, PI)
			if err < -0.3:
				want.append("girar_frente")
			elif err > 0.3:
				want.append("girar_tras")
		for a in ["acelerar", "frear", "girar_tras", "girar_frente"]:
			if a in want:
				Input.action_press(a)
			else:
				Input.action_release(a)
		if backing <= 0 and limit > 1e8 and v.boost_max > 0.0 and v.is_grounded() and absf(rot) < 0.5 and v.speed_along < float(v.profile["max_speed"]) * 0.9:
			Input.action_press("propulsor")
		else:
			Input.action_release("propulsor")
	InputSetup.release_all()
	var out := {"outcome": result[0].get("outcome", ""), "distance": lv.distance_m(), "crashed": v.is_crashed,
		"destroyed": v.is_destroyed, "integrity": v.integrity_frac(), "msg": result[0].get("reason", ""),
		"y_gap": v.global_position.y - lv.terrain.height_at(v.global_position.x),
		"ramps": _first_ramps(lv, 6), "x": v.global_position.x, "time": n / 60.0,
		"archives": lv.archives_got.size(), "gate": lv.gate.hp_frac() if lv.gate != null else -1.0,
		"rescued": (result[0].get("rescued", []) as Array).size(), "tip": result[0].get("tip", ""),
		"start": lv.start_x, "dist_abs": from_m + lv.distance_m()}
	await clear_screen()
	return out


func _test_autopilot() -> void:
	section("piloto automático no trecho 1")
	# quem só segura o acelerador não passa da primeira ponte fraca, nem com tudo no máximo
	var all_max := UpgradeDefs.empty_levels()
	for s in UpgradeDefs.SLOTS:
		all_max[s] = UpgradeDefs.MAX_LEVEL
	var blind := await _autopilot_run(all_max)
	print("  só acelerando, carro no máximo: %d m, %s" % [int(blind["distance"]), blind["msg"]])
	check(blind["outcome"] != "complete" and float(blind["distance"]) < 1000.0, "só acelerando não termina o trecho 1 (%d m, %s)" % [int(blind["distance"]), blind["msg"]])
	check(str(blind["tip"]) != "", "o fim da corrida diz o que fazer melhor (%s)" % blind["tip"])
	var factory := await _autopilot_run({}, "1", true)
	var ramps: Array = factory["ramps"]
	var passed := 0
	for r in ramps:
		if float(factory["x"]) > float(r) + 200.0 or float(factory["distance"]) * Balance.PX_PER_M + 80.0 > float(r) + 200.0:
			passed += 1
	print("  carro de fábrica: %d m, %d rampas, %s em %.1f s" % [int(factory["distance"]), passed, factory["outcome"], factory["time"]])
	check(not factory["crashed"], "carro de fábrica não capota no piloto automático")
	check(not factory["destroyed"] and float(factory["integrity"]) > 0.4,
		"carro de fábrica não explode nas primeiras rampas (%.0f%% de integridade)" % (float(factory["integrity"]) * 100.0))
	check(passed >= 2, "carro de fábrica passa das 2 primeiras rampas (%d)" % passed)
	check(float(factory["distance"]) >= 300.0 and float(factory["distance"]) < Balance.ACT1_LENGTH_M,
		"carro de fábrica vai longe mas não termina o trecho 1 na primeira (%d m)" % int(factory["distance"]))
	var mid := {&"motor": 2, &"transmissao": 2, &"pneus": 2, &"tanque": 2}
	var upgraded := await _autopilot_run(mid, "1", true)
	print("  carro com upgrades nível 2: %d m, %s" % [int(upgraded["distance"]), upgraded["outcome"]])
	check(float(upgraded["distance"]) > float(factory["distance"]) * 1.3,
		"upgrades levam mais longe (%d m > %d m)" % [int(upgraded["distance"]), int(factory["distance"])])
	var full := UpgradeDefs.empty_levels()
	for s in UpgradeDefs.SLOTS:
		full[s] = UpgradeDefs.MAX_LEVEL
	var maxed := await _autopilot_run(full, "1", true)
	print("  carro completo: %d m, %s, integridade %.0f%%, destruído %s, capotou %s, %s, gap %.0f" % [int(maxed["distance"]), maxed["outcome"],
		float(maxed["integrity"]) * 100.0, maxed["destroyed"], maxed["crashed"], maxed["msg"], maxed["y_gap"]])
	var last_posto: float = float(PhaseDefs.postos("1")[-1])
	check(maxed["outcome"] == "complete" or float(maxed["distance"]) > last_posto, "carro com tudo no máximo passa do último posto do trecho 1 numa corrida (%d m)" % int(maxed["distance"]))
	check(int(maxed["rescued"]) >= 1, "quem para nos sinalizadores resgata sobreviventes (%d)" % int(maxed["rescued"]))


func _test_car_run() -> void:
	section("corrida de carro no trecho 1")
	game.reset_state(TEST_SAVE)
	game.state.intro_seen = true
	await clear_screen()
	game.start_phase("1")
	await frames(20)
	var lv: Node2D = game.level
	check(lv != null and lv.phase_id == "1", "trecho 1 carregado pelo Game")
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
	check(game.current.get_script() == load("res://ui/story_card.gd") and game.current.title == tr("Noite do dia %d") % 1, "resumo leva à noite do dia 1")
	check(game.state.day == 2 and game.current.body.contains(tr("Sobreviventes no comboio: %d") % game.state.survivors), "a noite conta o dia e os sobreviventes")
	game.current._go()
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd"), "a noite volta ao acampamento")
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


func _test_damage_and_parts() -> void:
	section("integridade, peças e explosão")
	var lv := await load_level("1")
	var v: RigidBody2D = lv.avatar
	check(lv.hud.data.has("integrity") and float(lv.hud.data["integrity"]) == 1.0, "HUD mostra a integridade do carro")
	check(is_equal_approx(v.take_damage(10.0), 10.0), "carro de fábrica sem blindagem leva dano cheio")
	# pouso pesado amassa e toca o chassi
	root.get_node("Sfx").history.clear()
	var before: float = v.integrity
	await _launch(v, lv, 700.0)
	v.linear_velocity = Vector2(0, 0)
	var n := 0
	while not v.is_grounded() and n < 300:
		await frames(2)
		n += 2
	await frames(10)
	check(v.integrity < before, "pouso pesado tira integridade (%.0f → %.0f, impacto %.0f)" % [before, v.integrity, v.max_dv])
	check("pouso_metal" in root.get_node("Sfx").last_sounds(12), "pouso pesado toca chassi metálico")
	lv = await load_level("1", {&"grade": 2, &"arma": 1, &"propulsor": 1})
	v = lv.avatar
	check(v.integrity_max > 100.0, "grade aumenta a integridade (%.0f)" % v.integrity_max)
	var d: float = v.take_damage(10.0)
	check(d < 9.0, "grade reduz o dano (%.1f de 10)" % d)
	while v.integrity_frac() > 0.42:
		v.take_damage(6.0)
	await frames(5)
	check(v.lost_parts.has("parachoque_d") and v.lost_parts.has("capo") and v.lost_parts.has("porta"),
		"peças da lataria caem conforme o dano (%s)" % str(v.lost_parts))
	var flying := 0
	for c in lv.get_children():
		if c is CarPiece:
			flying += 1
	check(flying >= 3 and lv.pieces_spawned >= 3, "peças arrancadas saem voando como corpos físicos (%d)" % flying)
	check(v._smoke.emitting and not v._fire.emitting, "carro avariado solta fumaça")
	for id in ["arma", "grade", "propulsor"]:
		v._lose_part(id)
	check(v.gun_rate() == 0.0 and v.armor() == 0.0 and not v.boost_installed(),
		"arma, grade e propulsor perdidos param de funcionar")
	while v.integrity_frac() > 0.2:
		v.take_damage(4.0)
	await frames(3)
	check(v._fire.emitting, "abaixo de 25% o carro pega fogo")
	root.get_node("Sfx").history.clear()
	v.take_damage(500.0)
	await frames(5)
	check(v.is_destroyed and v.is_crashed and lv.ended, "integridade zero = explosão e fim da corrida")
	check(lv.hud.message.contains(tr("Carro destruído")), "mensagem: Carro destruído")
	check("explosao" in root.get_node("Sfx").last_sounds(20), "explosão tem som")
	check(Engine.time_scale > 7.9 or lv.hitstop_active(), "pausa de impacto não trava o tempo do jogo")
	await create_timer(0.4, true, false, true).timeout
	await frames(2)
	check(is_equal_approx(Engine.time_scale, 8.0), "tempo volta ao normal depois da pausa de impacto (%.2f)" % Engine.time_scale)
	await clear_screen()


func _test_materials() -> void:
	section("obstáculos por material")
	var sfx := root.get_node("Sfx")
	var lv := await load_level("1")
	var v: RigidBody2D = lv.avatar
	check(lv.props.of_material("barril").size() > 0 and lv.props.of_material("vidro").size() > 0
		and lv.props.of_material("cerca").size() > 0 and lv.props.of_material("pneu").size() > 0, "fase tem barris, pneus, vidraças e cercas")
	var mats := {}
	for d in lv.debris:
		mats[d.mat_kind] = true
	check(mats.has("concreto") and mats.has("carcaca"), "fase tem blocos de concreto e carcaças (%s)" % str(mats.keys()))
	var near_ramp := 0
	for it: Dictionary in lv.props.items:
		if lv._near_ramp(float(it["x"]), 60.0):
			near_ramp += 1
	check(near_ramp == 0, "nenhum obstáculo em cima das rampas")
	Input.action_press("acelerar")
	await frames(90)
	for mat in ["madeira", "barril", "pneu", "vidro", "cerca"]:
		v.fuel = v.fuel_max
		v.integrity = v.integrity_max
		var it: Dictionary = lv.props.add(mat, v.global_position.x + 45.0)
		sfx.history.clear()
		var n := 0
		while not (it["broken"] or it["loose"]) and n < 240:
			await frames(2)
			n += 2
		check(it["broken"] or it["loose"], "%s: o carro atinge" % mat)
		check(mat in sfx.last_sounds(8), "%s toca o som do próprio material (%s)" % [mat, str(sfx.last_sounds(8))])
	var tire_ok := false
	for t: Dictionary in lv.props.of_material("pneu"):
		if t["loose"] and ((t["vel"] as Vector2).length() > 30.0 or (t["pos"] as Vector2).y < float(t["y"]) - 8.0):
			tire_ok = true
	check(tire_ok, "pneu atingido sai quicando")
	check(lv.props.chunks.size() > 0, "tábuas e cacos soltos voam (%d)" % lv.props.chunks.size())
	for mat in ["carcaca", "concreto"]:
		v.fuel = v.fuel_max
		v.integrity = v.integrity_max
		var x: float = v.global_position.x + 70.0
		var d: StaticBody2D = DebrisScript.new()
		var nrm: Vector2 = lv.terrain.normal_at(x)
		d.setup(Vector2(x, lv.terrain.height_at(x)), atan2(nrm.x, -nrm.y), 1 if mat == "carcaca" else 0, true)
		lv.add_child(d)
		lv.debris.append(d)
		sfx.history.clear()
		var n := 0
		while not d.touching and n < 240:
			await frames(2)
			n += 2
		check(d.touching and mat in sfx.last_sounds(8), "%s: som do material ao bater (%s)" % [mat, str(sfx.last_sounds(8))])
	Input.action_release("acelerar")
	await clear_screen()


func _test_gore() -> void:
	section("gore")
	for on in [true, false]:
		var lv := await load_level("1", {}, {"gore": on})
		var v: RigidBody2D = lv.avatar
		root.get_node("Sfx").history.clear()
		Input.action_press("acelerar")
		await frames(100)
		var zs: Array = []
		for i in 3:
			var z: Node2D = lv.infected[i]
			z.position.x = v.global_position.x + 45.0 + i * 14.0
			zs.append(z)
		await frames(40)
		Input.action_release("acelerar")
		check(lv.kills >= 2, "gore %s: atropela a horda (%d)" % ["ligado" if on else "desligado", lv.kills])
		var kinds := {}
		for z in zs:
			if is_instance_valid(z):
				for pc in z.pieces:
					kinds[pc[4]] = true
		if on:
			check(kinds.has("cabeca") and kinds.has("perna") and kinds.has("tronco"), "desmembra: cabeça, tronco e membros voam (%s)" % str(kinds.keys()))
			check(lv.decals.size() > 0, "manchas de sangue ficam no chão (%d)" % lv.decals.size())
			check(v.blood_spots.size() > 0, "sangue gruda no carro (%d)" % v.blood_spots.size())
			check("osso" in root.get_node("Sfx").last_sounds(30), "osso estala no atropelamento")
		else:
			check(kinds.keys() == ["corpo"], "gore desligado: sem desmembramento (%s)" % str(kinds.keys()))
			check(lv.decals.is_empty() and v.blood_spots.is_empty(), "gore desligado: sem sangue no chão nem no carro")
	await clear_screen()


func _test_music() -> void:
	section("trilha heavy metal")
	var music := root.get_node("Music")
	var n := 0
	while not music.is_ready() and n < 60 * 120:
		await frames(10)
		n += 10
	check(music.is_ready(), "camadas da trilha geradas sem travar o jogo (thread)")
	for name in ["garagem", "bateria", "baixo", "guitarra", "pesado"]:
		var st: AudioStreamWAV = music.streams.get(name)
		if st == null:
			check(false, "camada " + name)
			continue
		var peak := 0.0
		var sum := 0.0
		var count := 0
		var frames_n := st.data.size() / 2 - 128
		for i in range(0, frames_n, 37):
			var x := st.data.decode_s16(i * 2) / 32768.0
			peak = maxf(peak, absf(x))
			sum += x * x
			count += 1
		var rms := sqrt(sum / maxf(count, 1))
		check(st.loop_mode == AudioStreamWAV.LOOP_FORWARD and st.get_length() > 5.0 and peak > 0.2 and peak <= 1.0 and rms > 0.02,
			"%s: loop de %.1f s com som (pico %.2f, rms %.2f)" % [name, st.get_length(), peak, rms])
	check(Music.parse_riff(Music.RIFF_A)[0] == [0, true], "riff começa em Mi abafado (palm mute)")
	check(Music.layer_db("pesado", 1.0) > Music.layer_db("pesado", 0.0) + 30.0
		and Music.layer_db("guitarra", 1.0) > Music.layer_db("guitarra", 0.0), "intensidade traz guitarra e bumbo duplo")
	check(music.players["guitarra"].bus == "Musica" and root.get_node("Sfx").players[0].bus == "Efeitos",
		"música e efeitos em barramentos separados")
	var lv := await load_level("1")
	await frames(10)
	check(music.mode == "corrida", "na corrida toca a trilha de corrida")
	Input.action_press("acelerar")
	Input.action_press("propulsor")
	await frames(240)
	Input.action_release("acelerar")
	Input.action_release("propulsor")
	check(music.intensity > 0.3, "velocidade sobe a intensidade (%.2f)" % music.intensity)
	await clear_screen()
	game.level = null
	game.goto_menu()
	var w := 0
	while music.mode != "garagem" and w < 120:
		await frames(1)
		w += 1
	check(music.mode == "garagem", "no menu e na garagem toca o riff lento (%s, level %s, pronto %s, %d quadros)" % [music.mode, str(game.level), music.is_ready(), w])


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
	check(lv != null and lv.phase_id == "1", "Correr! inicia o trecho 1")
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
	for key in ["fuel", "fuel_max", "boost", "trip", "scrap", "speed_kmh", "rpm", "gear"]:
		check(d.has(key), "HUD recebe " + key)
	check(float(d["trip"]) >= 0.0 and float(d["trip"]) <= 1.0 and d["marks"] is Array, "progresso entre 0 e 1, com marcas")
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
	check(game.current.get_script() == load("res://ui/difficulty_screen.gd") and game.state.intro_seen, "cartela leva à escolha da dureza")
	game.current._pick("cruel")
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd") and game.state.difficulty == "cruel", "dureza escolhida, vai ao acampamento")
	game.goto_menu()
	await frames(2)
	game.start_game()
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd"), "Continuar vai direto à garagem")
	game.current.run_button.emit_signal("pressed")
	await frames(5)
	check(game.level != null and game.level.phase_id == "1", "garagem → trecho 1")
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


func _test_climb() -> void:
	section("a escalada: trechos, arquivos, portão e final")
	await clear_screen()
	game.reset_state(TEST_SAVE)
	game.state.intro_seen = true
	game.goto_garage()
	await frames(3)
	check(game.current.next_button.disabled and game.current.prev_button.disabled, "no começo só o trecho 1 está liberado")
	game._on_level_finished({"phase": "1", "outcome": "complete", "reason": "", "distance_m": 1500.0, "kills": 10, "crates": 2, "archives": ["1-1", "1-3"]})
	await frames(2)
	check(game.state.stretch == 2 and game.state.archives == ["1-1", "1-3"], "vencer o trecho 1 libera o 2 e guarda os arquivos")
	check(int(game.last_result.get("bonus", 0)) == game.STRETCH_BONUS, "prêmio de chegada na primeira vez")
	var scrap_before: int = game.state.scrap
	game._on_level_finished({"phase": "1", "outcome": "complete", "reason": "", "distance_m": 1500.0, "kills": 0, "crates": 0, "archives": []})
	check(int(game.last_result.get("bonus", 0)) == 0 and game.state.scrap == scrap_before + Balance.run_reward(1500.0, 0, 0), "vencer de novo não paga prêmio")
	game.after_summary(true)
	await frames(2)
	check(game.current.get_script() == load("res://ui/story_card.gd") and game.state.convoy_posto == "2-0", "de noite o comboio sobe até o começo do trecho 2")
	game.current._go()
	await frames(2)
	check(game.current.get_script() == load("res://ui/story_card.gd") and game.current.title == tr("Vale dos Esporos"), "cartela do caminho seguinte")
	game.current._go()
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd") and game.selected_id() == "2", "garagem já no trecho novo")
	game.current._cycle(-1)
	check(game.selected_id() == "1", "‹ volta a um trecho liberado")
	game.current._cycle(5)
	check(game.selected_id() == "2", "› não passa do trecho liberado")
	game.current.run_button.emit_signal("pressed")
	await frames(5)
	check(game.level != null and game.level.phase_id == "2", "Correr! vai para o trecho escolhido")
	# arquivo: encostar pega; já achado não conta de novo
	var lv: Node2D = game.level
	var v: RigidBody2D = lv.avatar
	check(lv.archive_items.size() == 4, "4 arquivos no trecho")
	var it: Dictionary = lv.archive_items[2]
	PhysicsServer2D.body_set_state(v.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, it["pos"]))
	v.ignore_impacts(10)
	await frames(3)
	check(lv.archives_got == [it["id"]], "encostar no arquivo pega (%s)" % str(lv.archives_got))
	await clear_screen()
	# portão do Setor 4
	game.state.set_stretch(6)
	lv = await load_level("6")
	check(lv.gate != null and not lv.gate.is_broken(), "o último trecho tem o portão do Setor 4")
	check(lv.goal_x > lv.gate.global_position.x, "o fim do trecho fica depois do portão")
	lv.gate.hit(200.0)
	check(lv.gate.hp_frac() < 1.0 and not lv.gate.is_broken(), "uma pancada amassa mas não abre")
	lv.gate.hit(60.0)
	check(lv.gate.hp_frac() > 0.0 and lv.gate.hp_frac() < 0.8, "pancada fraca quase não conta")
	for i in 4:
		lv.gate.hit(400.0)
	check(lv.gate.is_broken(), "pancadas fortes arrombam o portão")
	await clear_screen()
	# final pelo número de arquivos
	game.state.archives.clear()
	game._on_level_finished({"phase": "6", "outcome": "complete", "reason": "", "distance_m": 2000.0, "kills": 0, "crates": 0, "archives": []})
	check(game.state.campaign_done, "vencer o portão termina a subida")
	game.after_summary(true)
	await frames(2)
	check(game.current.title == tr("Final: Os Discos"), "com poucos arquivos, o final padrão")
	for id in Archives.ids():
		game.state.add_archive(id)
	game.show_ending()
	await frames(2)
	check(game.current.title == tr("Final: A Primeira Esperança"), "com 20 ou mais arquivos, o final verdadeiro")
	game.goto_menu()
	await frames(3)
	check(not game.current.buttons["livre"].disabled and not game.current.buttons["arquivo"].disabled, "Modo Livre e Arquivo liberados depois do final")
	game.goto_archive()
	await frames(3)
	check(game.current.get_script() == load("res://ui/archive_screen.gd") and game.current.entry_buttons.size() == 24, "Arquivo Soviético lista os 24")
	game.go_back()
	await frames(3)
	check(game.current.get_script() == load("res://ui/main_menu.gd"), "Voltar do arquivo vai ao menu")
	await clear_screen()


func _test_convoy() -> void:
	section("comboio, água e postos")
	var c := CampaignState.new()
	check(c.day == 1 and c.convoy_posto == "1-0" and c.survivors == CampaignState.START_SURVIVORS, "começa no dia 1, na cidade")
	check(PhaseDefs.postos("1").size() >= 3 and PhaseDefs.total_m() >= 28000.0, "trechos longos com postos (%d km)" % int(PhaseDefs.total_m() / 1000.0))
	var gaps_ok := true
	for id in PhaseDefs.ORDER:
		var ps: Array = PhaseDefs.postos(id)
		ps.append(float(PhaseDefs.get_phase(id)["length_m"]))
		for k in range(1, ps.size()):
			gaps_ok = gaps_ok and float(ps[k]) - float(ps[k - 1]) <= 1650.0
	check(gaps_ok, "nenhum pedaço entre postos passa de 1,65 km")
	check(not c.can_start_from("1-1"), "posto não liberado não serve de largada")
	c.free_posto("1-1")
	check(not c.can_start_from("1-1"), "posto acima do comboio só serve no dia seguinte")
	var rate0: float = c.water_rate()
	var rep: Dictionary = c.end_day()
	check(c.day == 2 and c.convoy_posto == "1-1" and c.start_posto == "1-1" and rep["convoy_to"] == "1-1", "de noite o comboio sobe até o posto liberado")
	check(is_equal_approx(c.water_m, CampaignState.WATER_START_M + rate0) and c.water_rate() > rate0, "a água sobe %d m no 1º dia e mais a cada dia (Normal)" % int(rate0))
	c.water_m = c.convoy_m() - 100.0
	rep = c.end_day()
	check(int(rep["lost"]) == CampaignState.LOSS_PER_NIGHT and c.survivors == CampaignState.START_SURVIVORS - CampaignState.LOSS_PER_NIGHT, "água no acampamento custa sobreviventes")
	check(c.water_m < c.convoy_m() and not c.campaign_lost, "no Normal a água para no acampamento e a subida segue")
	c.set_difficulty("cruel")
	rep = c.end_day()
	check(rep["game_over"] and c.campaign_lost, "no Cruel a água leva o comboio")
	var t := CampaignState.new()
	t.set_difficulty("tranquila")
	t.end_day()
	check(is_equal_approx(t.water_m, CampaignState.WATER_START_M), "no Tranquilo a água não sobe")
	# save
	var d := CampaignState.new()
	d.free_posto("2-0")
	d.free_posto("2-1")
	d.end_day()
	d.add_mark(1234.0)
	var back: RefCounted = CampaignState.from_dict(JSON.parse_string(JSON.stringify(d.to_dict())))
	check(back.day == 2 and back.convoy_posto == "2-1" and back.postos.size() == d.postos.size() and back.marks == [1234.0] and is_equal_approx(back.water_m, d.water_m), "dia, comboio, postos, água e cruzes vão para o save")
	d.gate_hp = 0.4
	check(is_equal_approx(CampaignState.from_dict(JSON.parse_string(JSON.stringify(d.to_dict()))).gate_hp, 0.4), "o estrago do portão fica no save")
	var old: RefCounted = CampaignState.from_dict({"stretch": 3, "runs": 4})
	check(old.posto_free("3-0") and old.convoy_posto == "3-0", "save antigo: o comboio já está no trecho alcançado")
	# na fase: posto reabastece e é liberado; largar de um posto
	await clear_screen()
	game.reset_state(TEST_SAVE)
	game.state.intro_seen = true
	var lv: Node2D = load("res://game/level.gd").new()
	lv.setup("1", {}, {"gore": true}, float(PhaseDefs.postos("1")[1]), -INF)
	root.add_child(lv)
	game.current = lv
	game.level = lv
	await frames(20)
	check(absf(lv.avatar.global_position.x - (lv.START_X + float(PhaseDefs.postos("1")[1]) * 10.0)) < 30.0, "larga do posto escolhido")
	check(lv.distance_m() < 5.0, "a distância conta a partir da largada")
	var nxt: Dictionary = lv.posto_items[1]
	lv.avatar.fuel = 1.0
	PhysicsServer2D.body_set_state(lv.avatar.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(float(nxt["x"]) + 4.0, lv.terrain.height_at(float(nxt["x"]) + 4.0) - 30.0)))
	lv.avatar.ignore_impacts(10)
	await frames(4)
	check(absf(lv.avatar.fuel - (1.0 + lv.avatar.fuel_max * lv.POSTO_FUEL)) < 2.0 and lv.postos_got == [nxt["id"]], "passar pelo posto devolve um resto de gasolina e o libera")
	check(lv.infected.size() < int(lv.phase["infected"]), "a horda nasce aos poucos (%d de %d)" % [lv.infected.size(), int(lv.phase["infected"])])
	await clear_screen()
	# mapa da montanha
	game.goto_map()
	await frames(3)
	var arch := 0
	for it: Dictionary in game.current.items:
		if it["kind"] == "arquivo":
			arch += 1
	check(game.current.get_script() == load("res://ui/mountain_map.gd") and arch == 24, "o mapa mostra os 24 arquivos")
	var hint: String = game.current.archive_hint(game.current.archives_of("2")[3])
	check(hint.contains(tr("só com propulsor").substr(0, 6)) or hint.length() > 10, "arquivo que falta tem dica (%s)" % hint)
	game.current.back_button.emit_signal("pressed")
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd"), "do mapa volta ao acampamento")
	await clear_screen()


func _test_cars() -> void:
	section("veículos achados na estrada")
	var c := CampaignState.new()
	check(c.cars == ["carro"] and c.vehicle == "carro", "começa só com o hatch")
	check(String(PhaseDefs.car_at("2-1")) == "picape" and String(PhaseDefs.car_at("1-1")) == "", "a picape espera num posto do trecho 2")
	c.set_vehicle("picape")
	check(c.vehicle == "carro", "não sai com veículo que não tem")
	check(c.find_car("picape") and not c.find_car("picape") and not c.has_car("picape"), "achar reboca a picape (fica pronta amanhã)")
	var rep: Dictionary = c.end_day()
	check(c.has_car("picape") and rep["cars_ready"] == ["picape"], "de noite a mecânica conserta")
	c.set_vehicle("picape")
	check(c.vehicle == "picape" and c.levels_for("picape").get(&"motor", 0) == 0, "picape com upgrades próprios")
	var back: RefCounted = CampaignState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(back.cars == ["carro", "picape"] and back.vehicle == "picape", "veículos e o escolhido vão para o save")
	var old: RefCounted = CampaignState.from_dict({"stretch": 6, "campaign_done": true, "runs": 9})
	check(old.has_car("picape") and old.has_car("trator") and old.has_car("caminhao"), "save antigo no fim da subida já tem os 3")
	var mid: RefCounted = CampaignState.from_dict({"stretch": 3, "runs": 9})
	check(mid.has_car("picape") and not mid.has_car("trator"), "save no trecho 3: só a picape")
	# na fase: o veículo escolhido sai, e passar pelo posto da picape a acha
	await clear_screen()
	game.reset_state(TEST_SAVE)
	game.state.intro_seen = true
	for k: StringName in RideProfiles.KINDS:
		game.state.cars = ["carro", "picape", "trator", "caminhao"]
		game.state.set_vehicle(String(k))
		game.state.start_posto = "1-0"
		game.state.free_posto("6-0")
		game.start_phase("6", 0.0)
		await frames(20)
		var lv: Node2D = game.level
		check(lv.avatar.kind == k and not lv.avatar.is_crashed and lv.avatar.integrity_frac() > 0.95, "%s sai e pousa inteiro" % k)
		await clear_screen()
	game.reset_state(TEST_SAVE)
	game.state.intro_seen = true
	var lv2: Node2D = load("res://game/level.gd").new()
	lv2.setup("2", {}, {"gore": true}, 0.0, -INF)
	root.add_child(lv2)
	game.current = lv2
	game.level = lv2
	await frames(10)
	var spot: Dictionary = {}
	for it: Dictionary in lv2.posto_items:
		if it["id"] == "2-1":
			spot = it
	check(spot.get("car", "") == "picape", "a picape está no posto")
	PhysicsServer2D.body_set_state(lv2.avatar.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(float(spot["x"]) + 4.0, lv2.terrain.height_at(float(spot["x"]) + 4.0) - 30.0)))
	lv2.avatar.ignore_impacts(10)
	await frames(4)
	check(lv2.cars_got == ["picape"], "passar pelo posto acha a picape")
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
	var ids: Array = touch.buttons.keys()
	ids.sort()
	check(ids == ["acelerar", "frear", "girar_frente", "girar_tras", "propulsor"], "5 botões: girar ×2, freio, acelerador e propulsor")
	var spin_b: Rect2 = touch.buttons["girar_tras"]["rect"]
	var spin_f: Rect2 = touch.buttons["girar_frente"]["rect"]
	var back: Rect2 = touch.buttons["frear"]["rect"]
	var fwd: Rect2 = touch.buttons["acelerar"]["rect"]
	var boost: Rect2 = touch.buttons["propulsor"]["rect"]
	check(spin_b.position.x < 40.0 and spin_b.end.y > 330.0 and spin_f.end.x < 200.0, "↺ ↻ no canto inferior esquerdo")
	check(fwd.end.x > 600.0 and fwd.end.y > 330.0 and fwd.size.x > back.size.x, "acelerador maior, no canto inferior direito")
	check(back.end.x < fwd.position.x and back.position.x > 320.0, "freio à esquerda do acelerador")
	check(boost.end.y < fwd.position.y and absf(boost.get_center().x - fwd.get_center().x) < 20.0, "propulsor logo acima do acelerador")
	check(not touch.has_boost, "sem propulsor instalado o botão fica apagado")
	_tap(touch, 0, "acelerar")
	check(Input.is_action_pressed("acelerar"), "▶ aperta acelerar")
	_tap(touch, 1, "propulsor")
	check(Input.is_action_pressed("acelerar") and Input.is_action_pressed("propulsor"), "dois dedos ao mesmo tempo")
	await frames(10)
	check(lv.avatar.throttle > 0.5 and lv.avatar.boost_held, "o carro lê o toque como lê o teclado")
	_tap(touch, 1, "propulsor", false)
	_tap(touch, 0, "frear")
	check(not Input.is_action_pressed("acelerar") and Input.is_action_pressed("frear"), "deslizar o dedo troca acelerador por freio")
	await frames(3)
	check(lv.avatar.throttle < -0.5, "freio é throttle negativo para o carro")
	_tap(touch, 4, "girar_tras")
	await frames(2)
	check(lv.avatar.tilt < -0.5, "↺ gira o carro para trás")
	_tap(touch, 4, "girar_tras", false)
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
	await frames(6)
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
	for key in ["locale", "touch", "sound", "volume", "music", "vibration", "effects", "gore", "resolution"]:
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
	var mus_bus := AudioServer.get_bus_index("Musica")
	var fx_bus := AudioServer.get_bus_index("Efeitos")
	check(mus_bus > 0 and fx_bus > 0, "barramentos Musica e Efeitos existem")
	var fx_db := AudioServer.get_bus_volume_db(fx_bus)
	var before := float(game.state.settings["music"])
	menu._cycle("music")
	check(float(game.state.settings["music"]) != before and AudioServer.get_bus_volume_db(fx_bus) == fx_db,
		"volume da música muda sem mexer nos efeitos (%.1f)" % float(game.state.settings["music"]))
	var reloaded := CampaignState.from_dict(game.state.to_dict())
	check(float(reloaded.settings["music"]) == float(game.state.settings["music"]), "volume da música é salvo")
	menu._open_about()
	await frames(2)
	var about: CanvasLayer = null
	for n in root.get_children():
		if n.get_script() == load("res://ui/about.gd"):
			about = n
	check(about != null, "Sobre abre por cima das configurações")
	var mark: TextureRect = about.find_child("IgnfLab", true, false) if about != null else null
	check(mark != null and mark.texture != null and mark.texture.get_width() > 0, "Sobre mostra a logo da IGNF Lab")
	# ferramentas do estúdio: 10 toques no ícone do jogo
	var dev := root.get_node("DevMenu")
	var icon: Control = about.find_child("LogoJogo", true, false) if about != null else null
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	for i in 9:
		icon.gui_input.emit(click)
	check(not dev.active, "9 toques no ícone não abrem as ferramentas")
	icon.gui_input.emit(click)
	check(dev.active, "10 toques no ícone abrem as ferramentas")
	var scrap_before: int = game.state.scrap
	dev._add_scrap()
	dev._set_all_upgrades(UpgradeDefs.MAX_LEVEL)
	check(game.state.scrap == scrap_before + 1000 and game.state.level_of(game.state.vehicle, &"motor") == UpgradeDefs.MAX_LEVEL, "ferramentas dão sucata e upgrades")
	dev._set_all_upgrades(0)
	check(game.state.level_of(game.state.vehicle, &"motor") == 0, "ferramentas tiram upgrades")
	game.state.scrap = scrap_before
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


func _test_hazards() -> void:
	section("perigos e sobreviventes na estrada")
	var ids := {}
	var total := 0
	for id in PhaseDefs.ORDER:
		var hs: Array = PhaseDefs.hazards(id)
		var kinds := {}
		for h: Dictionary in hs:
			kinds[h["kind"]] = true
			ids[h["id"]] = true
			total += 1
			for p in PhaseDefs.postos(id):
				check(absf(float(h["m"]) - float(p)) >= 200.0, "trecho %s: %s a %d m fica longe do posto de %d m" % [id, h["kind"], int(h["m"]), int(p)])
			check(float(h["m"]) < float(PhaseDefs.get_phase(id)["length_m"]) - 250.0, "trecho %s: %s antes do fim" % [id, h["kind"]])
		check(kinds.has("ponte") and kinds.has("viaduto") and kinds.has("sobrevivente"), "trecho %s tem ponte, viaduto e sobrevivente" % id)
	check(ids.size() == total, "ids dos perigos não se repetem")
	# resgatados ficam no save e somam ao comboio uma vez só
	var st := CampaignState.new()
	var before := st.survivors
	check(st.add_rescued("1-0") and not st.add_rescued("1-0") and st.survivors == before + 1, "sobrevivente resgatado soma uma vez")
	var back: RefCounted = CampaignState.from_dict(st.to_dict())
	check("1-0" in back.rescued and back.survivors == st.survivors, "resgatados voltam do save")
	# na fase: parar 2 s no sinalizador embarca; passar no posto deixa salvo
	var lv := await load_level("1")
	lv.god = true
	var v: RigidBody2D = lv.avatar
	var sv: Dictionary = {}
	for it: Dictionary in lv.hazard_items:
		if it["kind"] == "sobrevivente":
			sv = it
			break
	check(not sv.is_empty(), "trecho 1 tem sobrevivente na fase")
	# o carro parado junto dele
	var x0: float = sv["x"]
	v.global_position = Vector2(x0, lv.terrain.height_at(x0) - 14.0)
	v.linear_velocity = Vector2.ZERO
	v.ignore_impacts(6)
	await frames(200)
	check(lv.aboard.size() == 1 and sv["done"], "parado 2 s no sinalizador, o sobrevivente embarca")
	check(float(v.profile["drive_force"]) < float(RideProfiles.build(&"carro", {})["drive_force"]), "peso a bordo tira força")
	var bridge: Dictionary = {}
	for it: Dictionary in lv.hazard_items:
		if it["kind"] == "ponte":
			bridge = it
			break
	lv._break_bridge(bridge)
	check(bridge["broken"] and str(lv._tip).contains("km/h"), "ponte que cede diz o limite no fim da corrida")
	await clear_screen()


func _first_of(lv: Node2D, kind: String) -> Dictionary:
	for it: Dictionary in lv.hazard_items:
		if it["kind"] == kind:
			return it
	return {}


func _park(lv: Node2D, x: float) -> void:
	var v: RigidBody2D = lv.avatar
	v.global_position = Vector2(x, lv.terrain.height_at(x) - 14.0)
	v.linear_velocity = Vector2.ZERO
	v.angular_velocity = 0.0
	v.rotation = 0.0
	v.ignore_impacts(6)


func _test_manada_tunnel() -> void:
	section("manada e túnel de mina")
	# a manada do trecho 2: quem para na reta é alcançado
	var lv := await load_level("2")
	var m := _first_of(lv, "manada")
	check(not m.is_empty(), "trecho 2 tem a reta da manada")
	_park(lv, float(m["x"]) + 20.0)
	await frames(10)
	check(int(m["state"]) == 1 and lv.chasing, "a manada aparece atrás do carro no começo da reta")
	var before: float = lv.avatar.integrity
	await frames(330)
	check(lv.avatar.integrity < before - 40.0, "parado na reta, a manada alcança e destrói o carro (%.0f → %.0f)" % [before, lv.avatar.integrity])
	check(str(lv._tip).contains("km/h"), "a dica do fim explica a manada")
	# outra corrida: quem segue até o fim da reta se livra dela
	lv = await load_level("2")
	m = _first_of(lv, "manada")
	_park(lv, float(m["x"]) + 20.0)
	await frames(10)
	_park(lv, float(m["x1"]) + 20.0)
	await frames(10)
	check(int(m["state"]) == 2 and not lv.chasing, "no fim da reta a manada fica para trás")
	# túnel do trecho 3: escuro, desaba atrás e o teto machuca quem salta
	lv = await load_level("3")
	var tn := _first_of(lv, "tunel")
	check(not tn.is_empty(), "trecho 3 tem túnel de mina")
	_park(lv, float(tn["x"]) + 300.0)
	await frames(80)
	check(lv._dark > 0.9, "dentro do túnel fica escuro (%.2f)" % lv._dark)
	check(tn["collapsed"], "a entrada desaba depois que o carro passa")
	var hp: float = lv.avatar.integrity
	lv.avatar.linear_velocity = Vector2(120, -520)
	await frames(30)
	check(lv.avatar.integrity < hp and str(lv._tip).contains("túnel"), "saltar no túnel bate no teto (%.0f → %.0f)" % [hp, lv.avatar.integrity])
	lv = await load_level("3")
	tn = _first_of(lv, "tunel")
	_park(lv, float(tn["x"]) + 300.0)
	await frames(80)
	_park(lv, float(tn["x1"]) + 300.0)
	await frames(80)
	check(lv._dark < 0.1, "fora do túnel volta a claridade")
	await clear_screen()
	# só acelerando não passa do túnel; freando passa
	var full := UpgradeDefs.empty_levels()
	for s in UpgradeDefs.SLOTS:
		full[s] = UpgradeDefs.MAX_LEVEL
	var blind := await _autopilot_run(full, "3", false, 1450.0, 40.0)
	print("  túnel só acelerando: %d m, %s" % [int(blind["dist_abs"]), blind["msg"]])
	check(float(blind["dist_abs"]) < 1700.0, "só acelerando não passa do túnel (%d m, %s)" % [int(blind["dist_abs"]), blind["msg"]])
	var careful := await _autopilot_run(full, "3", true, 1450.0, 40.0)
	print("  túnel freando: %d m" % int(careful["dist_abs"]))
	check(float(careful["dist_abs"]) > 1750.0 and not careful["crashed"], "freando, o carro passa pelo túnel (%d m)" % int(careful["dist_abs"]))
