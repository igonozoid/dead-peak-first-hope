extends RigidBody2D
## O carro da oficina: corpo rígido de dois eixos com suspensão por raios.
## Cada roda varre um círculo do ponto de fixação para baixo, aplica mola +
## amortecedor e, com tração nas 4 rodas, força ao longo da tangente do solo
## limitada pela aderência.
## Comandos (ADR-003, estilo Earn to Die): acelerar, frear (freia e dá ré),
## girar para trás / para frente e propulsor. No ar, só os botões de giro
## giram o carro (forte e responsivo); sem giro apertado, uma assistência
## fraca nivela. No chão o giro dá um torque pequeno (levantar o nariz antes de
## uma rampa). Integridade: batidas, pousos duros e hordas amassam o carro,
## arrancam peças e, no zero, ele explode.
## A simulação fica em _integrate_forces; o desenho em _draw só lê o estado.

signal crashed
signal landed(impact: float)
signal damaged(amount: float, at: Vector2)
## Uma peça saiu voando: id, transformação global, velocidade.
signal part_lost(id: String, xform: Transform2D, velocity: Vector2)
signal destroyed
## Qualquer pancada perceptível (dv em px/s), com ponto e objeto atingido —
## a fase escolhe o som pelo material.
signal impact(dv: float, at: Vector2, collider: Object)

const RideProfiles := preload("res://core/ride_profiles.gd")
const Balance := preload("res://core/balance.gd")
const Painter := preload("res://gfx/vehicle_painter.gd")
const Textures := preload("res://gfx/textures.gd")
const P := preload("res://gfx/palette.gd")

const WORLD_MASK := 1 | 4  # terreno + obstáculos sólidos
const MAX_AIR_SPIN := 6.5
## Velocidade de giro máxima da assistência de pouso (rad/s).
const AIR_ASSIST_MAX := 1.5
## Quanto o carro pode inclinar acompanhando o voo, em volta do chão de pouso (rad).
const AIR_FOLLOW := 0.35
## Quão rápido o giro é contido com um eixo só no chão (rad/s²).
const ONE_AXLE_HOLD := 80.0
## Gravidade enquanto só a traseira ainda está na rampa.
const LIP_GRAVITY := 0.7
## Com só a traseira no chão, quanto o bico pode descer sozinho (rad/s).
const LIP_DIP := 0.45
## Depois disso no ar (s), qualquer voo vira salto (gravidade leve).
const AIR_FLOAT_AFTER := 0.35
const UPSIDE_DOWN := 2.0
const UPSIDE_TIME := 0.6
const BOOST_TOP := 1.3
## Variação brusca de velocidade num passo (px/s) que a lataria aguenta sem
## amassar; acima disso, cada px/s vira DAMAGE_PER_DV de dano.
const SAFE_DV := 190.0
const DAMAGE_PER_DV := 0.07
const IMPACT_DV := 70.0
## Peças da lataria que caem conforme a integridade (fração) baixa.
const BODY_PARTS := [["parachoque_d", 0.8], ["capo", 0.6], ["porta", 0.45], ["parachoque_t", 0.3]]
## Peças de upgrade que podem ser arrancadas por batidas fortes.
const UPGRADE_PARTS := ["grade", "arma", "propulsor", "tanque"]
## Câmbio automático de 4 marchas e motor com inércia própria. O giro é do
## motor, não das rodas: o acelerador sobe o giro na hora (conversor de torque
## patina até ~2,7 mil), cada marcha leva o carro até GEAR_TOP × velocidade
## máxima no corte, a troca derruba o giro e corta a força por SHIFT_TIME, a
## roda patinando faz o giro disparar, e no ar o pé no fundo bate no corte.
const IDLE_RPM := 850.0
const REDLINE := 6400.0
const UPSHIFT_RPM := 5900.0
const DOWNSHIFT_RPM := 2500.0
const STALL_RPM := 2700.0
## a 4ª é longa: na velocidade máxima o motor fica em ~4.900 rpm e sobra giro
## para o propulsor (até 1,3×) sem bater no corte
const GEAR_TOP := [0.42, 0.68, 1.0, 1.3]
const GEAR_PULL := [1.3, 1.12, 0.95, 0.85]
const SHIFT_TIME := 0.16
const SMOKE_AT := 0.45
const FIRE_AT := 0.25

var profile: Dictionary = {}
var kind: StringName = RideProfiles.CARRO

## Entradas. Com use_player_input, são lidas do InputMap.
## throttle: +1 acelerar, -1 frear (freia e depois dá ré).
## tilt: +1 girar para frente (nariz desce), -1 girar para trás (nariz sobe).
var use_player_input := true
var throttle := 0.0
var tilt := 0.0
var boost_held := false

