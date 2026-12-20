extends Node2D
## Uma fase jogável: monta terreno, fundo, iluminação, o carro, infectados,
## obstáculos de vários materiais e caixas; resolve colisões de gameplay,
## gore, dano e destruição do carro, tremor de tela e pausa de impacto, e avisa
## o fim com `finished`.

signal finished(result: Dictionary)

const Balance := preload("res://core/balance.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")
const Painter := preload("res://gfx/vehicle_painter.gd")
const TerrainGen := preload("res://game/terrain_gen.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")
const TerrainScript := preload("res://game/terrain.gd")
const VehicleScript := preload("res://game/vehicle.gd")
const InfectedScript := preload("res://game/infected.gd")
const DebrisScript := preload("res://game/debris.gd")
const PropsScript := preload("res://game/props.gd")
const CarPiece := preload("res://game/car_piece.gd")
const Fx := preload("res://gfx/fx.gd")
const PostFx := preload("res://gfx/post_fx.gd")
const Textures := preload("res://gfx/textures.gd")
const Backdrop := preload("res://gfx/backdrop.gd")
const HudScript := preload("res://ui/hud.gd")
const TouchControls := preload("res://ui/touch_controls.gd")
const EngineSynth := preload("res://audio/engine_synth.gd")
const P := preload("res://gfx/palette.gd")
const Archives := preload("res://core/archives.gd")
const GateScript := preload("res://game/gate.gd")

const START_X := 80.0
const RUN_END_DELAY := 1.6
const STALL_SPEED := 8.0
const STALL_TIME := 2.0
const STALL_PROGRESS_PX := 24.0
const RAMP_CLEAR := 170.0  # nada de obstáculo perto das rampas
const MAX_DECALS := 90
const HORDE_DAMAGE := 0.7  # por infectado atropelado (× peso)
const CLAW_DPS := 2.5  # infectado agarrado no carro parado
const ARCHIVE_PICK := 28.0  # raio para pegar um Arquivo Soviético (px do centro do carro)

var phase_id := "1"
var phase: Dictionary = {}
var levels: Dictionary = {}
var settings: Dictionary = {}
var god := false

var terrain: TerrainScript
var avatar: RigidBody2D  # o carro
var camera: Camera2D
var _cam_track := Vector2.INF
var _cam_look := Vector2.ZERO
var hud: Control
var touch: Control  # controles por toque (escondidos quando desligados)
var fx: Node2D
var infected: Array = []
var crates: Array = []  # caixas de madeira (sucata): itens de props
var debris: Array = []
var props: Node2D
var ground_fx: Node2D
var decal_layer: Node2D
var _hud_tick := 0
var post: CanvasLayer
var effects := true
var gore := true
## manchas no chão: [pos, raio, cor, rot]
var decals: Array = []
var pieces_spawned := 0
var shake := 0.0
var _shake_t := 0.0
var _shake_last := 0
var _scrape_cd := 0.0
var _impact_cd := 0.0
var goal_x := 0.0
var kills := 0
var crates_broken := 0
var ended := false
var _end_timer := -1.0
var _outcome := ""
var _reason := ""
## dica do que daria para fazer melhor, mostrada no resumo
var _tip := ""
var _stall := 0.0
var _stall_x := 0.0
var _gun_cd := 0.0
var _tracers: Array = []  # [from, to, t]
var _rng := RandomNumberGenerator.new()
var _max_x := START_X
## Arquivos Soviéticos do trecho: {id, pos, taken (já no save), got (nesta tentativa)}
var archive_items: Array = []
var archives_got: Array = []
var gate: StaticBody2D  # portão do Setor 4 (só no último trecho)
## Resistência do portão ao largar (a estrada lembra das pancadas de ontem).
var gate_hp_start := 1.0
## Veículo que sai hoje e os que o comboio já tem (para não achar de novo).
var vehicle_kind: StringName = RideProfiles.CARRO
var owned_cars: Array = []
var cars_got: Array = []
## Perigos e sobreviventes do trecho: {id, kind, x, x1, y, warned, broken, t, done}
var hazard_items: Array = []
var hazard_layer: Node2D
## sobreviventes a bordo nesta tentativa (ids) e os já salvos antes
var aboard: Array = []
## deixados num posto nesta tentativa: ficam salvos mesmo se o carro capotar depois
var delivered: Array = []
var rescued_before: Array = []
## mostra a dica de controles na largada (só no começo da campanha)
var show_controls := true
const RESCUE_TIME := 2.0
const RESCUE_REACH := 60.0
const VIA_CLEAR := 64.0
var _cm: CanvasModulate
var _cm_base := Color.WHITE
var _dark := 0.0  # 0 = céu aberto, 1 = dentro do túnel
var chasing := false  # manada correndo atrás do carro
var _cam_back := 0.0
var _backdrop: Node2D  # vão livre sob o viaduto (px)
var _gate_tip := false
## de onde a tentativa larga (m desde o começo do trecho: um posto liberado)
var start_m := 0.0
var start_x := START_X
## Postos de gasolina do trecho: {id, x, k, free (já liberado), got (nesta tentativa)}
var posto_items: Array = []
var postos_got: Array = []
## Onde está a água (x do mundo; -INF = longe, lá embaixo)
var water_x := -INF
## infectados ainda por criar (x em ordem): só nascem perto do carro
var _horde_queue: Array = []
var _horde_next := 0
var posto_layer: Node2D
var horde_ahead := 900.0  # px à frente do carro em que um infectado nasce
const HORDE_BEHIND := 1400.0
const POSTO_FUEL := 0.4  # fração do tanque que um posto devolve  # px atrás do carro em que ele some


func setup(id: String, upgrade_levels: Dictionary = {}, game_settings: Dictionary = {}, from_m: float = 0.0, water_abs_m: float = -INF) -> void:
	phase_id = id
	phase = PhaseDefs.get_phase(id)
	levels = upgrade_levels
	settings = game_settings
	start_m = from_m
	if water_abs_m > -1e8:
		water_x = START_X + (water_abs_m - PhaseDefs.start_m(id)) * Balance.PX_PER_M


func _ready() -> void:
	if phase.is_empty():
		phase = PhaseDefs.get_phase(phase_id)
	_rng.seed = int(phase["seed"]) * 31 + 7
	effects = bool(settings.get("effects", true))
	gore = bool(settings.get("gore", true))
	var style: String = phase.get("style", "montanha")
	var result := TerrainGen.generate(int(phase["seed"]), PhaseDefs.terrain_config(phase_id))
	var bd := Backdrop.new()
	add_child(bd)
	_backdrop = bd
	bd.build(style, float(phase["night"]), result["points"][0].y + 40.0)
	terrain = TerrainScript.new()
	var tcfg := PhaseDefs.terrain_config(phase_id)
	terrain.ramp_len = maxf(float(tcfg.get("ramp_len", 128.0)), float(tcfg.get("ramp_h", 34.0)) * TerrainGen.MAX_RAMP_RATIO)
	add_child(terrain)
	terrain.build(result, style)
	goal_x = START_X + float(phase["length_m"]) * Balance.PX_PER_M
	start_x = START_X + clampf(start_m, 0.0, float(phase["length_m"]) - 200.0) * Balance.PX_PER_M
	_max_x = start_x
	var cm := CanvasModulate.new()
	var night: float = phase["night"]
	cm.color = Color(1, 1, 1).lerp(Color(0.32, 0.36, 0.48), night)
	add_child(cm)
	_cm = cm
	_cm_base = cm.color
	ground_fx = GroundFx.new()
	ground_fx.level = self
	ground_fx.z_index = 1
	add_child(ground_fx)
	decal_layer = DecalLayer.new()
	decal_layer.level = self
	decal_layer.z_index = 1
	add_child(decal_layer)
	_spawn_debris()
	props = PropsScript.new()
	props.terrain_points = terrain.points
	props.z_index = 2
	add_child(props)
	props.hit.connect(_on_prop_hit)
	_spawn_postos()
	_spawn_hazards()
	var rv := RavineLayer.new()
	rv.level = self
	rv.z_index = -1
	add_child(rv)
	var hl := HazardLayer.new()
	hl.level = self
	hl.z_index = 3
	add_child(hl)
	hazard_layer = hl
	var pl := PostoLayer.new()
	posto_layer = pl
	pl.level = self
	pl.z_index = 0
	add_child(pl)
	var water := WaterLayer.new()
	water.level = self
	water.z_index = 6
	add_child(water)
	_spawn_crates()
	_spawn_props()
	_spawn_avatar()
	_spawn_infected()
	_spawn_archives()
	if PhaseDefs.is_final(phase_id):
		_spawn_gate()
	fx = FxLayer.new()
	fx.level = self
	fx.z_index = 5
	add_child(fx)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	camera.global_position = avatar.global_position
	add_child(camera)
	camera.make_current()
	_add_motes()
	if float(phase.get("snow", 0.0)) > 0.0:
		_add_snow(float(phase["snow"]))
	if effects:
		post = PostFx.new()
		add_child(post)
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	hud = HudScript.new()
	hud_layer.add_child(hud)
	var game := get_node_or_null("/root/Game")
	if game != null:
		hud.pause_pressed.connect(game.toggle_pause)
	touch = TouchControls.new()
	hud_layer.add_child(touch)
	touch.visible = game != null and game.touch_controls_enabled()
	hud.touch_layout = touch.visible
	# os controles só no primeiro dia; depois, o subtítulo do trecho e por menos tempo
	var hint: String = phase.get("subtitle", "")
	if show_controls:
		hint = phase["touch_hint"] if touch.visible and phase.has("touch_hint") else phase.get("hint", hint)
	if start_m > 1.0:
		hint = tr("Largando do posto a %d m") % int(start_m)
	hud.show_message(tr(phase["title"]) + "\n" + tr(hint), 5.0 if show_controls else 2.5)


