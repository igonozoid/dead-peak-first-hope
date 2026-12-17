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
	_test_campaign()
	_test_save()
	_test_console()
	_test_terrain()
	_test_painter()
	_test_i18n()
	_test_audio()
	await _test_walker()
	await _test_vehicles()
	await _test_autopilot()
	await _test_moto_run()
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
	section("perfis de duas rodas")
	for k in RideProfiles.KINDS:
		var p := RideProfiles.build(k)
		check(p["kind"] == k and float(p["wheelbase"]) > 0.0 and float(p["ride_height"]) > float(p["wheel_radius"]),
			"perfil %s válido" % k)
	check(float(RideProfiles.BASE[RideProfiles.SKATE]["rolling_drag"]) < float(RideProfiles.BASE[RideProfiles.BICICLETA]["rolling_drag"]),
		"skate tem menos atrito de rolagem que bicicleta (embalo)")
	check(float(RideProfiles.BASE[RideProfiles.SKATE]["jump_impulse"]) > float(RideProfiles.BASE[RideProfiles.PATINETE]["jump_impulse"]),
		"skate salta mais alto que patinete")
	check(float(RideProfiles.build(RideProfiles.BICICLETA)["stamina"]) > 0.0, "bicicleta usa fôlego")
	var lv := UpgradeDefs.empty_levels()
	var base := RideProfiles.build(RideProfiles.MOTO, lv)
	var effects := {&"motor": "max_speed", &"transmissao": "drive_force", &"pneus": "grip", &"tanque": "fuel",
		&"grade": "armor", &"propulsor": "boost", &"arma": "gun_rate"}
	for s: StringName in effects:
		var up := lv.duplicate()
		up[s] = 2
		var p := RideProfiles.build(RideProfiles.MOTO, up)
		check(float(p[effects[s]]) > float(base[effects[s]]), "upgrade %s melhora %s" % [s, effects[s]])
	check(float(base["boost"]) == 0.0 and float(base["gun_rate"]) == 0.0, "moto de fábrica sem propulsor nem arma")
	var skate_up := RideProfiles.build(RideProfiles.SKATE, {&"motor": 4})
	check(float(skate_up["max_speed"]) == float(RideProfiles.BASE[RideProfiles.SKATE]["max_speed"]), "veículos leves ignoram upgrades")


func _test_campaign() -> void:
	section("campanha")
	var s := CampaignState.new()
	check(s.current_phase_id() == "0.1" and not s.is_prologue_done(), "novo jogo começa na fase 0.1")
	for i in 4:
		s.complete_prologue_phase()
	check(s.is_prologue_done() and s.current_phase_id() == "1", "4 fases concluem o prólogo")
	s.complete_prologue_phase()
	check(s.prologue_phase == CampaignState.PROLOGUE_DONE, "prólogo não passa do fim")
	check(not s.buy("moto", &"motor"), "sem sucata não compra")
	s.scrap = 1000
	check(s.buy("moto", &"motor") and s.level_of("moto", &"motor") == 1 and s.scrap == 880, "compra motor 1 por 120")
	check(not s.buy("moto", &"xyz"), "slot inválido não compra")
	s.scrap = 100000
	for i in 10:
		s.buy("moto", &"motor")
	check(s.level_of("moto", &"motor") == UpgradeDefs.MAX_LEVEL, "nível para no máximo")
	check(s.next_cost("moto", &"motor") == -1 and not s.can_buy("moto", &"motor"), "nível máximo não tem próximo custo")
	var before := s.scrap
	var reward := s.record_run(200.0, 5, 1)
	check(reward == 100 + 30 + 15 and s.scrap == before + reward and s.runs == 1 and s.best_distance_m == 200.0, "registra corrida e soma sucata")
	s.set_act(9)
	check(s.act == CampaignState.MAX_ACT, "ato limitado a 3")