var god := false
var wheel_contact: Array[bool] = [false, false]
var wheel_local: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var ground_normal := Vector2.UP
var wheel_angle := 0.0
var speed_along := 0.0
var air_time := 0.0
var fuel := 0.0
var fuel_max := 0.0
var boost_left := 0.0
var boost_max := 0.0
var boosting := false
var is_crashed := false
var is_destroyed := false
var rpm := IDLE_RPM
var gear := 1
## > 0 durante uma troca de marcha (segundos)
var shifting := 0.0
## 0..1: quanto as rodas patinam (força pedida além da aderência)
var wheel_slip := 0.0
var _limiter := 0.0
## x do lábio de cada rampa (a fase preenche): sair por ali é salto de verdade
var ramp_lips := PackedFloat32Array()
var ramp_len := 128.0
## o voo atual saiu de uma rampa (ou já durou o bastante): gravidade leve
var launched := false
var integrity := 100.0
var integrity_max := 100.0
var lost_parts: Array = []
var blood_spots: Array = []  # [pos local, raio]
var _blood_ver := 0
var _body: Node2D
var _antenna: Node2D
## Antena: mola amortecida empurrada pelos trancos e giros do carro.
var antenna_bend := 0.0
var _antenna_w := 0.0
var _antenna_prev_v := Vector2.ZERO
var _body_sig: Array = []
var firing := 0.0  # clarão do cano, segundos
var max_dv := 0.0  # maior impacto medido (para testes e balanceamento)
var _upside_time := 0.0
var _roof_shape_idx := -1
var _was_grounded := true
var _was_both := true
var _leaving_edge := false
var _last_vy := 0.0
var _prev_vel := Vector2.ZERO
var _pending_damage := 0.0
var _pending_impact: Array = []  # [dv, ponto, colisor]
## > 0 enquanto o assoalho/batentes raspam no chão em movimento (segundos)
var scraping := 0.0
var _ignore_impacts := 0
var _rng := RandomNumberGenerator.new()
var _headlight: PointLight2D
var light_boost := 0.0  # farol mais forte no escuro (túnel)
var _boost_light: PointLight2D
var _fire_light: PointLight2D
var _smoke: CPUParticles2D
var _fire: CPUParticles2D
var _wheel_shape := CircleShape2D.new()
var _wheel_query := PhysicsShapeQueryParameters2D.new()


func setup(p: Dictionary) -> void:
	profile = p
	kind = p["kind"]
	mass = p["mass"]
	# gravidade própria do carro: mais leve no ar, saltos longos (estilo Earn to Die)
	gravity_scale = 1.0  # leve só nos saltos (ver `launched`)
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 6
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	collision_layer = 2
	collision_mask = WORLD_MASK
	var mat := PhysicsMaterial.new()
	mat.friction = 0.08  # lataria escorrega no chão em vez de enganchar
	mat.bounce = 0.05
	physics_material_override = mat
	var wb: float = p["wheelbase"]
	var r: float = p["wheel_radius"]
	var rest: float = p["ride_height"] - r
	_wheel_shape.radius = r
	center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector2(0, rest * 0.5)  # baixo: o carro é difícil de capotar
	inertia = mass * wb * wb / 4.0
	angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	angular_damp = 0.8
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	# carroceria (para-choques e assoalho)
	var body := CollisionShape2D.new()
	var hull := ConvexPolygonShape2D.new()
	var half := wb * 0.5 + 8.0
	# frente e traseira chanfradas por baixo (como um esqui): um degrau ou a base
	# da rampa empurra o carro para cima em vez de travar o para-choque
	hull.points = PackedVector2Array([Vector2(-half, -8), Vector2(half, -6), Vector2(half, -2),
		Vector2(half - 11, 5), Vector2(-half + 9, 5), Vector2(-half, -1)])
	body.shape = hull
	add_child(body)
	# batentes de suspensão: pequenos e altos, só tocam o chão quando a mola passa
	# do fim do curso (pouso pesado). Grandes e baixos raspavam no pé de cada
	# subida e davam a "travada" da frente.
	for sx: float in [-0.5, 0.5]:
		var stop := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = r * 0.4
		stop.shape = c
		stop.position = Vector2(sx * wb, rest * 0.45)
		add_child(stop)
	# cabine: o teto tocar o chão = queda
	var roof := CollisionShape2D.new()
	var cab := ConvexPolygonShape2D.new()
	cab.points = PackedVector2Array(p.get("cab", [Vector2(-24, -11), Vector2(-20, -21), Vector2(5, -21), Vector2(13, -11)]))
	roof.shape = cab
	add_child(roof)
	_roof_shape_idx = roof.get_index()
	for i in 2:
		wheel_local[i] = Vector2((-0.5 if i == 0 else 0.5) * wb, rest)
	fuel_max = p.get("fuel", 0.0)
	fuel = fuel_max
	boost_max = p.get("boost", 0.0)
	boost_left = boost_max
	integrity_max = p.get("integrity", 100.0)
	integrity = integrity_max
	_rng.seed = 4625
	_add_lights()
	_add_particles()