func _spawn_avatar() -> void:
	var y := terrain.height_at(start_x)
	var prof := RideProfiles.build(vehicle_kind, levels)
	var v := VehicleScript.new()
	v.setup(prof)
	v.ramp_lips = terrain.ramps
	v.ramp_len = terrain.ramp_len
	v.position = Vector2(start_x, y - float(prof["ride_height"]) - 2.0)
	v.crashed.connect(_on_crashed)
	v.landed.connect(_on_landed)
	v.damaged.connect(_on_damaged)
	v.part_lost.connect(_on_part_lost)
	v.destroyed.connect(_on_destroyed)
	v.impact.connect(_on_impact)
	avatar = v
	var eng := EngineSynth.new()
	eng.vehicle = v
	v.add_child(eng)
	avatar.god = god
	add_child(avatar)


## A horda do trecho inteiro é sorteada no começo (sempre igual), mas cada
## infectado só vira nó quando a câmera chega perto: um trecho de 6 km tem
## ~300, e o celular não aguenta todos vivos de uma vez.
func _spawn_infected() -> void:
	var count: int = phase["infected"]
	for i in count:
		var x := lerpf(START_X + 260.0, goal_x - 60.0, (i + _rng.randf_range(0.1, 0.9)) / maxf(count, 1))
		var seed := _rng.randi()
		if x > start_x + 260.0:
			_horde_queue.append([x, seed])
	_update_horde()


func _update_horde() -> void:
	var ax := avatar.global_position.x
	while _horde_next < _horde_queue.size() and float(_horde_queue[_horde_next][0]) < ax + horde_ahead:
		var q: Array = _horde_queue[_horde_next]
		_horde_next += 1
		var zr := RandomNumberGenerator.new()
		zr.seed = int(q[1])
		var z := InfectedScript.new()
		z.setup(terrain.points, float(q[0]), zr, float(phase.get("uniform", 0.0)))
		z.target = avatar
		z.gore = gore
		z.splattered.connect(add_decal)
		add_child(z)
		infected.append(z)
	# os que ficaram muito para trás saem da árvore
	if _hud_tick % 30 == 0:
		var keep: Array = []
		for z in infected:
			if not is_instance_valid(z):
				continue
			if z.global_position.x < ax - HORDE_BEHIND:
				z.queue_free()
			else:
				keep.append(z)
		infected = keep


## Postos de gasolina abandonados: chegar a um reabastece e o libera.
func _spawn_postos() -> void:
	var game := get_node_or_null("/root/Game")
	var list := PhaseDefs.postos(phase_id)
	for k in list.size():
		if k == 0:
			continue
		var x := START_X + float(list[k]) * Balance.PX_PER_M
		var pid := PhaseDefs.posto_id(phase_id, k)
		var was_free: bool = game != null and game.state.posto_free(pid)
		var car := String(PhaseDefs.car_at(pid))
		if car != "" and car in owned_cars:
			car = ""
		posto_items.append({"id": pid, "k": k, "x": x, "free": was_free, "got": x <= start_x + 1.0, "car": car})


func _check_postos() -> void:
	var x := avatar.global_position.x
	for it: Dictionary in posto_items:
		if it["got"] or x < float(it["x"]):
			continue
		it["got"] = true
		posto_layer.queue_redraw()
		if not aboard.is_empty():
			delivered.append_array(aboard)
			hud.show_message(tr("%d deixados no posto: estão salvos.") % aboard.size(), 2.5)
			aboard.clear()
			_apply_weight()
		# posto abandonado: só o resto das bombas (o combustível continua sendo o limite)
		avatar.fuel = minf(avatar.fuel + avatar.fuel_max * POSTO_FUEL, avatar.fuel_max)
		if it["car"] != "":
			cars_got.append(it["car"])
			if not it["free"]:
				postos_got.append(it["id"])
			hud.show_message(tr("Achado: %s!") % tr(RideProfiles.NAMES[StringName(it["car"])]) + "\n" + tr("O comboio reboca para o acampamento; amanhã está andando."), 4.0)
			it["car"] = ""
		elif not it["free"]:
			postos_got.append(it["id"])
			hud.show_message(tr("Posto liberado!") + "\n" + tr("Um resto de gasolina. O comboio chega aqui amanhã."), 3.0)
		else:
			hud.show_message(tr("Posto") + "\n" + tr("Um resto de gasolina."), 2.0)
		_play_sfx("buy")


func _near_ramp(x: float, clear: float = RAMP_CLEAR) -> bool:
	for r in terrain.ramps:
		if x > r - clear and x < r + clear * 1.6:
			return true
	# nada de entulho, caixa ou cerca em cima de um perigo
	for h in PhaseDefs.hazards(phase_id):
		if h["kind"] != "sobrevivente" and h["kind"] != "manada":
			var hx := START_X + float(h["m"]) * Balance.PX_PER_M
			var w: float = TerrainGen.TUN_W if h["kind"] == "tunel" else 0.0
			if x > hx - 420.0 and x < hx + w + 420.0:
				return true
	return false


## Pontes fracas, viadutos caídos e sobreviventes (PhaseDefs.hazards).
func _spawn_hazards() -> void:
	for h: Dictionary in PhaseDefs.hazards(phase_id):
		var x := START_X + float(h["m"]) * Balance.PX_PER_M
		var it := {"id": h["id"], "kind": h["kind"], "x": x, "warned": false, "broken": false, "t": 0.0, "done": false}
		match h["kind"]:
			"ponte":
				x = snappedf(x, TerrainGen.STEP)
				it["x"] = x
				it["x1"] = x + TerrainGen.BRIDGE_W
				it["y"] = terrain.height_at(x)
				var y1 := terrain.height_at(x + TerrainGen.BRIDGE_W)
				var b := StaticBody2D.new()
				b.collision_layer = 1
				b.collision_mask = 0
				var mat := PhysicsMaterial.new()
				mat.friction = 0.9
				b.physics_material_override = mat
				var cs := CollisionShape2D.new()
				var poly := ConvexPolygonShape2D.new()
				poly.points = PackedVector2Array([Vector2(x - 2, it["y"]), Vector2(x + TerrainGen.BRIDGE_W + 2, y1),
					Vector2(x + TerrainGen.BRIDGE_W + 2, y1 + 8), Vector2(x - 2, it["y"] + 8)])
				cs.shape = poly
				b.add_child(cs)
				add_child(b)
				it["body"] = b
			"viaduto":
				it["x1"] = x + TerrainGen.VIA_W
				# vão livre: baixo na frente (laje caída) e mais alto no pilar do fundo
				it["y"] = terrain.height_at(x) - VIA_CLEAR
				it["y1"] = terrain.height_at(x + TerrainGen.VIA_W) - VIA_CLEAR - 14.0
				var b := StaticBody2D.new()
				b.collision_layer = 1
				b.collision_mask = 0
				var cs := CollisionShape2D.new()
				var poly := ConvexPolygonShape2D.new()
				# laje inclinada, apoiada num pilar só: a frente é a parte mais baixa
				var uy: float = it["y"]
				var uy1: float = it["y1"]
				poly.points = PackedVector2Array([Vector2(x, uy - 30), Vector2(x + TerrainGen.VIA_W, uy1 - 34),
					Vector2(x + TerrainGen.VIA_W, uy1), Vector2(x, uy)])
				cs.shape = poly
				b.add_child(cs)
				b.set_meta("viaduto", true)
				add_child(b)
			"tunel":
				x = snappedf(x, TerrainGen.STEP)
				it["x"] = x
				it["x1"] = x + TerrainGen.TUN_W
				it["y"] = terrain.height_at(x)
				it["y1"] = terrain.height_at(x + TerrainGen.TUN_W)
				it["collapsed"] = false
				var b := StaticBody2D.new()
				b.collision_layer = 1
				b.collision_mask = 0
				var cs := CollisionShape2D.new()
				var poly := ConvexPolygonShape2D.new()
				var ry: float = float(it["y"]) - TerrainGen.TUN_CLEAR
				var ry1: float = float(it["y1"]) - TerrainGen.TUN_CLEAR
				poly.points = PackedVector2Array([Vector2(x, ry), Vector2(x + TerrainGen.TUN_W, ry1),
					Vector2(x + TerrainGen.TUN_W, ry1 - 400.0), Vector2(x, ry - 400.0)])
				cs.shape = poly
				b.add_child(cs)
				b.set_meta("teto", true)
				add_child(b)
			"manada":
				if x < start_x + 200.0:
					continue
				it["x1"] = x + TerrainGen.MANADA_W
				it["state"] = 0
				it["mx"] = x
				it["caught"] = 0.0
			"sobrevivente":
				if h["id"] in rescued_before or x < start_x + 60.0:
					continue
				it["y"] = terrain.height_at(x)
		hazard_items.append(it)


