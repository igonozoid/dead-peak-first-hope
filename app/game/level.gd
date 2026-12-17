extends Node2D
## Uma fase jogável: monta terreno, fundo, iluminação, o carro, infectados,
## destroços e caixas; resolve colisões de gameplay e avisa o fim com `finished`.

signal finished(result: Dictionary)

const Balance := preload("res://core/balance.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")
const TerrainGen := preload("res://game/terrain_gen.gd")
const PhaseDefs := preload("res://game/phase_defs.gd")
const TerrainScript := preload("res://game/terrain.gd")
const VehicleScript := preload("res://game/vehicle.gd")
const InfectedScript := preload("res://game/infected.gd")
const DebrisScript := preload("res://game/debris.gd")
const Backdrop := preload("res://gfx/backdrop.gd")
const HudScript := preload("res://ui/hud.gd")
const TouchControls := preload("res://ui/touch_controls.gd")
const EngineSynth := preload("res://audio/engine_synth.gd")
const P := preload("res://gfx/palette.gd")

const START_X := 80.0
const RUN_END_DELAY := 1.6
const STALL_SPEED := 8.0
const STALL_TIME := 2.0
const STALL_PROGRESS_PX := 24.0

var phase_id := "1"
var phase: Dictionary = {}
var levels: Dictionary = {}
var settings: Dictionary = {}
var god := false

var terrain: TerrainScript
var avatar: RigidBody2D  # o carro
var camera: Camera2D
var hud: Control
var touch: Control  # controles por toque (escondidos quando desligados)
var fx: Node2D
var infected: Array = []
var crates: Array = []  # [{"x":, "y":, "broken": bool}]
var debris: Array = []
var goal_x := 0.0
var kills := 0
var crates_broken := 0
var ended := false
var _end_timer := -1.0
var _outcome := ""
var _stall := 0.0
var _stall_x := 0.0
var _gun_cd := 0.0
var _tracers: Array = []  # [from, to, t]
var _rng := RandomNumberGenerator.new()
var _max_x := START_X


func setup(id: String, upgrade_levels: Dictionary = {}, game_settings: Dictionary = {}) -> void:
	phase_id = id
	phase = PhaseDefs.get_phase(id)
	levels = upgrade_levels
	settings = game_settings


func _ready() -> void:
	if phase.is_empty():
		phase = PhaseDefs.get_phase(phase_id)
	_rng.seed = int(phase["seed"]) * 31 + 7
	var style := "montanha"
	var result := TerrainGen.generate(int(phase["seed"]), PhaseDefs.terrain_config(phase_id))
	var bd := Backdrop.new()
	add_child(bd)
	bd.build(style, float(phase["night"]), result["points"][0].y + 40.0)
	terrain = TerrainScript.new()
	add_child(terrain)
	terrain.build(result, style)
	goal_x = START_X + float(phase["length_m"]) * Balance.PX_PER_M
	var cm := CanvasModulate.new()
	var night: float = phase["night"]
	cm.color = Color(1, 1, 1).lerp(Color(0.32, 0.36, 0.48), night)
	add_child(cm)
	_spawn_debris()
	_spawn_crates()
	_spawn_avatar()
	_spawn_infected()
	fx = FxLayer.new()
	fx.level = self
	fx.z_index = 5
	add_child(fx)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	camera.global_position = avatar.global_position
	add_child(camera)
	camera.make_current()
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
	var hint: String = phase["touch_hint"] if touch.visible and phase.has("touch_hint") else phase["hint"]
	hud.show_message(tr(phase["title"]) + "\n" + tr(hint), 5.0)


func _spawn_avatar() -> void:
	var y := terrain.height_at(START_X)
	var prof := RideProfiles.build(phase["mode"], levels)
	var v := VehicleScript.new()
	v.setup(prof)
	v.position = Vector2(START_X, y - float(prof["ride_height"]) - 2.0)
	v.crashed.connect(_on_crashed)
	v.landed.connect(_on_landed)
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
		z.setup(pts, x, _rng)
		z.target = avatar
		z.gore = bool(settings.get("gore", true))
		add_child(z)
		infected.append(z)


func _spawn_debris() -> void:
	var count: int = phase["debris"]
	for i in count:
		var x := lerpf(START_X + 200.0, goal_x - 80.0, (i + _rng.randf_range(0.2, 0.8)) / maxf(count, 1))
		var too_close := false
		for r in terrain.ramps:
			if absf(x - r) < 180.0:
				too_close = true
		if too_close:
			continue
		var d := DebrisScript.new()
		var n: Vector2 = terrain.normal_at(x)
		d.setup(Vector2(x, terrain.height_at(x)), atan2(n.x, -n.y), _rng.randi(), true)
		add_child(d)
		debris.append(d)