func _add_lights() -> void:
	var lantern := PointLight2D.new()
	lantern.texture = Textures.radial_light(128)
	lantern.texture_scale = 1.3
	lantern.energy = 0.45
	lantern.color = Color(1.0, 0.86, 0.66)
	lantern.position = Vector2(0, -12.0)
	add_child(lantern)
	var front := float(profile["wheelbase"]) * 0.5 + 7.0
	_headlight = PointLight2D.new()
	_headlight.texture = Textures.headlight_cone(320, 140)
	_headlight.offset = Vector2(160, 0)
	_headlight.energy = 1.6
	_headlight.color = Color(1.0, 0.93, 0.75)
	_headlight.position = Vector2(front, -3.0)
	add_child(_headlight)
	# o brilho da lente e a lanterna traseira são pintados na carroceria: como
	# luzes de verdade, cada uma redesenhava a cena de novo (pesado no celular)
	_boost_light = PointLight2D.new()
	_boost_light.texture = Textures.radial_light(128)
	_boost_light.texture_scale = 1.4
	_boost_light.energy = 0.0
	_boost_light.color = Color(1.0, 0.62, 0.25)
	_boost_light.position = Vector2(-front - 22.0, -10.0)
	add_child(_boost_light)
	_fire_light = PointLight2D.new()
	_fire_light.texture = Textures.radial_light(128)
	_fire_light.texture_scale = 1.2
	_fire_light.energy = 0.0
	_fire_light.color = Color(1.0, 0.5, 0.15)
	_fire_light.position = Vector2(20, -14)
	add_child(_fire_light)


func _add_particles() -> void:
	_smoke = CPUParticles2D.new()
	_smoke.emitting = false
	_smoke.amount = 26
	_smoke.lifetime = 1.6
	_smoke.local_coords = false
	_smoke.position = Vector2(22, -10)
	_smoke.direction = Vector2(-0.3, -1)
	_smoke.spread = 25.0
	_smoke.gravity = Vector2(-30, -40)
	_smoke.initial_velocity_min = 10.0
	_smoke.initial_velocity_max = 30.0
	_smoke.texture = Textures.radial_light(32)
	_smoke.scale_amount_min = 0.25
	_smoke.scale_amount_max = 0.8
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.0))
	_smoke.scale_amount_curve = grow
	var sg := Gradient.new()
	sg.set_color(0, Color(0.35, 0.35, 0.37, 0.7))
	sg.set_color(1, Color(0.15, 0.15, 0.17, 0.0))
	_smoke.color_ramp = sg
	add_child(_smoke)
	_fire = CPUParticles2D.new()
	_fire.emitting = false
	_fire.amount = 30
	_fire.lifetime = 0.5
	_fire.local_coords = false
	_fire.position = Vector2(20, -11)
	_fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_fire.emission_rect_extents = Vector2(7, 2)
	_fire.direction = Vector2(0, -1)
	_fire.spread = 20.0
	_fire.gravity = Vector2(0, -90)
	_fire.initial_velocity_min = 10.0
	_fire.initial_velocity_max = 40.0
	_fire.texture = Textures.radial_light(16)
	_fire.scale_amount_min = 0.4
	_fire.scale_amount_max = 0.9
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fire.material = add
	var fg := Gradient.new()
	fg.set_color(0, Color(1.0, 0.9, 0.5, 1.0))
	fg.add_point(0.4, Color(1.0, 0.45, 0.1, 0.9))
	fg.set_color(fg.get_point_count() - 1, Color(0.3, 0.05, 0.02, 0.0))
	_fire.color_ramp = fg
	add_child(_fire)


func is_grounded() -> bool:
	return wheel_contact[0] or wheel_contact[1]


func speed() -> float:
	return linear_velocity.length()


func distance_m(start_x: float) -> float:
	return Balance.to_meters(global_position.x - start_x)


func can_drive() -> bool:
	return not is_destroyed and (god or fuel > 0.0)


func has_part(id: String) -> bool:
	return not lost_parts.has(id)


## Blindagem efetiva: a grade arrancada deixa de proteger.
func armor() -> float:
	return float(profile.get("armor", 0.0)) if has_part("grade") else 0.0