func _update_hazards(delta: float) -> void:
	var x := avatar.global_position.x
	var spd := absf(avatar.speed_along)
	dark_target = 0.0
	chasing = false
	for it: Dictionary in hazard_items:
		var x0: float = it["x"]
		match it["kind"]:
			"ponte":
				if not it["warned"] and x > x0 - 620.0 and x < x0:
					it["warned"] = true
					hud.show_message(tr("Ponte fraca adiante") + "\n" + tr("Passe devagar: acima de %d km/h ela cede.") % int(Balance.to_kmh(PhaseDefs.BRIDGE_LIMIT)), 3.5)
				if not it["broken"] and x > x0 and x < float(it["x1"]) and avatar.is_grounded():
					# um tranco rápido acima do limite não derruba; ficar acima dele, sim
					it["over"] = float(it.get("over", 0.0)) + delta if spd > PhaseDefs.BRIDGE_LIMIT else 0.0
					if float(it["over"]) > 0.3 or spd > PhaseDefs.BRIDGE_LIMIT * 1.6:
						_break_bridge(it)
					elif spd > PhaseDefs.BRIDGE_LIMIT * 0.8 and not it.get("creaked", false):
						it["creaked"] = true
						_play_sfx("madeira")
						hud.show_message(tr("A ponte range! Devagar!"), 1.2)
				if x > x0 + 10.0 and x < float(it["x1"]) - 10.0 and avatar.global_position.y > float(it["y"]) + TerrainGen.RAVINE_D * 0.55:
					_run_over("O carro caiu na ravina!")
			"viaduto":
				if not it["warned"] and x > x0 - 700.0 and x < x0:
					it["warned"] = true
					hud.show_message(tr("Viaduto caído adiante") + "\n" + tr("Tire o pé antes da lombada: quem salta bate o teto."), 3.5)
			"tunel":
				if not it["warned"] and x > x0 - 700.0 and x < x0:
					it["warned"] = true
					hud.show_message(tr("Túnel de mina adiante") + "\n" + tr("Lá dentro não salte: o teto é baixo."), 3.5)
				if x > x0 + 20.0 and x < float(it["x1"]) - 20.0:
					dark_target = 1.0
				if not it["collapsed"] and x > x0 + 260.0:
					it["collapsed"] = true
					_play_sfx("concreto")
					_play_sfx("crash")
					add_shake(9.0)
					Fx.dust(self, Vector2(x0 + 30.0, float(it["y"]) - 20.0), 1.2)
					hud.show_message(tr("Desabou atrás de você!"), 1.8)
			"manada":
				_update_manada(it, x, delta)
			"sobrevivente":
				if it["done"]:
					continue
				if not it["warned"] and x > x0 - 650.0 and x < x0:
					it["warned"] = true
					hud.show_message(tr("Sobrevivente na estrada!") + "\n" + tr("Pare junto do sinalizador por 2 segundos."), 3.0)
				var near: bool = absf(x - x0) < RESCUE_REACH and spd < 40.0 and avatar.is_grounded()
				if near and aboard.size() >= int(avatar.profile.get("seats", 2)):
					if not it.get("full", false):
						it["full"] = true
						hud.show_message(tr("Carro lotado: deixe alguém no próximo posto."), 2.0)
					continue
				it["t"] = clampf(float(it["t"]) + (delta if near else -delta), 0.0, RESCUE_TIME)
				if float(it["t"]) >= RESCUE_TIME:
					it["done"] = true
					aboard.append(it["id"])
					_apply_weight()
					_play_sfx("buy")
					hud.show_message(tr("Resgatado! %d a bordo") % aboard.size() + "\n" + tr("Leve até o próximo posto para ficar salvo."), 2.5)
	# escuridão do túnel: só o farol ilumina
	_dark = move_toward(_dark, dark_target, delta * 1.6)
	if _cm != null:
		_cm.color = _cm_base.lerp(Color(0.05, 0.05, 0.07), _dark * 0.8)
	avatar.light_boost = _dark * 0.8
	if _backdrop != null:
		_backdrop.set_dark(_dark)
	hazard_layer.queue_redraw()


var dark_target := 0.0


## A manada aparece atrás do carro no começo da reta e corre a MANADA_SPEED;
## de longe ela acompanha o carro (sempre à vista), então quem para ou capota
## é alcançado em poucos segundos.
func _update_manada(it: Dictionary, x: float, delta: float) -> void:
	var x0: float = it["x"]
	var st := int(it["state"])
	if st == 0:
		if x > x0 and not ended:
			it["state"] = 1
			it["mx"] = x - PhaseDefs.MANADA_GAP
			_play_sfx("grito")
			add_shake(4.0)
			hud.show_message(tr("A MANADA!") + "\n" + tr("Não pare: eles correm atrás do carro."), 3.0)
		return
	if st != 1:
		return
	if ended or x > float(it["x1"]):
		it["state"] = 2
		if not ended:
			hud.show_message(tr("A manada ficou para trás."), 2.0)
		return
	chasing = true
	var gap := x - float(it["mx"])
	var speed := PhaseDefs.MANADA_SPEED
	if gap > PhaseDefs.MANADA_HOLD:
		speed = maxf(speed, avatar.linear_velocity.x)
	it["mx"] = float(it["mx"]) + speed * delta
	gap = x - float(it["mx"])
	if gap < 40.0:
		it["mx"] = x - 40.0
		it["caught"] = float(it["caught"]) + delta
		avatar.take_damage(45.0 * delta, avatar.global_position)
		add_shake(3.0)
		if fmod(float(it["caught"]), 0.4) < delta:
			var sfx := get_node_or_null("/root/Sfx")
			if sfx != null:
				sfx.play_voice("gemido", -4.0, randf_range(0.8, 1.1))
			_play_sfx("splat")
		if not it.get("caught_msg", false):
			it["caught_msg"] = true
			hud.show_message(tr("A manada alcançou o carro!"), 1.5)
		_tip = tr("Na reta da manada não pare nem capote: eles correm a %d km/h.") % int(Balance.to_kmh(PhaseDefs.MANADA_SPEED))
	elif fmod(Time.get_ticks_msec() / 1000.0, 1.3) < delta and gap < 700.0:
		var sfx2 := get_node_or_null("/root/Sfx")
		if sfx2 != null:
			sfx2.play_voice("gemido", -10.0, randf_range(0.7, 1.0))


## Peso a bordo: menos força nas subidas e menos giro no ar por pessoa.
var _base_weight := {}


func _apply_weight() -> void:
	if _base_weight.is_empty():
		for k in ["drive_force", "air_spin", "air_torque"]:
			_base_weight[k] = float(avatar.profile[k])
	var n := aboard.size()
	avatar.profile["drive_force"] = _base_weight["drive_force"] * pow(0.93, n)
	avatar.profile["air_spin"] = _base_weight["air_spin"] * pow(0.9, n)
	avatar.profile["air_torque"] = _base_weight["air_torque"] * pow(0.9, n)


func _break_bridge(it: Dictionary) -> void:
	it["broken"] = true
	_tip = tr("A ponte aguenta até %d km/h e você passou a %d.") % [int(Balance.to_kmh(PhaseDefs.BRIDGE_LIMIT)), int(Balance.to_kmh(absf(avatar.speed_along)))]
	var b: Node = it.get("body")
	if b != null:
		b.queue_free()
	it["fall"] = 0.0
	_play_sfx("madeira")
	_play_sfx("crash")
	add_shake(10.0)
	Fx.dust(self, avatar.global_position + Vector2(0, 10), 1.0)
	hud.show_message(tr("A ponte cedeu!"), 2.0)


## Empurra x para frente até sair da zona de uma rampa.
func _clear_of_ramps(x: float) -> float:
	var guard := 0
	while _near_ramp(x) and guard < 20:
		x += 40.0
		guard += 1
	return x


func _spawn_debris() -> void:
	var count: int = phase.get("debris", 0)
	for i in count:
		var x := lerpf(START_X + 900.0, goal_x - 80.0, (i + _rng.randf_range(0.2, 0.8)) / maxf(count, 1))
		var n: Vector2 = terrain.normal_at(x)
		if _near_ramp(x, 200.0) or n.x < -0.12 or x < start_x + 300.0:  # nada de obstáculo em subida forte
			continue
		var d := DebrisScript.new()
		d.setup(Vector2(x, terrain.height_at(x)), atan2(n.x, -n.y), i, true)
		add_child(d)
		debris.append(d)


func _spawn_crates() -> void:
	var count: int = phase.get("crates", 0)
	for i in count:
		var x := lerpf(START_X + 300.0, goal_x - 100.0, (i + _rng.randf_range(0.1, 0.9)) / maxf(count, 1))
		if _near_ramp(x):
			x = _clear_of_ramps(x)
		if x > start_x + 200.0:
			crates.append(props.add("madeira", x))


## Barris, pneus, vidraças e cercas espalhados longe das rampas.
func _spawn_props() -> void:
	var defs: Dictionary = phase.get("props", {})
	for mat: String in defs:
		var count: int = defs[mat]
		for i in count:
			var x := lerpf(START_X + 360.0, goal_x - 120.0, (i + _rng.randf_range(0.1, 0.9)) / maxf(count, 1))
			if _near_ramp(x):
				x = _clear_of_ramps(x)
			if x < goal_x - 60.0 and x > start_x + 200.0:
				props.add(mat, x)


