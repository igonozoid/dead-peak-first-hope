extends Node2D
## Uma fase jogável: monta terreno, fundo, iluminação, o carro, infectados,
## obstáculos de vários materiais e caixas; resolve colisões de gameplay,
## gore, dano e destruição do carro, tremor de tela e pausa de impacto, e avisa
## o fim com `finished`.

signal finished(result: Dictionary)

const Balance := preload("res://core/balance.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")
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
var _scrape_cd := 0.0
var _impact_cd := 0.0
var goal_x := 0.0
var kills := 0
var crates_broken := 0
var ended := false
var _end_timer := -1.0
var _outcome := ""
var _reason := ""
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


func setup(id: String, upgrade_levels: Dictionary = {}, game_settings: Dictionary = {}) -> void:
	phase_id = id
	phase = PhaseDefs.get_phase(id)
	levels = upgrade_levels
	settings = game_settings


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
	bd.build(style, float(phase["night"]), result["points"][0].y + 40.0)
	terrain = TerrainScript.new()
	var tcfg := PhaseDefs.terrain_config(phase_id)
	terrain.ramp_len = maxf(float(tcfg.get("ramp_len", 128.0)), float(tcfg.get("ramp_h", 34.0)) * TerrainGen.MAX_RAMP_RATIO)
	add_child(terrain)
	terrain.build(result, style)
	goal_x = START_X + float(phase["length_m"]) * Balance.PX_PER_M
	var cm := CanvasModulate.new()
	var night: float = phase["night"]
	cm.color = Color(1, 1, 1).lerp(Color(0.32, 0.36, 0.48), night)
	add_child(cm)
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
	var hint: String = phase["touch_hint"] if touch.visible and phase.has("touch_hint") else phase.get("hint", phase.get("subtitle", ""))
	hud.show_message(tr(phase["title"]) + "\n" + tr(hint), 5.0)


func _spawn_avatar() -> void:
	var y := terrain.height_at(START_X)
	var prof := RideProfiles.build(phase["mode"], levels)
	var v := VehicleScript.new()
	v.setup(prof)
	v.ramp_lips = terrain.ramps
	v.ramp_len = terrain.ramp_len
	v.position = Vector2(START_X, y - float(prof["ride_height"]) - 2.0)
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


func _spawn_infected() -> void:
	var count: int = phase["infected"]
	var pts: PackedVector2Array = terrain.points
	for i in count:
		var x := lerpf(START_X + 260.0, goal_x - 60.0, (i + _rng.randf_range(0.1, 0.9)) / maxf(count, 1))
		var z := InfectedScript.new()
		z.setup(pts, x, _rng, float(phase.get("uniform", 0.0)))
		z.target = avatar
		z.gore = gore
		z.splattered.connect(add_decal)
		add_child(z)
		infected.append(z)


func _near_ramp(x: float, clear: float = RAMP_CLEAR) -> bool:
	for r in terrain.ramps:
		if x > r - clear and x < r + clear * 1.6:
			return true
	return false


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
		if _near_ramp(x, 200.0) or n.x < -0.12:  # nada de obstáculo em subida forte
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
			if x < goal_x - 60.0:
				props.add(mat, x)


## 4 Arquivos Soviéticos por trecho: o 1º no chão, perto do meio; os outros
## no alto, logo depois do lábio de uma rampa (só pega quem salta direito); o
## último mais alto, para o propulsor. Os já achados aparecem apagados.
func _spawn_archives() -> void:
	var game := get_node_or_null("/root/Game")
	var list := Archives.of_stretch(phase_id)
	var ramps: Array = Array(terrain.ramps)
	ramps.sort()
	for k in list.size():
		var id: String = list[k][0]
		var pos: Vector2
		if k == 0 or ramps.is_empty():
			var x := _clear_of_ramps(lerpf(START_X, goal_x, 0.45))
			pos = Vector2(x, terrain.height_at(x) - 14.0)
		else:
			var ri := clampi(int(round(float(k) / list.size() * ramps.size())), 0, ramps.size() - 1)
			var r: float = ramps[ri]
			var lip_y := terrain.height_at(r)
			# 2º: no voo normal; 3º: só com velocidade; 4º: só com propulsor
			var lift: float = [0.0, 34.0, 62.0, 100.0][k]
			pos = Vector2(r + 40.0 + 14.0 * k, lip_y - lift)
		var taken: bool = game != null and game.state.has_archive(id)
		archive_items.append({"id": id, "pos": pos, "taken": taken, "got": false})


func _spawn_gate() -> void:
	gate = GateScript.new()
	var x := goal_x - 30.0
	gate.setup(Vector2(x, terrain.height_at(x)))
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
	return maxf(Balance.to_meters(_max_x - START_X), 0.0)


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
	shake = move_toward(shake, 0.0, get_physics_process_delta_time() * 30.0)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake if effects else Vector2.ZERO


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
	gate.hit(dv * (1.6 if avatar.boosting else 1.0))
	if not gate.is_broken():
		hud.show_message(tr("Portão: %d%%") % int(gate.hp_frac() * 100.0), 1.0)


## Pancada no chão (pouso pesado, fundo de suspensão): baque ou chassi metálico.
func _on_impact(dv: float, at: Vector2, collider: Object) -> void:
	if gate != null and collider == gate:
		_hit_gate(dv, at)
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
	})


func _on_crashed() -> void:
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
	var cp := Balance.CHECKPOINT_EVERY_M * Balance.PX_PER_M
	var idx := floorf(maxf(x, 0.0) / cp)
	hud.update_data({
		"mode": "carro", "scrap": _scrap_now(), "kills": kills,
		"progress": clampf((x - idx * cp) / cp, 0.0, 1.0),
		"progress_label": "%d m" % int(minf((idx + 1.0) * Balance.CHECKPOINT_EVERY_M, float(phase["length_m"]))),
		"trip": clampf(x / (goal_x - START_X), 0.0, 1.0), "stretch": tr(phase["title"]),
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
	k += minf(near / 4.0, 1.0) * 0.3 + (0.35 if v.boosting else 0.0)
	if ended:
		k = 0.0
	music.set_intensity(k)


func _scrap_now() -> int:
	var game := get_node_or_null("/root/Game")
	var base: int = game.state.scrap if game != null else 0
	return base + Balance.run_reward(distance_m(), kills, crates_broken)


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