func gun_rate() -> float:
	return float(profile.get("gun_rate", 0.0)) if has_part("arma") else 0.0


func boost_installed() -> bool:
	return boost_max > 0.0 and has_part("propulsor")


func integrity_frac() -> float:
	return clampf(integrity / maxf(integrity_max, 1.0), 0.0, 1.0)


func refill() -> void:
	fuel = fuel_max
	boost_left = boost_max


## Ponta do cano da arma de teto, em coordenadas locais.
func muzzle_local() -> Vector2:
	return Painter.gun_muzzle(int((profile.get("levels", {}) as Dictionary).get(&"arma", 1)), kind)


## Depois de mover o carro "na mão" (testes, console), não conta como batida.
func ignore_impacts(steps: int = 3) -> void:
	_ignore_impacts = steps


## Sangue grudado na lataria (ponto global).
func add_blood(at: Vector2, radius: float = 2.0) -> void:
	var lp := to_local(at)
	lp.x = clampf(lp.x, -30.0, 32.0)
	lp.y = clampf(lp.y, -20.0, 4.0)
	blood_spots.append([lp, radius])
	_blood_ver += 1
	if blood_spots.size() > 28:
		blood_spots.pop_front()


## Dano à lataria. A grade/blindagem reduz; integridade zero = explosão.
func take_damage(amount: float, at: Vector2 = Vector2.INF) -> float:
	if god or is_destroyed or amount <= 0.0:
		return 0.0
	var dmg := amount * (1.0 - armor() * 0.7)
	integrity = maxf(integrity - dmg, 0.0)
	damaged.emit(dmg, global_position if at == Vector2.INF else at)
	var frac := integrity_frac()
	for bp: Array in BODY_PARTS:
		if frac < float(bp[1]) and has_part(bp[0]):
			_lose_part(bp[0])
	if dmg >= 6.0:
		var installed: Array = []
		var levels: Dictionary = profile.get("levels", {})
		for id: String in UPGRADE_PARTS:
			if has_part(id) and int(levels.get(StringName(id), 0)) > 0:
				installed.append(id)
		if not installed.is_empty() and _rng.randf() < 0.3:
			_lose_part(installed[_rng.randi() % installed.size()])
	if integrity <= 0.0:
		_destroy()
	return dmg


func _lose_part(id: String) -> void:
	if lost_parts.has(id):
		return
	lost_parts.append(id)
	var off: Vector2 = Painter.part_anchor(id)
	var kick := Vector2(_rng.randf_range(-60, 80), _rng.randf_range(-200, -90))
	part_lost.emit(id, global_transform * Transform2D(0.0, off), linear_velocity * 0.7 + kick)
	queue_redraw()


func _destroy() -> void:
	if is_destroyed:
		return
	is_destroyed = true
	for id: String in ["capo", "porta", "parachoque_d", "parachoque_t", "grade", "arma", "propulsor", "tanque"]:
		if has_part(id):
			_lose_part(id)
	apply_central_impulse(Vector2(0, -260) * mass)
	angular_velocity += _rng.randf_range(-4.0, 4.0)
	destroyed.emit()
	_crash()


func _physics_process(delta: float) -> void:
	if use_player_input and not is_crashed:
		throttle = Input.get_action_strength("acelerar") - Input.get_action_strength("frear")
		tilt = Input.get_action_strength("girar_frente") - Input.get_action_strength("girar_tras")
		boost_held = Input.is_action_pressed("propulsor")
	if is_crashed:
		throttle = 0.0
		tilt = 0.0
		boost_held = false
	scraping = maxf(scraping - delta, 0.0)
	if not _pending_impact.is_empty():
		var imp := _pending_impact
		_pending_impact = []
		impact.emit(imp[0], imp[1], imp[2])
	if _pending_damage > 0.0:
		var dmg := _pending_damage
		_pending_damage = 0.0
		take_damage(dmg)
	firing = maxf(firing - delta, 0.0)
	_update_antenna(delta)
	_update_resources(delta)
	_update_visual_state(delta)
	queue_redraw()


func _update_antenna(delta: float) -> void:
	if delta <= 0.0:
		return
	# aceleração no referencial do carro: frear joga a ponta para a frente,
	# acelerar para trás; pulos e pousos (eixo vertical) também sacodem
	var acc := (linear_velocity - _antenna_prev_v) / delta
	_antenna_prev_v = linear_velocity
	var local_acc := acc.rotated(-rotation)
	var push := clampf(local_acc.x * 0.12 - local_acc.y * 0.03 + angular_velocity * 15.0, -160.0, 160.0)
	_antenna_w += (push - antenna_bend * 260.0 - _antenna_w * 7.0) * delta
	antenna_bend = clampf(antenna_bend + _antenna_w * delta, -0.9, 0.9)