## 4 Arquivos Soviéticos por trecho (posições em archive_layout).
func _spawn_archives() -> void:
	var game := get_node_or_null("/root/Game")
	for a: Dictionary in archive_layout(phase_id, terrain.points, terrain.ramps):
		var taken: bool = game != null and game.state.has_archive(a["id"])
		archive_items.append({"id": a["id"], "pos": a["pos"], "taken": taken, "got": false})


## Onde ficam os 4 Arquivos Soviéticos do trecho: o 1º no chão, perto do meio;
## os outros no alto, logo depois do lábio de uma rampa (só pega quem salta
## direito); o último mais alto, para o propulsor. Estático para o Mapa da
## Montanha mostrar onde estão sem montar a fase.
static func archive_layout(id: String, pts: PackedVector2Array, ramp_xs: PackedFloat32Array) -> Array:
	var list := Archives.of_stretch(id)
	var ramps: Array = Array(ramp_xs)
	ramps.sort()
	var goal := START_X + float(PhaseDefs.get_phase(id)["length_m"]) * Balance.PX_PER_M
	var out: Array = []
	for k in list.size():
		var pos: Vector2
		var ramp_n := -1
		if k == 0 or ramps.is_empty():
			var x := lerpf(START_X, goal, 0.45)
			var guard := 0
			while guard < 20 and ramps.any(func(r: float) -> bool: return x > r - RAMP_CLEAR and x < r + RAMP_CLEAR * 1.6):
				x += 40.0
				guard += 1
			pos = Vector2(x, TerrainGen.height_at(pts, x) - 14.0)
		else:
			var ri := clampi(int(round(float(k) / list.size() * ramps.size())), 0, ramps.size() - 1)
			var r: float = ramps[ri]
			ramp_n = ri + 1
			# 2º: no voo normal; 3º: só com velocidade; 4º: só com propulsor
			var lift: float = [0.0, 34.0, 62.0, 100.0][k]
			pos = Vector2(r + 40.0 + 14.0 * k, TerrainGen.height_at(pts, r) - lift)
		out.append({"id": list[k][0], "pos": pos, "k": k, "ramp": ramp_n, "m": Balance.to_meters(pos.x - START_X)})
	return out


func _spawn_gate() -> void:
	gate = GateScript.new()
	var x := goal_x - 30.0
	gate.setup(Vector2(x, terrain.height_at(x)))
	gate.hp = gate.HP * clampf(gate_hp_start, 0.05, 1.0)
	add_child(gate)
	gate.broken.connect(_on_gate_broken)


func _on_gate_broken() -> void:
	Fx.explosion(self, gate.global_position + Vector2(0, -40))
	add_shake(14.0)
	hitstop(0.1)
	if post != null:
		post.pulse_flash(0.6)
	_play_sfx("explosao")
	hud.show_message(tr("O portão cedeu!"), 2.0)


func _pick_archives() -> void:
	var c := avatar.global_position
	for it: Dictionary in archive_items:
		if it["got"] or it["taken"]:
			continue
		if c.distance_to(it["pos"]) < ARCHIVE_PICK:
			it["got"] = true
			archives_got.append(it["id"])
			var entry := Archives.get_entry(it["id"])
			hud.show_message(tr("Arquivo Soviético!") + "\n" + tr(entry[2]), 2.5)
			_play_sfx("buy")
			Fx.flash(self, it["pos"], P.SPORE_CYAN, 1.4, 0.6, 0.25)


## Neve caindo na frente da câmera (trechos altos).
func _add_snow(amount: float) -> void:
	var m := CPUParticles2D.new()
	m.amount = int((60 if effects else 24) * amount) + 4
	m.lifetime = 5.0
	m.preprocess = 5.0
	m.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	m.emission_rect_extents = Vector2(420, 10)
	m.position = Vector2(0, -230)
	m.direction = Vector2(-0.4, 1)
	m.spread = 20.0
	m.gravity = Vector2(-6, 18)
	m.initial_velocity_min = 20.0
	m.initial_velocity_max = 50.0
	m.scale_amount_min = 0.8
	m.scale_amount_max = 2.0
	m.color = Color(P.SNOW, 0.75)
	m.local_coords = false
	m.z_index = 7
	camera.add_child(m)


## Esporos e poeira flutuando na frente da câmera (mundo, não tela).
func _add_motes() -> void:
	var m := CPUParticles2D.new()
	m.amount = 40 if effects else 14
	m.lifetime = 7.0
	m.preprocess = 7.0
	m.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	m.emission_rect_extents = Vector2(420, 220)
	m.direction = Vector2(-1, -0.3)
	m.spread = 40.0
	m.gravity = Vector2(0, -3)
	m.initial_velocity_min = 4.0
	m.initial_velocity_max = 14.0
	m.scale_amount_min = 0.8
	m.scale_amount_max = 1.8
	var g := Gradient.new()
	g.set_color(0, Color(P.SPORE_CYAN, 0.0))
	g.add_point(0.3, Color(P.SPORE_CYAN, 0.55))
	g.add_point(0.7, Color(P.SPORE_AMBER, 0.4))
	g.set_color(g.get_point_count() - 1, Color(P.BONE, 0.0))
	m.color_ramp = g
	m.local_coords = false
	m.z_index = 7
	camera.add_child(m)


func set_god(on: bool) -> void:
	god = on
	if avatar != null:
		avatar.god = on


func refill_fuel() -> void:
	if avatar != null:
		avatar.refill()


## Maior distância alcançada na tentativa (voltar de ré não desconta).
func distance_m() -> float:
	if avatar != null:
		_max_x = maxf(_max_x, avatar.global_position.x)
	return maxf(Balance.to_meters(_max_x - start_x), 0.0)


func _physics_process(delta: float) -> void:
	if avatar == null:
		return
	_update_camera()
	if not ended:
		_max_x = maxf(_max_x, avatar.global_position.x)
		_resolve_infected(delta)
		_resolve_props()
		_resolve_debris()
		_update_gun(delta)
		_update_scrape(delta)
		_pick_archives()
		_check_postos()
		_update_hazards(delta)
		_update_horde()
		_check_goal_and_fail(delta)
	elif _end_timer > 0.0:
		_end_timer -= delta
		if _end_timer <= 0.0:
			_emit_finished()
	for t in _tracers:
		t[2] -= delta
	_tracers = _tracers.filter(func(t: Array) -> bool: return t[2] > 0.0)
	# o HUD não precisa de 60 Hz: redesenhar a cada 3 passos poupa o celular
	_hud_tick += 1
	if _hud_tick % 3 == 0 or ended:
		_update_hud()
	_update_music()


func _update_camera() -> void:
	# câmera elástica: o alvo segue um carro "filtrado" (a suspensão e os trancos
	# não chegam na câmera), mais solta na vertical que na horizontal
	var dt := get_physics_process_delta_time()
	var pos := avatar.global_position
	if _cam_track == Vector2.INF:
		_cam_track = pos
	_cam_look = _cam_look.lerp((avatar.linear_velocity * Vector2(0.35, 0.12)).limit_length(140.0), 1.0 - exp(-2.5 * dt))
	_cam_track.x = lerpf(_cam_track.x, pos.x, 1.0 - exp(-9.0 * dt))
	_cam_track.y = lerpf(_cam_track.y, pos.y, 1.0 - exp(-3.5 * dt))
	camera.global_position = _cam_track + Vector2(60, -40) + _cam_look
	# na perseguição a câmera abre para a manada aparecer atrás
	var z := 0.8 if chasing else 1.0
	camera.zoom = camera.zoom.lerp(Vector2(z, z), 1.0 - exp(-1.5 * dt))
	_cam_back = lerpf(_cam_back, 70.0 if chasing else 0.0, 1.0 - exp(-1.5 * dt))
	camera.global_position.x -= _cam_back
	# tremor suave (senos somados, não ruído quadro a quadro) e que se apaga em
	# tempo real, para não ficar torto parado durante a pausa de impacto
	var now := Time.get_ticks_usec()
	var real_dt := clampf((now - _shake_last) / 1_000_000.0, 0.0, 0.1)
	_shake_last = now
	shake = move_toward(shake, 0.0, real_dt * 30.0)
	_shake_t += real_dt * 38.0
	var k := shake * (0.55 + 0.45 * shake / 14.0)  # fraco some rápido, forte pesa
	camera.offset = Vector2(sin(_shake_t * 1.7) + 0.5 * sin(_shake_t * 3.9), sin(_shake_t * 2.3) + 0.5 * sin(_shake_t * 4.7)) * 0.67 * k if effects else Vector2.ZERO


## Tremor de tela (px). Com efeitos desligados não treme.
func add_shake(amount: float) -> void:
	shake = minf(maxf(shake, amount), 14.0)


## Congela o jogo por um instante em impactos fortes (só com efeitos ligados).
## Estado estático: uma fase nova pode nascer antes da antiga sair da árvore,
## e o tempo normal tem de voltar exatamente ao que era.
static var _hs_active := false
static var _hs_base := 1.0