func _spawn_crates() -> void:
	var count: int = phase.get("crates", 0)
	for i in count:
		var x := lerpf(START_X + 300.0, goal_x - 100.0, (i + _rng.randf_range(0.1, 0.9)) / maxf(count, 1))
		crates.append({"x": x, "y": terrain.height_at(x), "broken": false, "t": 0.0})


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
		_resolve_crates()
		_update_gun(delta)
		_check_goal_and_fail(delta)
	elif _end_timer > 0.0:
		_end_timer -= delta
		if _end_timer <= 0.0:
			_emit_finished()
	for t in _tracers:
		t[2] -= delta
	_tracers = _tracers.filter(func(t: Array) -> bool: return t[2] > 0.0)
	_update_hud()


func _update_camera() -> void:
	var look := (avatar.linear_velocity * Vector2(0.35, 0.15)).limit_length(140.0)
	camera.global_position = avatar.global_position + Vector2(60, -40) + look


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
		if v.linear_velocity.length() > 45.0:
			_kill(z, v.linear_velocity * 0.8)
			# o carro empurra o corpo; a grade frontal reduz a perda de velocidade
			v.linear_velocity *= 1.0 - 0.08 * (1.0 - float(v.profile.get("armor", 0.0)))
		else:
			v.apply_central_impulse(Vector2(-40.0 * v.mass * delta, 0))


func _kill(z: Node2D, impact: Vector2) -> void:
	z.kill(impact)
	kills += 1
	_play_sfx("splat")


func _resolve_crates() -> void:
	for c in crates:
		if c["broken"]:
			continue
		var cpos := Vector2(c["x"], c["y"] - 6.0)
		if cpos.distance_to(avatar.global_position) < 20.0 and _avatar_speed() > 30.0:
			c["broken"] = true
			crates_broken += 1
			avatar.linear_velocity *= 0.95
			_play_sfx("crate")


func _update_gun(delta: float) -> void:
	var rate: float = avatar.profile.get("gun_rate", 0.0)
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
	hud.show_message(tr(msg), RUN_END_DELAY)
	_finish(RUN_END_DELAY)


func _finish(delay: float) -> void:
	ended = true
	_end_timer = delay


func _emit_finished() -> void:
	finished.emit({
		"phase": phase_id, "outcome": _outcome, "distance_m": distance_m(),
		"kills": kills, "crates": crates_broken,
	})


func _on_crashed() -> void:
	_play_sfx("crash")
	var game := get_node_or_null("/root/Game")
	if game != null:
		game.vibrate(180)
	_run_over("Capotou!")


func _on_landed(impact: float) -> void:
	if impact > 220.0:
		_play_sfx("thud")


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
		"fuel": v.fuel, "fuel_max": v.fuel_max, "boost": v.boost_left, "boost_max": v.boost_max,
		"speed_kmh": Balance.to_kmh(v.linear_velocity.length()), "rpm": v.rpm, "gear": v.gear,
	})
	touch.set_boost(v.boost_max > 0.0, v.boost_left > 0.0 or god)
	var game := get_node_or_null("/root/Game")
	touch.visible = game != null and game.touch_controls_enabled()
	hud.touch_layout = touch.visible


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
		for c in level.crates:
			var pos := Vector2(c["x"], c["y"])
			if c["broken"]:
				draw_line(pos + Vector2(-8, -1), pos + Vector2(-2, -2), P.OCHRE.darkened(0.4), 2.0)
				draw_line(pos + Vector2(3, -1), pos + Vector2(9, 0), P.OCHRE.darkened(0.4), 2.0)
			else:
				draw_rect(Rect2(pos + Vector2(-7, -13), Vector2(14, 13)), P.OCHRE.darkened(0.2))
				draw_line(pos + Vector2(-7, -13), pos + Vector2(7, 0), P.OCHRE_LIGHT, 1.0)
				draw_line(pos + Vector2(7, -13), pos + Vector2(-7, 0), P.OCHRE_LIGHT, 1.0)
		var gx: float = level.goal_x
		var cp: float = Balance.CHECKPOINT_EVERY_M * Balance.PX_PER_M
		var x: float = level.START_X + cp
		while x <= gx + 1.0:
			var y: float = level.terrain.height_at(x)
			draw_line(Vector2(x, y), Vector2(x, y - 34), P.STEEL, 2.0)
			draw_rect(Rect2(x - 14, y - 46, 28, 12), P.SLATE_LIGHT)
			var m := int(round((x - level.START_X) / Balance.PX_PER_M))
			draw_string(ThemeDB.fallback_font, Vector2(x - 12, y - 37), "%dm" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P.BONE)
			x += cp