func _update_resources(delta: float) -> void:
	if not god:
		var burn: float = profile.get("fuel_per_s", 3.2) * (0.15 + 0.85 * absf(throttle))
		fuel = maxf(fuel - burn * delta, 0.0)
	boosting = false
	if boost_held and boost_installed() and (boost_left > 0.0 or god) and not is_crashed:
		boosting = true
		if not god:
			boost_left = maxf(boost_left - delta, 0.0)


func _update_visual_state(delta: float) -> void:
	var r: float = profile["wheel_radius"]
	if is_grounded():
		wheel_angle += speed_along / r * delta
	elif can_drive():
		wheel_angle += rpm / REDLINE * 30.0 * delta  # roda livre gira com o motor
	var frac := integrity_frac()
	_headlight.enabled = not is_destroyed and (frac > 0.15 or fmod(Time.get_ticks_msec() * 0.007, 1.0) > 0.3)
	_headlight.energy = (1.6 if has_part("parachoque_d") else 1.2) * (1.0 + light_boost)
	_boost_light.energy = (1.3 + randf() * 0.6) if boosting else 0.0
	_boost_light.enabled = boosting  # luz apagada ainda custa uma passada de desenho
	_smoke.emitting = frac < SMOKE_AT or is_destroyed
	_fire.emitting = frac < FIRE_AT or is_destroyed
	_fire_light.energy = (0.8 + randf() * 0.5) if _fire.emitting else 0.0
	_fire_light.enabled = _fire.emitting


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var dt := state.step
	var xf := state.transform
	var up := -xf.y.normalized()
	var fwd := xf.x.normalized()
	var space := state.get_space_state()
	var r: float = profile["wheel_radius"]
	var wb: float = profile["wheelbase"]
	var rest: float = profile["ride_height"] - r
	var g := float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)) * gravity_scale
	# impacto: quanto a velocidade mudou desde o fim do passo anterior que não
	# veio da gravidade nem das nossas forças (batida, fundo de suspensão)
	var dv := (state.linear_velocity - _prev_vel - Vector2(0, g * dt)).length()
	if _ignore_impacts > 0:
		_ignore_impacts -= 1
		dv = 0.0
	max_dv = maxf(max_dv, dv)
	if dv > SAFE_DV and not is_destroyed:
		_pending_damage += (dv - SAFE_DV) * DAMAGE_PER_DV
	if dv > IMPACT_DV and state.get_contact_count() > 0 and (_pending_impact.is_empty() or dv > float(_pending_impact[0])):
		_pending_impact = [dv, state.get_contact_collider_position(0), state.get_contact_collider_object(0)]
	if state.linear_velocity.length() > 60.0:
		for ci in state.get_contact_count():
			if state.get_contact_local_shape(ci) <= 2:
				scraping = 0.15
				break
	# a mola usa a gravidade do mundo (não a do carro, que é mais leve): com a
	# gravidade menor ela ficava mole demais e o batente da frente batia no chão
	var g_world := float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	var k: float = mass * g_world * 0.5 / (float(profile["sag"]) * rest)
	var c: float = 2.0 * float(profile["damping_ratio"]) * sqrt(k * mass * 0.5)
	var grip: float = profile["grip"]
	var normal_force: Array[float] = [0.0, 0.0]
	var normals: Array[Vector2] = [Vector2.UP, Vector2.UP]
	var travel := rest + 3.0
	_wheel_query.shape = _wheel_shape
	_wheel_query.collision_mask = WORLD_MASK
	_wheel_query.exclude = [get_rid()]
	for i in 2:
		var anchor_local := Vector2((-0.5 if i == 0 else 0.5) * wb, 0.0)
		var a := xf * anchor_local
		# a roda é um círculo varrido para baixo: degraus e obstáculos à frente
		# empurram a roda para cima antes da carroceria bater
		_wheel_query.transform = Transform2D(0.0, a)
		_wheel_query.motion = -up * travel
		var frac := space.cast_motion(_wheel_query)
		if frac.is_empty() or frac[1] >= 1.0:
			wheel_contact[i] = false
			wheel_local[i] = wheel_local[i].lerp(anchor_local + Vector2(0, rest), 0.3)
			continue
		var dist: float = frac[0] * travel
		var comp := rest - dist
		wheel_local[i] = anchor_local + Vector2(0, clampf(dist, rest * 0.2, rest))
		if comp <= 0.0:
			wheel_contact[i] = false
			continue
		_wheel_query.transform = Transform2D(0.0, a - up * (frac[1] * travel))
		_wheel_query.motion = Vector2.ZERO
		var info := space.get_rest_info(_wheel_query)
		var n: Vector2 = info.get("normal", up)
		if n.dot(up) < 0.2:
			n = up
		wheel_contact[i] = true
		normals[i] = n
		var rel := a - xf.origin
		var pv := state.linear_velocity + Vector2(-state.angular_velocity * rel.y, state.angular_velocity * rel.x)
		# fim de curso progressivo: perto do batente a mola endurece
		var f := maxf(k * comp + k * 4.0 * maxf(comp - rest * 0.6, 0.0) - c * pv.dot(up), 0.0)
		normal_force[i] = f
		state.apply_impulse(up * f * dt, rel)

	var grounded := wheel_contact[0] or wheel_contact[1]
	if grounded:
		ground_normal = (normals[0] if wheel_contact[0] else normals[1])
	var tangent := Vector2(-ground_normal.y, ground_normal.x)
	if tangent.dot(fwd) < 0.0:
		tangent = -tangent
	speed_along = state.linear_velocity.dot(tangent) if grounded else state.linear_velocity.dot(fwd)

	if grounded:
		var max_speed: float = profile["max_speed"]
		var traction := grip * (normal_force[0] + normal_force[1])  # 4x4
		var impulse := 0.0
		wheel_slip = 0.0
		if throttle > 0.05 and can_drive():
			var drive: float = profile["drive_force"] * mass * throttle * float(GEAR_PULL[gear - 1]) * _torque_curve(rpm)
			if shifting > 0.0:
				drive *= 0.35  # embreagem aberta na troca
			var fall := clampf(1.0 - pow(maxf(speed_along, 0.0) / max_speed, 2.0), 0.0, 1.0)
			var want := drive * fall
			if want > traction and want > 0.0:
				wheel_slip = clampf((want - traction) / want, 0.0, 1.0)
			impulse = minf(want, traction) * dt
		elif throttle < -0.05:
			if speed_along > 4.0 or (speed_along < -4.0 and not can_drive()):
				var brake: float = profile["brake_force"] * mass * (-throttle)
				impulse = -signf(speed_along) * minf(minf(brake, traction) * dt, absf(speed_along) * mass)
			elif speed_along > -float(profile["reverse_speed"]) and can_drive():
				impulse = -float(profile["drive_force"]) * 0.5 * mass * (-throttle) * dt
		else:
			impulse = -speed_along * float(profile["rolling_drag"]) * mass * dt
		# tração aplicada no centro de massa: o acelerador não empina o carro
		state.apply_impulse(tangent * impulse, center_of_mass.rotated(xf.get_rotation()))
		# no chão o giro é só um empurrão pequeno (levantar o nariz numa rampa)
		state.angular_velocity += tilt * float(profile.get("ground_tilt", 2.5)) * dt
		if wheel_contact[0] and wheel_contact[1]:
			_leaving_edge = false
		elif wheel_contact[0] and _was_both:
			_leaving_edge = true  # a dianteira acabou de passar do lábio/beira
		elif wheel_contact[1]:
			_leaving_edge = false
		if _leaving_edge:
			# só a traseira no chão saindo de uma rampa ou beira: a mola dela faria
			# o carro tombar de bico. Segura o bico como no ar, e os botões de
			# giro já valem aqui. (Pousar de traseira não entra: vem do ar.)
			var target_one := tilt * float(profile["air_spin"]) if absf(tilt) > 0.1 else LIP_DIP
			if state.angular_velocity > target_one:
				state.angular_velocity = move_toward(state.angular_velocity, target_one, ONE_AXLE_HOLD * dt)
	else:
		_leaving_edge = false
		var rot := wrapf(xf.get_rotation(), -PI, PI)
		var w := state.angular_velocity
		var target_w: float
		var accel: float = profile["air_torque"]
		if absf(tilt) > 0.1:
			target_w = tilt * float(profile["air_spin"])
		else:
			# sem giro apertado o carro acompanha a trajetória (a traseira não
			# fica pendurada na descida), limitado a ±AIR_FOLLOW em volta da
			# inclinação do chão onde vai pousar
			var desired := _landing_angle(state, space)
			target_w = clampf(wrapf(desired - rot, -PI, PI) * float(profile["air_assist"]), -AIR_ASSIST_MAX, AIR_ASSIST_MAX)
			accel *= 0.35
		# soltar o botão ou inverter o giro freia na hora: um toque curto gira
		# pouco e o carro não continua rodando sozinho (controle por toque)
		if signf(w) != signf(target_w) or absf(w) > absf(target_w):
			accel = maxf(accel, float(profile.get("air_brake", 30.0)))
		state.angular_velocity = move_toward(w, target_w, accel * dt)
		state.angular_velocity = clampf(state.angular_velocity, -MAX_AIR_SPIN, MAX_AIR_SPIN)

	_update_drivetrain(dt, grounded)

	if boosting:
		# o foguete empurra forte até ~1,3× a velocidade máxima e perde força
		# acima disso, para o carro não decolar como avião
		var bf: float = profile.get("boost_force", 520.0)
		var top: float = float(profile["max_speed"]) * BOOST_TOP
		var fade := 1.0 - clampf((state.linear_velocity.dot(fwd) - top) / (top * 0.3), 0.0, 1.0)
		state.apply_central_impulse(fwd * bf * fade * mass * dt)

	# pouso
	if grounded and not _was_grounded and air_time > 0.15:
		landed.emit(absf(_last_vy))
	air_time = 0.0 if grounded else air_time + dt
	# gravidade: inteira no chão e nos pulinhos de lombada (o carro gruda na
	# estrada em vez de flutuar a cada ondulação); leve (perfil) só em salto de
	# rampa, com propulsor no ar ou depois de AIR_FLOAT_AFTER no ar
	if grounded:
		launched = false
	elif _was_grounded and not launched:
		launched = _on_ramp_lip(xf.origin.x)
	if not grounded and (air_time > AIR_FLOAT_AFTER or boosting):
		launched = true
	gravity_scale = float(profile.get("gravity_scale", 1.0)) if launched else 1.0
	# saindo do lábio da rampa (só a traseira na tábua): meio-termo, para o salto
	# não perder a subida sem a frente ficar boiando
	if grounded and _leaving_edge and _on_ramp_lip(xf.origin.x):
		gravity_scale = LIP_GRAVITY
	_was_grounded = grounded
	_was_both = wheel_contact[0] and wheel_contact[1]
	_last_vy = state.linear_velocity.y

	# queda: teto no chão ou de cabeça para baixo apoiado
	if not is_crashed and not god:
		for ci in state.get_contact_count():
			# o portão de frente não conta: bater nele é o objetivo
			var other := state.get_contact_collider_object(ci)
			if state.get_contact_local_shape(ci) == _roof_shape_idx and not (other != null and other.has_method("hp_frac")):
				_crash()
				break
		if absf(wrapf(xf.get_rotation(), -PI, PI)) > UPSIDE_DOWN and state.get_contact_count() > 0:
			_upside_time += dt
			if _upside_time > UPSIDE_TIME:
				_crash()
		else:
			_upside_time = 0.0
	_prev_vel = state.linear_velocity