func hitstop(seconds: float) -> void:
	if not effects or _hs_active or not is_inside_tree():
		return
	_hs_active = true
	_hs_base = Engine.time_scale
	Engine.time_scale = _hs_base * 0.08
	var t := get_tree().create_timer(seconds, true, false, true)
	t.timeout.connect(Callable(get_script(), "end_hitstop"))


static func end_hitstop() -> void:
	if _hs_active:
		_hs_active = false
		Engine.time_scale = _hs_base


static func hitstop_active() -> bool:
	return _hs_active


func _exit_tree() -> void:
	end_hitstop()


## Mancha no chão (sangue, queimado). Com gore desligado, sangue não fica.
func add_decal(at: Vector2, radius: float, col: Color = Fx.BLOOD_DARK) -> void:
	if not gore and col == Fx.BLOOD_DARK:
		return
	var y := terrain.height_at(at.x)
	decals.append([Vector2(at.x, y), radius, col, _rng.randf() * TAU])
	if decals.size() > MAX_DECALS:
		decals.pop_front()
	decal_layer.dirty = true


func _avatar_speed() -> float:
	return avatar.linear_velocity.length()


func _resolve_infected(delta: float) -> void:
	var v := avatar
	var fwd := v.global_transform.x.normalized()
	var front := v.global_position + fwd * (float(v.profile["wheelbase"]) * 0.5 + 6.0)
	for z in infected:
		if not is_instance_valid(z) or not z.is_alive():
			continue
		var zc: Vector2 = z.body_center()
		var hit := zc.distance_to(front) < 14.0 or zc.distance_to(v.global_position) < 16.0
		if not hit:
			continue
		var heft: float = z.heft()
		if v.linear_velocity.length() > 45.0:
			_kill(z, v.linear_velocity * 0.8)
			# o carro empurra o corpo; a grade frontal reduz a perda de velocidade
			v.linear_velocity *= 1.0 - 0.08 * heft * (1.0 - v.armor())
			v.take_damage(HORDE_DAMAGE * heft, zc)
			if gore:
				v.add_blood(front + Vector2(_rng.randf_range(-12, 2), _rng.randf_range(-10, 0)), _rng.randf_range(1.5, 3.0))
				v.add_blood(front + Vector2(_rng.randf_range(-30, -10), _rng.randf_range(-18, -6)), _rng.randf_range(1.0, 2.2))
		else:
			v.apply_central_impulse(Vector2(-40.0 * v.mass * delta, 0))
			v.take_damage(CLAW_DPS * delta, zc)


func _kill(z: Node2D, impact: Vector2) -> void:
	z.kill(impact)
	kills += 1
	var strength := clampf(impact.length() / 220.0, 0.2, 1.0) * float(z.heft())
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play_material("infectado", minf(strength, 1.0))
	add_shake(2.0 + 3.0 * strength)
	if strength > 0.9:
		hitstop(0.035)


func _resolve_props() -> void:
	props.resolve(avatar)


func _on_prop_hit(it: Dictionary, strength: float) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play_material(it["mat"], strength)
	var k: Dictionary = props.KINDS[it["mat"]]
	if it["mat"] == "madeira":
		crates_broken += 1
	if float(k["dmg"]) > 0.0:
		avatar.take_damage(float(k["dmg"]) * strength, Vector2(it["x"], it["y"]))
	add_shake(1.5 + 3.0 * strength)


## Passar por cima/bater num obstáculo sólido: som e partículas do material
## (concreto: poeira grave; carcaça: metal e faíscas), uma vez por passagem.
func _resolve_debris() -> void:
	var speed := avatar.linear_velocity.length()
	var cx := avatar.global_position.x
	for d in debris:
		var reach: float = d.size.x * 0.5 + float(avatar.profile["wheelbase"]) * 0.5 + 6.0
		var dx := absf(cx - d.position.x)
		if d.touching:
			if dx > reach + 30.0:
				d.touching = false
			continue
		if dx < reach and avatar.global_position.y > d.position.y - 70.0 and speed > 40.0:
			d.touching = true
			var strength := clampf(speed / 300.0, 0.15, 1.0)
			d.hit(strength)
			var sfx := get_node_or_null("/root/Sfx")
			if sfx != null:
				sfx.play_material(d.mat_kind, strength)
			var at := Vector2(d.position.x - signf(avatar.linear_velocity.x) * d.size.x * 0.4, d.position.y - d.size.y * 0.6)
			if d.mat_kind == "carcaca":
				Fx.sparks(self, at, Vector2.UP, strength)
			Fx.dust(self, at, strength)
			add_shake(3.0 + 6.0 * strength)
			avatar.take_damage((3.0 if d.mat_kind == "concreto" else 2.0) * strength, at)
			if strength > 0.6:
				hitstop(0.05)


## Arrombar o portão: cada pancada tira resistência conforme a força (o
## propulsor ajuda muito).
func _hit_gate(dv: float, at: Vector2) -> void:
	if _impact_cd > 0.0 or gate.is_broken():
		return
	_impact_cd = 0.25
	var strength := clampf(dv / 300.0, 0.1, 1.0)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play_impact("carcaca", strength)
	Fx.sparks(self, at, Vector2(-1, -0.5), strength)
	add_shake(4.0 + 8.0 * strength)
	gate.hit(dv * (1.6 if avatar.boosting else 1.0) * float(avatar.profile.get("gate_mult", 1.0)))
	if not gate.is_broken():
		if not _gate_tip and dv < 220.0:
			_gate_tip = true
			hud.show_message(tr("Portão: %d%%") % int(gate.hp_frac() * 100.0) + "\n" + tr("Dê ré, tome distância e venha com tudo (com o propulsor a pancada é bem maior)."), 3.5)
		else:
			hud.show_message(tr("Portão: %d%%") % int(gate.hp_frac() * 100.0), 1.0)


## Pancada no chão (pouso pesado, fundo de suspensão): baque ou chassi metálico.
func _on_impact(dv: float, at: Vector2, collider: Object) -> void:
	if gate != null and collider == gate:
		_hit_gate(dv, at)
		return
	# bater no viaduto caído: a laje de concreto não cede
	if collider is StaticBody2D and ((collider as Node).has_meta("viaduto") or (collider as Node).has_meta("teto")) and dv > 160.0 and not ended:
		var roof := (collider as Node).has_meta("teto")
		_play_sfx("concreto")
		add_shake(8.0)
		Fx.sparks(self, at, Vector2.LEFT, 1.0)
		avatar.take_damage(dv * 0.45, at)
		if roof:
			_tip = tr("No túnel, passe devagar pelas pedras para não bater no teto.")
			hud.show_message(tr("Bateu no teto!"), 1.5)
		else:
			_tip = tr("Debaixo do viaduto, tire o pé antes da lombada para não saltar.")
			hud.show_message(tr("Bateu no viaduto!"), 1.5)
		if dv > 320.0 and not avatar.is_destroyed:
			avatar._crash()
		return
	if _impact_cd > 0.0 or (ended and avatar.is_destroyed) or collider is DebrisScript:
		return
	_impact_cd = 0.12
	var strength := clampf((dv - 60.0) / 380.0, 0.05, 1.0)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and dv > 150.0:
		sfx.play_impact("pouso_metal" if dv > 260.0 else "thud", strength)
		add_shake(2.0 + 6.0 * strength)
		if dv > 260.0:
			Fx.dust(self, at, strength)


func _update_scrape(delta: float) -> void:
	_scrape_cd -= delta
	_impact_cd -= delta
	if avatar.scraping > 0.0 and _scrape_cd <= 0.0 and avatar.linear_velocity.length() > 80.0:
		_scrape_cd = 0.35
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null:
			sfx.play_impact("metal_raspa", clampf(avatar.linear_velocity.length() / 300.0, 0.2, 0.8))
		var under: Vector2 = avatar.to_global(Vector2(0, 6))
		Fx.sparks(self, under, -avatar.linear_velocity.normalized() + Vector2.UP, 0.5)


func _update_gun(delta: float) -> void:
	var rate: float = avatar.gun_rate()
	if rate <= 0.0:
		return
	_gun_cd -= delta
	if _gun_cd > 0.0:
		return
	var best: Node2D = null
	var best_d := 240.0
	for z in infected:
		if is_instance_valid(z) and z.is_alive():
			var dx: float = z.global_position.x - avatar.global_position.x
			if dx > 20.0 and dx < best_d:
				best = z
				best_d = dx
	if best != null:
		_gun_cd = 1.0 / rate
		var muzzle: Vector2 = avatar.to_global(avatar.muzzle_local())
		_tracers.append([muzzle, best.body_center(), 0.08])
		avatar.firing = 0.06
		Fx.flash(self, muzzle, Color("ffd27a"), 1.2, 0.5, 0.08)
		_kill(best, Vector2(140, -60))
		_play_sfx("gun")


func _check_goal_and_fail(delta: float) -> void:
	var x := avatar.global_position.x
	if x >= goal_x:
		_outcome = "complete"
		_finish(0.6)
		hud.show_message(tr("Fim do trecho!"), 2.0)
		return
	if avatar.global_position.y > terrain.height_at(x) + 300.0:
		_run_over("Você caiu!")
		return
	# de ré para dentro da enchente
	if water_x > -1e8 and x < water_x and avatar.global_position.y > terrain.height_at(clampf(water_x, START_X, goal_x)) + 6.0:
		_run_over("A enchente levou o carro!")
		return
	# sem combustível: acaba quando o carro para ou fica só balançando num vale
	# sem avançar mais que o ponto mais longe já alcançado
	if avatar.fuel <= 0.0 and not god:
		if x > _stall_x + STALL_PROGRESS_PX and avatar.speed_along > STALL_SPEED:
			_stall_x = x
			_stall = 0.0
		else:
			_stall += delta
		if _stall > STALL_TIME:
			_run_over("Sem combustível")
	else:
		_stall_x = x
		_stall = 0.0