func _test_save() -> void:
	section("save")
	var s := CampaignState.new()
	s.scrap = 321
	s.prologue_phase = 2
	s.upgrades["moto"][&"grade"] = 3
	s.settings["locale"] = "es"
	var d := s.to_dict()
	var r: RefCounted = CampaignState.from_dict(JSON.parse_string(JSON.stringify(d)))
	check(r.scrap == 321 and r.prologue_phase == 2 and r.level_of("moto", &"grade") == 3 and r.settings["locale"] == "es",
		"to_dict/from_dict preserva o estado via JSON")
	check(SaveSystem.save(s, TEST_SAVE) and SaveSystem.exists(TEST_SAVE), "salva em arquivo")
	var loaded: RefCounted = SaveSystem.load_state(TEST_SAVE)
	check(loaded.scrap == 321 and loaded.level_of("moto", &"grade") == 3, "carrega do arquivo")
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{isto não é json")
	f.close()
	var fresh: RefCounted = SaveSystem.load_state(TEST_SAVE)
	check(fresh.scrap == 0 and fresh.prologue_phase == 0, "save corrompido vira jogo novo")
	var hacked: RefCounted = CampaignState.from_dict({"scrap": -50, "prologue_phase": 99, "upgrades": {"moto": {"motor": 99}}})
	check(hacked.scrap == 0 and hacked.prologue_phase == 4 and hacked.level_of("moto", &"motor") == 4, "valores absurdos são limitados")
	SaveSystem.erase(TEST_SAVE)
	check(not SaveSystem.exists(TEST_SAVE), "apaga o save de teste")


class FakeHost extends RefCounted:
	var god_mode := false
	var refilled := 0
	var act_goto := 0
	var phase_goto := -1

	func set_god(on: bool) -> void:
		god_mode = on

	func refill_fuel() -> void:
		refilled += 1

	func goto_act(n: int) -> void:
		act_goto = n

	func goto_phase(i: int) -> void:
		phase_goto = i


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
	check(s.act == 2 and h.act_goto == 2 and s.is_prologue_done(), "ato N muda o ato e pula o prólogo")
	check(ConsoleCommands.execute("ato 7", s, h).begins_with("uso") and s.act == 2, "ato inválido é recusado")
	ConsoleCommands.execute("fase 0.3", s, h)
	check(s.prologue_phase == 2 and h.phase_goto == 2, "fase 0.3 pula para a patinete")
	ConsoleCommands.execute("desbloquear_tudo", s, h)
	check(s.unlocked_all and s.is_prologue_done(), "desbloquear_tudo")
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
	section("visual da moto por upgrades")
	var lv := UpgradeDefs.empty_levels()
	var ids := func(levels: Dictionary) -> Array:
		return Painter.moto_parts(levels).map(func(p: Dictionary) -> String: return "%s%d" % [p["id"], p["level"]])
	var base: Array = ids.call(lv)
	check(not base.has("grade1") and not base.has("arma1") and not base.has("propulsor1"), "moto de fábrica sem grade, arma e propulsor")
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
	for s in ["thud", "splat", "swing", "crash", "crate", "gun", "buy", "click", "vento"]:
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


func _test_walker() -> void:
	section("fase 0.1 a pé")
	var lv := await load_level("0.1")
	var w: CharacterBody2D = lv.avatar
	check(w.is_on_floor(), "Kaelen nasce no chão")
	Input.action_press("acelerar")
	await frames(40)
	check(w.velocity.x > 100.0, "corre para a direita (%.0f px/s)" % w.velocity.x)
	Input.action_press("cima")
	await frames(2)
	Input.action_release("cima")
	await frames(6)
	check(w.velocity.y < -100.0 and not w.is_on_floor(), "salta")
	Input.action_release("acelerar")
	await frames(60)
	check(w.is_on_floor(), "aterrissa")
	# infectado na frente leva bastão
	var z: Node2D = lv.infected[0]
	z.position.x = w.global_position.x + 14.0
	w.facing = 1
	var kills_before: int = lv.kills
	Input.action_press("propulsor")
	await frames(2)
	Input.action_release("propulsor")
	await frames(4)
	check(not z.is_alive() and lv.kills == kills_before + 1, "bastão abate o infectado à frente")
	var start_pos: Vector2 = z.pieces[0][0] if z.pieces.size() > 0 else Vector2.ZERO
	await frames(10)
	check(z.pieces.size() == 5 and z.pieces[0][0] != start_pos, "corpo se desmonta em pedaços que voam")
	# levar dano
	var z2: Node2D = lv.infected[1]
	z2.position.x = w.global_position.x + 2.0
	await frames(3)
	check(w.hp == w.MAX_HP - 1, "infectado encostando tira vida")
	await frames(3)
	check(w.hp == w.MAX_HP - 1, "invulnerabilidade breve após dano")
	if is_instance_valid(z2) and z2.is_alive():
		z2.kill(Vector2.ZERO)
	var result := [{}]
	lv.finished.connect(func(r: Dictionary) -> void: result[0] = r)
	w.invuln = 0.0
	w.hp = 1
	w.hurt(w.global_position.x + 5.0)
	await frames(120)
	check(result[0].get("outcome", "") == "failed", "morrer no prólogo reinicia a fase")


func _test_vehicles() -> void:
	for id in ["0.2", "0.3", "0.4", "1"]:
		section("física duas rodas: fase " + id)
		var lv := await load_level(id)
		var v: RigidBody2D = lv.avatar
		await frames(30)
		check(v.wheel_contact[0] and v.wheel_contact[1], "%s assenta com as duas rodas" % v.kind)
		check(absf(v.rotation) < 0.2 and not v.is_crashed, "%s nivelado e inteiro" % v.kind)
		var gap: float = lv.terrain.height_at(v.global_position.x) - v.global_position.y
		check(gap > float(v.profile["wheel_radius"]) and gap < float(v.profile["ride_height"]) + 4.0,
			"suspensão sustenta o chassi (%.1f px acima do chão)" % gap)
		var x0 := v.global_position.x
		Input.action_press("acelerar")
		await frames(90)
		check(v.speed_along > 60.0 and v.global_position.x > x0 + 50.0, "%s acelera (%.0f px/s)" % [v.kind, v.speed_along])
		Input.action_release("acelerar")
		if v.kind == RideProfiles.BICICLETA:
			check(v.stamina < v.stamina_max, "pedalar gasta fôlego (%.0f)" % v.stamina)
			var st: float = v.stamina
			await frames(60)
			check(v.stamina > st, "fôlego recupera sem pedalar")
			v.stamina = 0.0
			v.exhausted = true
			check(v.drive_factor() < 0.5, "sem fôlego a pedalada fica fraca")
		if v.kind == RideProfiles.MOTO:
			check(v.fuel < v.fuel_max, "moto gasta combustível (%.1f)" % v.fuel)
			check(v.rpm > 1000.0 and v.gear >= 1, "RPM e marcha calculados (%.0f rpm, %dª)" % [v.rpm, v.gear])
			v.fuel = 0.0
			check(not v.can_drive(), "sem combustível não acelera")
			v.refill()
			check(v.fuel == v.fuel_max, "combustivel enche o tanque")
		Input.action_press("frear")
		await frames(90)
		Input.action_release("frear")
		check(v.speed_along < 40.0, "%s freia (%.0f px/s)" % [v.kind, v.speed_along])
		if float(v.profile["jump_impulse"]) > 0.0:
			await frames(20)
			Input.action_press("cima")
			await frames(1)
			Input.action_release("cima")
			await frames(8)
			check(not v.is_grounded() and v.linear_velocity.y < -40.0, "%s salta com W" % v.kind)
			await frames(60)
		# controle de inclinação no ar
		v.global_position += Vector2(0, -120)
		v.linear_velocity = Vector2(60, 0)
		v.angular_velocity = 0.0
		v.rotation = 0.0
		await frames(2)
		Input.action_press("cima")
		await frames(12)
		Input.action_release("cima")
		check(v.angular_velocity < -0.5, "%s inclina o nariz para cima no ar (%.2f)" % [v.kind, v.angular_velocity])
		v.angular_velocity = 0.0
		Input.action_press("baixo")
		await frames(12)
		Input.action_release("baixo")
		check(v.angular_velocity > 0.5, "%s inclina o nariz para baixo no ar" % v.kind)
		await frames(90)


func _test_autopilot() -> void:
	# Pilota cada fase do prólogo do início ao fim como um jogador simples:
	# segura D, pula destroços à frente, nivela no ar e descansa o fôlego.
	# Em modo god (sem dano); se capotar, o piloto "levanta" o veículo e isso
	# conta como uma recuperação. Garante que o terreno gerado é atravessável.
	for id in ["0.1", "0.2", "0.3", "0.4"]:
		section("piloto automático fase " + id)
		var lv := await load_level(id)
		lv.set_god(true)
		var result := [{}]
		lv.finished.connect(func(r: Dictionary) -> void: result[0] = r)
		var a: Node2D = lv.avatar
		var limit := 60 * 120
		var n := 0
		var stuck := 0
		var recoveries := 0
		var last_x: float = a.global_position.x
		Input.action_press("acelerar")
		while result[0].is_empty() and n < limit:
			await frames(5)
			n += 5
			var x: float = a.global_position.x
			stuck = stuck + 1 if x - last_x < 2.0 else 0
			last_x = x
			var ahead := false
			for d in lv.debris:
				var dx: float = d.global_position.x - x
				if dx > 0.0 and dx < 46.0:
					ahead = true
			var grounded: bool = a.is_on_floor() if a is CharacterBody2D else a.is_grounded()
			if grounded and (ahead or stuck >= 6):
				Input.action_press("cima")
				await frames(2)
				Input.action_release("cima")
				n += 2
			if a is RigidBody2D:
				var v: RigidBody2D = a
				var rot := wrapf(v.rotation, -PI, PI)
				if not grounded and absf(rot) > 0.5:
					Input.action_press("cima" if rot > 0.0 else "baixo")
					await frames(3)
					Input.action_release("cima")
					Input.action_release("baixo")
					n += 3
				if stuck >= 12 and absf(rot) > 1.0:
					v.rotation = 0.0
					v.angular_velocity = 0.0
					v.global_position.y = lv.terrain.height_at(x) - float(v.profile["ride_height"]) - 4.0
					recoveries += 1
					stuck = 0
		Input.action_release("acelerar")
		check(result[0].get("outcome", "") == "complete", "fase %s concluída (%.1f s de jogo, %d m)" % [id, n / 60.0, int(lv.distance_m())])
		check(recoveries <= 2, "fase %s com no máximo 2 capotadas do piloto simples (%d)" % [id, recoveries])


func _test_moto_run() -> void:
	section("corrida de moto no Ato I")
	game.reset_state(TEST_SAVE)
	game.state.prologue_phase = CampaignState.PROLOGUE_DONE
	await clear_screen()
	game.start_phase("1")
	await frames(20)
	var lv: Node2D = game.level
	check(lv != null and lv.phase_id == "1", "Ato I carregado pelo Game")
	var v: RigidBody2D = lv.avatar
	check(v.kind == RideProfiles.MOTO, "Ato I usa a moto")
	# atropelar um infectado em velocidade
	var z: Node2D = lv.infected[0]
	Input.action_press("acelerar")
	await frames(120)
	z.position.x = v.global_position.x + 30.0
	var speed_before := v.linear_velocity.length()
	await frames(10)
	check(not z.is_alive(), "moto em velocidade atropela infectado")
	check(lv.kills >= 1, "abate contado")
	check(v.linear_velocity.length() < speed_before * 1.05, "atropelar custa velocidade")
	# caixa de sucata
	var c: Dictionary = lv.crates[0]
	c["x"] = v.global_position.x + 25.0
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


func _test_garage() -> void:
	section("garagem")
	game.reset_state(TEST_SAVE)
	game.state.prologue_phase = CampaignState.PROLOGUE_DONE
	await clear_screen()
	game.goto_garage()
	await frames(3)
	var g: Control = game.current
	check(g.slot_buttons.size() == 7, "7 slots na tela")
	check(not g._buy(&"grade"), "sem sucata a compra falha")
	game.state.scrap = 2000
	g.refresh()
	var before := Painter.moto_parts(game.state.levels_for("moto")).size()
	check(g._buy(&"grade"), "compra grade frontal")
	check(game.state.level_of("moto", &"grade") == 1 and game.state.scrap == 2000 - UpgradeDefs.cost(&"grade", 1), "nível e sucata atualizados")
	check(Painter.moto_parts(game.state.levels_for("moto")).size() == before + 1, "a grade aparece na moto")
	check(g.slot_buttons[&"grade"].text.contains("■"), "botão mostra o nível comprado")
	check(g._buy(&"arma") and g._buy(&"propulsor") and g._buy(&"motor"), "compra arma, propulsor e motor")
	await frames(2)
	var prof := RideProfiles.build(RideProfiles.MOTO, game.state.levels_for("moto"))
	check(float(prof["gun_rate"]) > 0.0 and float(prof["boost"]) > 0.0, "upgrades valem na próxima corrida")
	# a corrida com a arma de teto atira sozinha e o propulsor empurra
	g.run_button.emit_signal("pressed")
	await frames(30)
	var lv: Node2D = game.level
	check(lv != null and lv.phase_id == "1", "Correr! inicia o Ato I")
	var v: RigidBody2D = lv.avatar
	check(v.boost_max > 0.0, "moto chega com propulsor")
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
	check(lv.avatar.fuel == lv.avatar.fuel_max, "combustivel reabastece a moto")
	console.run("god")
	console.toggle()
	check(not console.is_open() and not paused, "console fecha e despausa")


func _test_flow() -> void:
	section("fluxo de telas do prólogo")
	await clear_screen()
	game.reset_state(TEST_SAVE)
	game.goto_menu()
	await frames(3)
	check(game.current.get_script() == load("res://ui/main_menu.gd"), "menu principal")
	check(game.current.buttons["missoes"].disabled, "modos fora do slice desabilitados")
	game.start_game()
	await frames(3)
	check(game.current.get_script() == load("res://ui/story_card.gd"), "novo jogo abre a cartela da fase 0.1")
	game.current._go()
	await frames(5)
	check(game.level != null and game.level.phase_id == "0.1", "cartela inicia a fase 0.1")
	for expected in ["0.2", "0.3", "0.4"]:
		game.level._outcome = "complete"
		game.level._emit_finished()
		await frames(3)
		game.current._go()
		await frames(5)
		check(game.level != null and game.level.phase_id == expected, "concluir avança para %s" % expected)
	game.level._outcome = "failed"
	game.level._emit_finished()
	await frames(5)
	check(game.level != null and game.level.phase_id == "0.4", "falhar repete a fase")
	game.level._outcome = "complete"
	game.level._emit_finished()
	await frames(3)
	check(game.state.is_prologue_done() and game.current.get_script() == load("res://ui/story_card.gd"), "fim do prólogo: cartela da oficina")
	game.current._go()
	await frames(3)
	check(game.current.get_script() == load("res://ui/garage.gd"), "oficina leva à garagem da moto")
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
	check(touch.mode == "moto", "moto mostra os botões da moto")
	_tap(touch, 0, "acelerar")
	check(Input.is_action_pressed("acelerar"), "▶ aperta acelerar")
	_tap(touch, 1, "cima")
	check(Input.is_action_pressed("acelerar") and Input.is_action_pressed("cima"), "dois dedos ao mesmo tempo")
	await frames(10)
	check(lv.avatar.throttle > 0.5 and lv.avatar.pitch > 0.5, "a moto lê o toque como lê o teclado")
	_tap(touch, 0, "frear")
	check(not Input.is_action_pressed("acelerar") and Input.is_action_pressed("frear"), "deslizar o dedo troca ▶ por ◀")
	_tap(touch, 2, "frear")
	_tap(touch, 0, "frear", false)
	check(Input.is_action_pressed("frear"), "ação segue apertada enquanto outro dedo segura")
	_tap(touch, 2, "frear", false)
	_tap(touch, 1, "cima", false)
	check(not Input.is_action_pressed("frear") and not Input.is_action_pressed("cima"), "soltar libera as ações")
	touch._finger(3, Vector2(320, 180), true)
	check(touch._held.is_empty(), "toque fora dos botões não aperta nada")
	touch._finger(3, Vector2(320, 180), false)
	_tap(touch, 0, "propulsor")
	game.toggle_pause()
	await process_frame
	check(not Input.is_action_pressed("propulsor"), "pausar solta os botões")
	game.toggle_pause()
	game.state.settings["touch"] = "off"
	await frames(3)
	check(not touch.visible and not lv.hud.touch_layout, "opção desligada esconde os controles")
	game.state.settings["touch"] = "on"
	lv = await load_level("0.1")
	await frames(3)
	touch = lv.touch
	check(touch.mode == "pe", "a pé mostra os botões a pé")
	check(touch.button_at((touch.buttons["baixo"]["rect"] as Rect2).get_center()) == "", "a pé não tem botão de inclinar")
	_tap(touch, 0, "acelerar")
	await frames(20)
	check(lv.avatar.velocity.x > 10.0, "Kaelen anda com o toque")
	_tap(touch, 0, "acelerar", false)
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