func _on_ramp_lip(x: float) -> bool:
	for r in ramp_lips:
		if x > r - ramp_len * 0.6 - 30.0 and x < r + 40.0:
			return true
	return false


## Motor e câmbio (ver GEAR_TOP): giro com inércia, troca automática com
## histerese (não fica trocando para cima e para baixo), corte de giro.
func _update_drivetrain(dt: float, grounded: bool) -> void:
	var max_speed: float = profile["max_speed"]
	var v := absf(speed_along)
	var coupled := REDLINE * v / (max_speed * float(GEAR_TOP[gear - 1]))
	shifting = maxf(shifting - dt, 0.0)
	_limiter = maxf(_limiter - dt, 0.0)
	var thr := absf(throttle) if can_drive() else 0.0
	if grounded and shifting <= 0.0:
		if gear < GEAR_TOP.size() and coupled > UPSHIFT_RPM and throttle > 0.05:
			gear += 1
			shifting = SHIFT_TIME
		elif gear > 1 and coupled < DOWNSHIFT_RPM * (0.8 if thr < 0.05 else 1.0):
			var lower := REDLINE * v / (max_speed * float(GEAR_TOP[gear - 2]))
			if lower < UPSHIFT_RPM - 600.0:
				gear -= 1
				shifting = SHIFT_TIME * 0.6
		coupled = REDLINE * v / (max_speed * float(GEAR_TOP[gear - 1]))
	var target: float
	var rate: float
	if is_destroyed or (not can_drive() and fuel <= 0.0):
		target = 0.0 if is_destroyed else IDLE_RPM * 0.6
		rate = 2500.0
	elif grounded:
		target = maxf(coupled, IDLE_RPM)
		if thr > 0.05:
			# conversor de torque: com o pé no fundo o motor sobe até o "stall"
			# mesmo parado, e a roda patinando deixa o giro escapar
			target = maxf(target, IDLE_RPM + (STALL_RPM - IDLE_RPM) * thr) + wheel_slip * 1800.0
		rate = 9000.0 if target > rpm else 6000.0
		if shifting > 0.0:
			rate = 14000.0  # a troca derruba o giro rápido
	else:
		wheel_slip = 0.0
		target = REDLINE + 300.0 if thr > 0.05 else IDLE_RPM
		# um pulinho não dispara o motor: a roda só fica livre depois de um tempo
		rate = (7000.0 if air_time > 0.25 else 2500.0) if target > rpm else 3500.0
	target = minf(target, REDLINE + 300.0)
	if _limiter > 0.0:
		target = REDLINE - 700.0
		rate = 20000.0
	rpm = minf(move_toward(rpm, target, rate * dt), REDLINE)
	if grounded and shifting <= 0.0 and not is_destroyed and can_drive():
		rpm = maxf(rpm, minf(coupled, REDLINE))  # roda no chão arrasta o motor junto
	# corte de giro só no ar (roda livre); no chão, empurrado pelo propulsor, o
	# giro só encosta no teto, sem "metralhar"
	if not grounded and rpm >= REDLINE and thr > 0.05:
		rpm = REDLINE
		_limiter = 0.05  # corte de giro: o motor "bate" no limitador