func _run_over(msg: String) -> void:
	if ended:
		return
	_outcome = "run_over"
	_reason = msg
	hud.show_message(tr(msg), RUN_END_DELAY)
	_finish(RUN_END_DELAY)


func _finish(delay: float) -> void:
	ended = true
	_end_timer = delay


func _emit_finished() -> void:
	finished.emit({
		"phase": phase_id, "outcome": _outcome, "reason": _reason, "distance_m": distance_m(),
		"kills": kills, "crates": crates_broken, "archives": archives_got.duplicate(),
		"postos": postos_got.duplicate(), "start_m": start_m,
		"gate_hp": gate.hp_frac() if gate != null else 1.0,
		"cars": cars_got.duplicate(),
		"tip": _tip,
		# capotou, explodiu ou caiu: quem estava a bordo se perde
		"rescued": delivered + (aboard.duplicate() if not (avatar.is_crashed or avatar.is_destroyed or _reason in ["O carro caiu na ravina!", "A enchente levou o carro!", "Você caiu!"]) else []),
		"lost_aboard": aboard.size() if (avatar.is_crashed or avatar.is_destroyed or _reason in ["O carro caiu na ravina!", "A enchente levou o carro!", "Você caiu!"]) else 0,
		"end_m": Balance.to_meters(clampf(avatar.global_position.x, START_X, goal_x) - START_X),
	})


func _on_crashed() -> void:
	var x := avatar.global_position.x
	for it: Dictionary in hazard_items:
		if it["kind"] == "viaduto" and x > float(it["x"]) - 120.0 and x < float(it["x1"]) + 40.0:
			_tip = tr("Debaixo do viaduto, tire o pé antes da lombada para não saltar.")
		if it["kind"] == "tunel" and x > float(it["x"]) and x < float(it["x1"]) + 40.0:
			_tip = tr("No túnel, passe devagar pelas pedras para não bater no teto.")
	_play_sfx("crash")
	var game := get_node_or_null("/root/Game")
	if game != null:
		game.vibrate(180)
	_run_over("Capotou!")


func _on_landed(impact: float) -> void:
	if impact > 160.0:
		for w in 2:
			Fx.dust(self, avatar.to_global(avatar.wheel_local[w] + Vector2(0, 8)), clampf(impact / 500.0, 0.2, 1.0))


func _on_damaged(amount: float, _at: Vector2) -> void:
	if post != null:
		post.pulse_hurt(amount / 12.0)
	add_shake(minf(amount * 0.8, 10.0))
	var game := get_node_or_null("/root/Game")
	if game != null and amount > 4.0:
		game.vibrate(int(40 + amount * 6))


func _on_part_lost(id: String, xform: Transform2D, vel: Vector2) -> void:
	var piece := CarPiece.new()
	piece.setup(id, xform, vel, avatar.integrity_frac() < avatar.FIRE_AT)
	piece.z_index = 4
	add_child(piece)
	pieces_spawned += 1
	Fx.sparks(self, xform.origin, Vector2.UP, 0.7)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play_impact("carcaca", 0.4)


func _on_destroyed() -> void:
	var at: Vector2 = avatar.global_position
	Fx.explosion(self, at)
	add_decal(at, 22.0, Color(0.05, 0.04, 0.04, 0.85))
	_play_sfx("explosao")
	add_shake(14.0)
	hitstop(0.12)
	if post != null:
		post.pulse_flash(0.8)
	# a explosão arrasta os infectados perto
	for z in infected:
		if is_instance_valid(z) and z.is_alive() and z.global_position.distance_to(at) < 90.0:
			_kill(z, (z.global_position - at).normalized() * 320.0 + Vector2(0, -200))
	var game := get_node_or_null("/root/Game")
	if game != null:
		game.vibrate(400)
	_run_over("Carro destruído")


func _play_sfx(name: String) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(name)


func _update_hud() -> void:
	var v := avatar
	var x := v.global_position.x - START_X
	var span := goal_x - START_X
	var marks: Array = []
	for it: Dictionary in posto_items:
		marks.append([(float(it["x"]) - START_X) / span, "posto"])
	for it: Dictionary in hazard_items:
		var k: String = it["kind"]
		if k == "sobrevivente" and bool(it["done"]):
			k = "salvo"
		if k == "manada":
			marks.append([(float(it["x"]) - START_X) / span, k, (float(it["x1"]) - START_X) / span])
			if int(it["state"]) == 1:
				marks.append([(float(it["mx"]) - START_X) / span, "horda"])
			continue
		marks.append([(float(it["x"]) - START_X) / span, k])
	hud.update_data({
		"mode": "carro", "scrap": _scrap_now(), "kills": kills,
		"progress_label": "%d m" % int(Balance.to_meters(maxf(x, 0.0))),
		"marks": marks, "water": (water_x - START_X) / span if water_x > -1e8 else -1.0,
		"trip": clampf(x / span, 0.0, 1.0), "stretch": tr(phase["title"]),
		"integrity": v.integrity_frac(), "fuel": v.fuel, "fuel_max": v.fuel_max, "boost": v.boost_left, "boost_max": v.boost_max,
		"speed_kmh": Balance.to_kmh(v.linear_velocity.length()), "rpm": v.rpm, "gear": v.gear,
	})
	touch.set_boost(v.boost_max > 0.0, v.boost_left > 0.0 or god)
	var game := get_node_or_null("/root/Game")
	touch.visible = game != null and game.touch_controls_enabled()
	hud.touch_layout = touch.visible


## A trilha sobe com velocidade, horda por perto e propulsor.
func _update_music() -> void:
	var music := get_node_or_null("/root/Music")
	if music == null:
		return
	var v := avatar
	var near := 0
	for z in infected:
		if is_instance_valid(z) and z.is_alive() and absf(z.global_position.x - v.global_position.x) < 260.0:
			near += 1
	var k := clampf(v.linear_velocity.length() / float(v.profile["max_speed"]), 0.0, 1.0) * 0.55
	k += minf(near / 4.0, 1.0) * 0.3 + (0.15 if v.boosting else 0.0)
	if chasing:
		k = maxf(k, 0.85)
	if ended:
		k = 0.0
	music.set_intensity(k)


func _scrap_now() -> int:
	var game := get_node_or_null("/root/Game")
	var base: int = game.state.scrap if game != null else 0
	return base + Balance.run_reward(distance_m(), kills, crates_broken)


## A água das chuvas, subindo pela estrada atrás do carro.
class WaterLayer extends Node2D:
	var level: Node2D

	func _process(_d: float) -> void:
		if level.water_x > -1e8:
			queue_redraw()

	func _draw() -> void:
		var wx: float = level.water_x
		if wx < -1e8:
			return
		var cam: Vector2 = level.camera.global_position
		if wx < cam.x - 520.0:
			return
		var t: TerrainScript = level.terrain
		var y := t.height_at(clampf(wx, t.points[0].x, t.end_x()))
		var left := cam.x - 520.0
		var right := cam.x + 520.0
		var now := Time.get_ticks_msec() * 0.001
		# a água só enche o que está abaixo do nível dela: entre a superfície e o chão
		var x := left
		var run := PackedVector2Array()
		var ground := PackedVector2Array()
		while x <= right + 8.0:
			var g := t.height_at(clampf(x, t.points[0].x, t.end_x()))
			if g > y:
				run.append(Vector2(x, y + sin(x * 0.05 + now * 2.2) * 1.4 + sin(x * 0.13 - now * 3.1) * 0.7))
				ground.append(Vector2(x, g + 2.0))
			elif run.size() > 0:
				_fill(run, ground)
				run = PackedVector2Array()
				ground = PackedVector2Array()
			x += 8.0
		if run.size() > 0:
			_fill(run, ground)

	func _fill(surface: PackedVector2Array, ground: PackedVector2Array) -> void:
		if surface.size() < 2:
			return
		var poly := surface.duplicate()
		for i in range(ground.size() - 1, -1, -1):
			poly.append(ground[i])
		draw_colored_polygon(poly, Color(0.16, 0.24, 0.3, 0.82))
		draw_polyline(surface, Color(0.55, 0.68, 0.74, 0.8), 1.5)


## Postos de gasolina abandonados (atrás do carro, na frente do fundo).
class PostoLayer extends Node2D:
	var level: Node2D

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		for it: Dictionary in level.posto_items:
			var x: float = it["x"]
			var g: float = level.terrain.height_at(x)
			var lit: bool = it["free"] or it["got"]
			var metal := Color("5a5f66")
			# cobertura em dois pilares
			draw_rect(Rect2(x - 46, g - 64, 4, 64), metal)
			draw_rect(Rect2(x + 30, g - 64, 4, 64), metal)
			draw_rect(Rect2(x - 56, g - 72, 100, 10), Color("7a2e22"))
			draw_rect(Rect2(x - 56, g - 63, 100, 2), Color("3a2a24"))
			# bomba
			draw_rect(Rect2(x - 10, g - 26, 14, 26), Color("8a8f7a"))
			draw_rect(Rect2(x - 8, g - 22, 10, 7), Color("2b2f36"))
			draw_line(Vector2(x + 4, g - 18), Vector2(x + 10, g - 8), Color("2b2f36"), 1.5)
			# placa alta
			draw_rect(Rect2(x + 56, g - 92, 3, 92), metal)
			var sign_col := P.SPORE_AMBER if lit else Color("6b6f75")
			draw_rect(Rect2(x + 40, g - 110, 36, 18), Color("1d2026"))
			draw_rect(Rect2(x + 40, g - 110, 36, 18), sign_col, false, 1.0)
			draw_string(font, Vector2(x + 42, g - 97), "БЕНЗИН", HORIZONTAL_ALIGNMENT_LEFT, 32, 7, sign_col)
			if lit:
				draw_circle(Vector2(x - 6, g - 74), 2.0, P.SPORE_AMBER)
			# veículo abandonado esperando reboque
			if it["car"] != "":
				var kind := StringName(it["car"])
				var prof := RideProfiles.build(kind, {})
				var rr: float = prof["wheel_radius"]
				var rest: float = float(prof["ride_height"]) - rr
				var wb: float = prof["wheelbase"]
				var wx := x - 110.0
				var wg: float = level.terrain.height_at(wx)
				var tilt: float = (level.terrain.height_at(wx + wb * 0.5) - level.terrain.height_at(wx - wb * 0.5)) / wb
				draw_set_transform(Vector2(wx, wg - rest - rr + 1.0), atan(tilt), Vector2.ONE)
				Painter.draw_car(self, {"kind": kind, "wheels": [Vector2(-wb * 0.5, rest), Vector2(wb * 0.5, rest)], "wheel_r": rr,
					"rest": rest, "wheelbase": wb, "levels": {}, "damage": 0.7, "lost": ["porta"]})
				draw_set_transform(Vector2.ZERO)
				draw_string(font, Vector2(x - 150, g - 60), tr("REBOCAR"), HORIZONTAL_ALIGNMENT_CENTER, 80, 8, P.SPORE_AMBER)


class FxLayer extends Node2D:
	var level: Node2D

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for t in level._tracers:
			draw_line(t[0], t[1], P.SPORE_AMBER, 1.0)
		var now := Time.get_ticks_msec() * 0.001
		for it: Dictionary in level.archive_items:
			if it["got"]:
				continue
			var p: Vector2 = it["pos"] + Vector2(0, sin(now * 2.5 + p_seed(it)) * 2.0)
			var ghost: bool = it["taken"]
			var a := 0.3 if ghost else 1.0
			if not ghost:
				draw_circle(p, 13.0 + sin(now * 4.0) * 2.0, Color(P.SPORE_CYAN, 0.2))
			# fita magnética soviética: caixa com dois carretéis e etiqueta vermelha
			draw_rect(Rect2(p + Vector2(-9, -6), Vector2(18, 12)), Color(Color("2b2f36"), a))
			draw_rect(Rect2(p + Vector2(-9, -6), Vector2(18, 12)), Color(P.SPORE_CYAN, 0.9 * a), false, 1.0)
			draw_rect(Rect2(p + Vector2(-9, -6), Vector2(18, 3)), Color(P.DANGER, 0.8 * a))
			for dx in [-4.0, 4.0]:
				draw_circle(p + Vector2(dx, 1), 2.6, Color(P.BONE, a))
				draw_circle(p + Vector2(dx, 1), 1.0, Color(Color("2b2f36"), a))


	func p_seed(it: Dictionary) -> float:
		return float(it["pos"].x) * 0.01


## Coisas pintadas no chão: sombra do carro e manchas (sangue, queimado).
class GroundFx extends Node2D:
	var level: Node2D

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var v: RigidBody2D = level.avatar
		if v != null:
			var x := v.global_position.x
			var gy: float = level.terrain.height_at(x)
			var h := clampf((gy - v.global_position.y) / 160.0, 0.0, 1.0)
			var n: Vector2 = level.terrain.normal_at(x)
			var a := 0.45 * (1.0 - h)
			var w := 34.0 * (1.0 - h * 0.5)
			draw_set_transform(Vector2(x, gy), n.angle() + PI * 0.5, Vector2(1.0, 0.22))
			draw_circle(Vector2.ZERO, w, Color(0, 0, 0, a * 0.6))
			draw_circle(Vector2.ZERO, w * 0.7, Color(0, 0, 0, a))
			draw_set_transform(Vector2.ZERO)


## Manchas no chão: só redesenha quando surge uma mancha nova ou a câmera anda
## bastante (desenha só as que estão perto da tela).
class DecalLayer extends Node2D:
	const SPAN := 900.0
	var level: Node2D
	var dirty := true
	var _drawn_at := -INF

	func _process(_d: float) -> void:
		var cam_x := -get_viewport().get_canvas_transform().origin.x
		if dirty or absf(cam_x - _drawn_at) > 250.0:
			dirty = false
			_drawn_at = cam_x
			queue_redraw()

	func _draw() -> void:
		var lo := _drawn_at - SPAN * 0.5
		var hi := _drawn_at + SPAN
		for d: Array in level.decals:
			var p: Vector2 = d[0]
			if p.x < lo or p.x > hi:
				continue
			var r: float = d[1]
			var col: Color = d[2]
			var n2: Vector2 = level.terrain.normal_at(p.x)
			draw_set_transform(p, n2.angle() + PI * 0.5, Vector2(1.0, 0.3))
			draw_circle(Vector2.ZERO, r, col)
			draw_circle(Vector2(r * 0.6, 0).rotated(d[3]), r * 0.45, col)
			draw_circle(Vector2(r * 1.3, 0).rotated(d[3] + 1.7), r * 0.22, col)
			draw_set_transform(Vector2.ZERO)