## Curva de torque 0..1 (cheia no meio do giro, cai no alto).
static func _torque_curve(r: float) -> float:
	return clampf(1.0 - 0.3 * pow((r - 3800.0) / 3200.0, 2.0), 0.6, 1.0)


## Ângulo que o carro "quer" no ar: a direção do voo, sem passar de
## ±AIR_FOLLOW da inclinação do chão no ponto previsto de pouso.
func _landing_angle(state: PhysicsDirectBodyState2D, space: PhysicsDirectSpaceState2D) -> float:
	var pos := state.transform.origin
	var vel := state.linear_velocity
	var ahead := pos + Vector2(vel.x * 0.35, 0.0)
	var q := PhysicsRayQueryParameters2D.create(ahead + Vector2(0, -40), ahead + Vector2(0, 900), WORLD_MASK, [get_rid()])
	var hit := space.intersect_ray(q)
	var slope := 0.0
	if not hit.is_empty():
		var n: Vector2 = hit["normal"]
		slope = wrapf(n.angle() + PI * 0.5, -PI, PI)
	if vel.x < 20.0:
		return slope
	var fly := atan2(vel.y, vel.x)
	return clampf(fly, slope - AIR_FOLLOW, slope + AIR_FOLLOW)


func _crash() -> void:
	if is_crashed:
		return
	is_crashed = true
	crashed.emit()