## Pontes fracas, viadutos caídos e sobreviventes com sinalizador.
class HazardLayer extends Node2D:
	var level: Node2D
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var cam_x: float = level.avatar.global_position.x if level.avatar != null else 0.0
		for it: Dictionary in level.hazard_items:
			var x0: float = it["x"]
			if it["kind"] == "manada":
				if int(it["state"]) == 1 or (int(it["state"]) == 2 and absf(float(it["mx"]) - cam_x) < 900.0):
					_draw_manada(it)
				continue
			var x1: float = it.get("x1", x0)
			if x0 - cam_x > 900.0 or cam_x - x1 > 900.0:
				continue
			match it["kind"]:
				"tunel":
					_draw_tunnel(it, font)
				"ponte":
					_draw_bridge(it, font)
				"viaduto":
					_draw_viaduct(it, font)
				"sobrevivente":
					if not it["done"]:
						_draw_survivor(it)

	func _sign(x: float, text: String, font: Font, col: Color) -> void:
		var g: float = level.terrain.height_at(x)
		draw_rect(Rect2(x - 1, g - 40, 3, 40), Color("5a5f66"))
		draw_rect(Rect2(x - 16, g - 58, 34, 20), Color("e6e0d2"))
		draw_rect(Rect2(x - 16, g - 58, 34, 20), col, false, 2.0)
		draw_string(font, Vector2(x - 16, g - 44), text, HORIZONTAL_ALIGNMENT_CENTER, 34, 9, Color("1b222c"))

	func _draw_bridge(it: Dictionary, font: Font) -> void:
		var x0: float = it["x"]
		var x1: float = it["x1"]
		var y0: float = it["y"]
		var y1: float = level.terrain.height_at(x1)
		var wood := Color("6b4a2e")
		var dark := Color("3a2a1c")
		_sign(x0 - 260.0, "%d" % int(Balance.to_kmh(PhaseDefs.BRIDGE_LIMIT)), font, P.DANGER)
		# pilares dentro da ravina
		for k in [0.33, 0.66]:
			var px := lerpf(x0, x1, k)
			var py := lerpf(y0, y1, k)
			draw_line(Vector2(px, py + 6), Vector2(px - 10, py + TerrainGen.RAVINE_D), dark, 4.0)
			draw_line(Vector2(px, py + 6), Vector2(px + 10, py + TerrainGen.RAVINE_D), dark, 4.0)
		if not it["broken"]:
			var n := int((x1 - x0) / 12.0)
			for i in n:
				var a := Vector2(lerpf(x0, x1, float(i) / n), lerpf(y0, y1, float(i) / n))
				draw_rect(Rect2(a + Vector2(0, -1), Vector2(10, 6)), wood if i % 3 else wood.darkened(0.2))
			draw_line(Vector2(x0, y0 - 14), Vector2(x1, y1 - 14), wood.darkened(0.3), 1.5)
			for i in range(0, n + 1, 4):
				var a := Vector2(lerpf(x0, x1, float(i) / n), lerpf(y0, y1, float(i) / n))
				draw_line(a, a + Vector2(0, -14), wood.darkened(0.3), 1.5)
		else:
			# tocos nas pontas e tábuas no fundo
			draw_rect(Rect2(Vector2(x0, y0 - 1), Vector2(26, 6)), wood)
			draw_rect(Rect2(Vector2(x1 - 22, y1 - 1), Vector2(22, 6)), wood)
			var bottom := y0 + TerrainGen.RAVINE_D
			for i in 9:
				var bx := lerpf(x0 + 30, x1 - 30, i / 8.0)
				draw_set_transform(Vector2(bx, bottom - 4 - (i % 3) * 3), (i - 4) * 0.35, Vector2.ONE)
				draw_rect(Rect2(-6, -2, 12, 4), wood.darkened(0.15 * (i % 2)))
			draw_set_transform(Vector2.ZERO)

	func _draw_viaduct(it: Dictionary, font: Font) -> void:
		var x0: float = it["x"]
		var x1: float = it["x1"]
		var uy: float = it["y"]
		var uy1: float = it["y1"]
		var g1: float = level.terrain.height_at(x1)
		var con := Color("6f747b")
		_sign(x0 - TerrainGen.BUMP_BEFORE - 140.0, "2,2m", font, P.SPORE_AMBER)
		# pilar do fundo e a laje inclinada que desabou da frente
		draw_rect(Rect2(x1 - 28, uy1 - 30, 22, g1 - uy1 + 30), con.darkened(0.25))
		var slab := PackedVector2Array([Vector2(x0, uy - 30), Vector2(x1, uy1 - 34), Vector2(x1, uy1), Vector2(x0, uy)])
		draw_colored_polygon(slab, con)
		draw_polyline(PackedVector2Array([Vector2(x0, uy), Vector2(x1, uy1)]), con.darkened(0.4), 2.0)
		# vergalhões pendurados e faixa de alerta
		for i in 5:
			var rx := x0 + 6.0 + i * 5.0
			draw_line(Vector2(rx, uy - 2), Vector2(rx + 2, uy + 8 + (i % 2) * 4), Color("8c4a27"), 1.0)
		for i in int((x1 - x0) / 24.0):
			var sx := x0 + i * 24.0
			var f := float(i * 24.0) / (x1 - x0)
			draw_line(Vector2(sx, lerpf(uy - 26, uy1 - 30, f)), Vector2(sx + 10, lerpf(uy - 26, uy1 - 30, f + 0.03)), P.SPORE_AMBER, 2.0)

	func _draw_tunnel(it: Dictionary, font: Font) -> void:
		var x0: float = it["x"]
		var x1: float = it["x1"]
		var ry: float = float(it["y"]) - TerrainGen.TUN_CLEAR
		var ry1: float = float(it["y1"]) - TerrainGen.TUN_CLEAR
		var rock := Color("3b3530")
		_sign(x0 - 180.0, "MINA", font, P.SPORE_AMBER)
		# a encosta por cima do túnel
		var top := PackedVector2Array([Vector2(x0 - 60, ry - 10), Vector2(x0, ry - 4), Vector2(x0, ry),
			Vector2(x1, ry1), Vector2(x1, ry1 - 4), Vector2(x1 + 60, ry1 - 10),
			Vector2(x1 + 40, ry1 - 220), Vector2(x0 - 40, ry - 220)])
		draw_colored_polygon(top, rock)
		for i in 14:
			var f := float(i) / 13.0
			var px := lerpf(x0 + 10, x1 - 10, f)
			var py := lerpf(ry, ry1, f) - 20.0 - float((i * 37) % 120)
			draw_circle(Vector2(px, py), 6.0 + (i % 3) * 3.0, rock.lightened(0.08 * (i % 2)))
		# vigas de madeira na boca e na saída
		var wood := Color("6b4a2e")
		for bx: float in [x0, x1]:
			var g: float = level.terrain.height_at(bx)
			var by: float = ry if bx == x0 else ry1
			draw_rect(Rect2(bx - 6, by - 6, 8, g - by + 6), wood)
			draw_rect(Rect2(bx - 14, by - 10, 24, 7), wood.darkened(0.2))
		draw_line(Vector2(x0, ry), Vector2(x1, ry1), Color("1a1715"), 3.0)
		# desabamento na entrada, depois que o carro passa
		if it["collapsed"]:
			var g0: float = level.terrain.height_at(x0 + 30.0)
			for i in 16:
				var cx := x0 - 30.0 + float((i * 53) % 110)
				var cy := lerpf(g0 - 4.0, ry + 6.0, float((i * 29) % 16) / 16.0)
				draw_circle(Vector2(cx, cy), 7.0 + (i % 4) * 2.5, rock.lightened(0.05 * (i % 3)))

	func _draw_manada(it: Dictionary) -> void:
		var mx: float = it["mx"]
		var run := int(it["state"]) == 1
		var dust := Color(0.55, 0.5, 0.42, 0.22)
		for i in 18:
			var rx := mx - i * 10.0 - float((i * 7) % 5) * 3.0
			var g: float = level.terrain.height_at(rx) - float(i % 3) * 2.0
			var ph := t * (14.0 if run else 3.0) + i * 1.7
			var s := sin(ph)
			var lean := 4.0 if run else 1.0
			var pose := {"hip": Vector2(rx, g - 10), "shoulder": Vector2(rx + lean, g - 19), "head": Vector2(rx + lean + 1.5, g - 23),
				"foot_a": Vector2(rx + s * 5.0, g - maxf(0.0, -s) * 3.0), "foot_b": Vector2(rx - s * 5.0, g - maxf(0.0, s) * 3.0),
				"hand_a": Vector2(rx + lean + 6.0, g - 21 + s * 3.0), "hand_b": Vector2(rx + lean + 5.0, g - 17 - s * 3.0)}
			Painter.draw_person(self, pose, true)
			if run and i % 3 == 0:
				draw_circle(Vector2(rx - 6, g - 3), 6.0 + 3.0 * absf(sin(ph * 0.5)), dust)

	func _draw_survivor(it: Dictionary) -> void:
		var x: float = it["x"]
		var g: float = level.terrain.height_at(x)
		var wave := sin(t * 6.0 + x) * 4.0
		var pose := {"hip": Vector2(x, g - 10), "shoulder": Vector2(x, g - 19), "head": Vector2(x, g - 23),
			"foot_a": Vector2(x - 2, g), "foot_b": Vector2(x + 2, g),
			"hand_a": Vector2(x + 5, g - 30 + wave), "hand_b": Vector2(x - 4, g - 12),
			"top": Color("8a3b2a"), "legs": P.DENIM}
		Painter.draw_person(self, pose)
		# sinalizador vermelho na mão e o brilho pulsando
		var fl := Vector2(x + 5, g - 32 + wave)
		var pulse := 0.6 + 0.4 * sin(t * 11.0)
		draw_circle(fl, 10.0 * pulse, Color(1.0, 0.25, 0.15, 0.18))
		draw_circle(fl, 2.2, Color(1.0, 0.45, 0.3))
		# anel de resgate enchendo enquanto o carro espera parado
		var k: float = float(it["t"]) / level.RESCUE_TIME
		if k > 0.0:
			draw_arc(Vector2(x, g - 44), 7.0, -PI * 0.5, -PI * 0.5 + TAU * k, 24, P.SPORE_CYAN, 2.0)


## Fundo escuro das ravinas (atrás do carro e do chão), com névoa no fundo.
class RavineLayer extends Node2D:
	var level: Node2D

	func _draw() -> void:
		for it: Dictionary in level.hazard_items:
			if it["kind"] == "tunel":
				_draw_tunnel_back(it)
				continue
			if it["kind"] != "ponte":
				continue
			var x0: float = it["x"]
			var x1: float = it["x1"]
			var y0: float = it["y"]
			var deep := y0 + TerrainGen.RAVINE_D + 40.0
			var n := 8
			for i in n:
				var a := float(i) / n
				var col := Color("10151b").lerp(Color("1b222c"), a)
				draw_rect(Rect2(x0 - 2, lerpf(y0 - 30, deep, a), x1 - x0 + 4, (deep - y0 + 30) / n + 1), col)
			# rochas nas paredes
			for k in 6:
				draw_circle(Vector2(x0 + 6 + (k % 2) * 6, y0 + 30 + k * 36), 7.0, Color("2c3644"))
				draw_circle(Vector2(x1 - 6 - (k % 2) * 6, y0 + 50 + k * 34), 7.0, Color("2c3644"))

	## Parede do fundo da mina com escoras de madeira (atrás do carro).
	func _draw_tunnel_back(it: Dictionary) -> void:
		var x0: float = it["x"]
		var x1: float = it["x1"]
		var ry: float = float(it["y"]) - TerrainGen.TUN_CLEAR
		var ry1: float = float(it["y1"]) - TerrainGen.TUN_CLEAR
		var g0: float = float(it["y"]) + 4.0
		var g1: float = float(it["y1"]) + 4.0
		draw_colored_polygon(PackedVector2Array([Vector2(x0, ry), Vector2(x1, ry1), Vector2(x1, g1), Vector2(x0, g0)]), Color("1d1a18"))
		var wood := Color("4a3422")
		var n := int((x1 - x0) / 150.0)
		for i in range(1, n + 1):
			var px := x0 + i * 150.0
			var f := (px - x0) / (x1 - x0)
			var ty := lerpf(ry, ry1, f)
			var gy := lerpf(g0, g1, f)
			draw_rect(Rect2(px - 3, ty, 6, gy - ty), wood)
			draw_rect(Rect2(px - 12, ty, 24, 5), wood.darkened(0.15))