## A carroceria é desenhada num filho que só refaz o desenho quando algo nela
## muda (dano, peças, sangue, freio, tiro, propulsor): no celular, redesenhar o
## carro inteiro a cada quadro custava ~18 ms. As rodas giram a cada quadro.
func _draw() -> void:
	var pneus := int((profile.get("levels", {}) as Dictionary).get(&"pneus", 0))
	var r: float = profile.get("wheel_radius", 9.0)
	Painter.draw_wheels(self, kind, [wheel_local[0], wheel_local[1]], r, wheel_angle, pneus)
	if _body == null:
		_antenna = AntennaLayer.new()
		_antenna.car = self
		_antenna.show_behind_parent = true
		add_child(_antenna)  # antes da carroceria: fica atrás dela
		_body = BodyLayer.new()
		_body.car = self
		_body.show_behind_parent = true
		add_child(_body)
	_antenna.queue_redraw()
	var sig := [boosting, firing > 0.0, throttle < -0.05, lost_parts.size(), _blood_ver,
		snappedf(1.0 - integrity_frac(), 0.05), is_destroyed]
	if sig != _body_sig:
		_body_sig = sig
		_body.queue_redraw()


func body_paint() -> Dictionary:
	return {
		"skip_wheels": true,
		"kind": kind,
		"skip_antenna": true,
		"wheel_r": profile.get("wheel_radius", 9.0),
		"rest": float(profile.get("ride_height", 19.0)) - float(profile.get("wheel_radius", 9.0)),
		"wheelbase": profile.get("wheelbase", 46.0),
		"levels": profile.get("levels", {}),
		"boosting": boosting,
		"lost": lost_parts,
		"damage": snappedf(1.0 - integrity_frac(), 0.05),
		"blood": blood_spots,
		"burnt": is_destroyed,
		"firing": firing > 0.0,
		"braking": throttle < -0.05,
	}


class AntennaLayer extends Node2D:
	var car: Node2D

	func _draw() -> void:
		Painter.draw_antenna(self, car.antenna_bend, car.is_destroyed, Painter.geom(car.kind)["antenna"])


class BodyLayer extends Node2D:
	var car: Node2D

	func _draw() -> void:
		Painter.draw_car(self, car.body_paint())
