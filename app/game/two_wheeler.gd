extends RigidBody2D
## Base física compartilhada de duas rodas (skate, patinete, bicicleta e moto).
## Suspensão por raios: cada roda lança um raio do ponto de fixação para baixo,
## aplica mola + amortecedor e, na roda de tração, força ao longo da tangente do
## solo limitada pela aderência. A simulação fica em _integrate_forces; o
## desenho em _draw só lê o estado.

signal crashed
signal landed(impact: float)

const RideProfiles := preload("res://core/ride_profiles.gd")
const Balance := preload("res://core/balance.gd")
const Painter := preload("res://gfx/vehicle_painter.gd")
const Textures := preload("res://gfx/textures.gd")
const P := preload("res://gfx/palette.gd")

const WORLD_MASK := 1 | 4  # terreno + destroços
const MAX_AIR_SPIN := 6.5
const DASH_COOLDOWN := 1.1
const STAMINA_DRAIN := 8.0
const STAMINA_SPRINT_DRAIN := 26.0
const STAMINA_REGEN := 16.0
const STAMINA_RESUME := 25.0
const EXHAUSTED_DRIVE := 0.35

var profile: Dictionary = {}
var kind: StringName = &"moto"

## Entradas (-1..1). Com use_player_input, são lidas do InputMap.
var use_player_input := true
var throttle := 0.0
var pitch := 0.0
var jump_pressed := false
var boost_held := false

var god := false
var wheel_contact: Array[bool] = [false, false]
var wheel_local: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var ground_normal := Vector2.UP
var wheel_angle := 0.0
var crank := 0.0
var push_phase := 0.0
var speed_along := 0.0
var air_time := 0.0
var fuel := 0.0
var fuel_max := 0.0
var boost_left := 0.0
var boost_max := 0.0
var stamina := 0.0
var stamina_max := 0.0
var exhausted := false
var boosting := false
var is_crashed := false
var rpm := 900.0
var gear := 1
var lost_parts: Array = []
var _dash_cd := 0.0
var _upside_time := 0.0
var _head_shape_idx := -1
var _was_grounded := true
var _last_vy := 0.0
var _headlight: PointLight2D
var _wheel_shape := CircleShape2D.new()
var _wheel_query := PhysicsShapeQueryParameters2D.new()


func setup(p: Dictionary) -> void:
	profile = p
	kind = p["kind"]
	mass = p["mass"]
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 6
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	collision_layer = 2
	collision_mask = WORLD_MASK
	var mat := PhysicsMaterial.new()
	mat.friction = 0.15
	mat.bounce = 0.05
	physics_material_override = mat
	var wb: float = p["wheelbase"]
	var r: float = p["wheel_radius"]
	var rest: float = p["ride_height"] - r
	_wheel_shape.radius = r
	center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector2(0, rest * 0.3)
	inertia = mass * wb * wb / 5.0
	angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	angular_damp = 0.6
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	# chassi
	var body := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(wb * 0.9, 6.0)
	body.shape = box
	body.position = Vector2(0, -2)
	add_child(body)
	# batentes de suspensão: tocam o chão só quando a mola comprime demais
	for sx: float in [-0.5, 0.5]:
		var stop := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = r * 0.5
		stop.shape = c
		stop.position = Vector2(sx * wb, rest)
		add_child(stop)
	# cabeça do piloto: tocar o chão = queda
	var head := CollisionShape2D.new()
	var hc := CircleShape2D.new()
	hc.radius = 3.5
	head.shape = hc
	head.position = Vector2(2, -p["ride_height"] - 12.0)
	add_child(head)
	_head_shape_idx = head.get_index()
	for i in 2:
		wheel_local[i] = Vector2((-0.5 if i == 0 else 0.5) * wb, rest)
	fuel_max = p.get("fuel", 0.0)
	fuel = fuel_max
	boost_max = p.get("boost", 0.0)
	boost_left = boost_max
	stamina_max = p.get("stamina", 0.0)
	stamina = stamina_max
	_add_lights()


func _add_lights() -> void:
	var lantern := PointLight2D.new()
	lantern.texture = Textures.radial_light(128)
	lantern.texture_scale = 1.2
	lantern.energy = 0.55
	lantern.color = Color(1.0, 0.86, 0.66)
	lantern.position = Vector2(0, -profile["ride_height"] - 6.0)
	add_child(lantern)
	if kind == RideProfiles.MOTO or kind == RideProfiles.BICICLETA:
		_headlight = PointLight2D.new()
		_headlight.texture = Textures.headlight_cone(256, 128)
		_headlight.offset = Vector2(128, 0)
		_headlight.energy = 1.1 if kind == RideProfiles.MOTO else 0.6
		_headlight.color = Color(1.0, 0.93, 0.75)
		_headlight.position = Vector2(profile["wheelbase"] * 0.45, -10.0)
		_headlight.shadow_enabled = false
		add_child(_headlight)


func is_grounded() -> bool:
	return wheel_contact[0] or wheel_contact[1]


func speed() -> float:
	return linear_velocity.length()


func distance_m(start_x: float) -> float:
	return Balance.to_meters(global_position.x - start_x)


func can_drive() -> bool:
	if god:
		return true
	if bool(profile.get("motorized", false)):
		return fuel > 0.0
	return true


## Fração da força de tração disponível (fôlego esgotado = pedalada fraca).
func drive_factor() -> float:
	if god or stamina_max <= 0.0:
		return 1.0
	return EXHAUSTED_DRIVE if exhausted else 1.0


func refill() -> void:
	fuel = fuel_max
	boost_left = boost_max
	stamina = stamina_max
	exhausted = false


func _physics_process(delta: float) -> void:
	if use_player_input and not is_crashed:
		throttle = Input.get_action_strength("acelerar") - Input.get_action_strength("frear")
		pitch = Input.get_action_strength("cima") - Input.get_action_strength("baixo")
		boost_held = Input.is_action_pressed("propulsor")
		if Input.is_action_just_pressed("cima"):
			jump_pressed = true
	if is_crashed:
		throttle = 0.0
		pitch = 0.0
		boost_held = false
	_update_resources(delta)
	_update_visual_state(delta)
	queue_redraw()


func _update_resources(delta: float) -> void:
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	var pedaling := throttle > 0.05 and can_drive()
	if bool(profile.get("motorized", false)) and not god:
		var burn: float = profile.get("fuel_per_s", 4.0) * (0.15 + 0.85 * maxf(throttle, 0.0))
		fuel = maxf(fuel - burn * delta, 0.0)
	if stamina_max > 0.0 and not god:
		if pedaling:
			var drain := STAMINA_SPRINT_DRAIN if boost_held else STAMINA_DRAIN
			stamina = maxf(stamina - drain * delta, 0.0)
			if stamina <= 0.0:
				exhausted = true
		else:
			stamina = minf(stamina + STAMINA_REGEN * delta, stamina_max)
		if exhausted and stamina >= STAMINA_RESUME:
			exhausted = false
	boosting = false
	if boost_held and boost_max > 0.0 and (boost_left > 0.0 or god) and not is_crashed:
		boosting = true
		if not god:
			boost_left = maxf(boost_left - delta, 0.0)


func _update_visual_state(delta: float) -> void:
	var r: float = profile["wheel_radius"]
	if is_grounded():
		wheel_angle += speed_along / r * delta
	elif throttle > 0.0 and can_drive():
		wheel_angle += 18.0 * delta
	if throttle > 0.05 and can_drive():
		crank += delta * (4.0 + absf(speed_along) * 0.04) * (1.6 if boost_held else 1.0)
		push_phase = fmod(push_phase + delta * 1.6, 1.0)
	else:
		push_phase = 0.0
	if bool(profile.get("motorized", false)):
		var ratio := clampf(absf(speed_along) / float(profile["max_speed"]), 0.0, 1.2)
		gear = clampi(int(ratio * 4.0) + 1, 1, 4)
		var in_gear := ratio * 4.0 - (gear - 1)
		var target := 900.0 + 5600.0 * clampf(in_gear, 0.0, 1.0) + 900.0 * maxf(throttle, 0.0)
		if not is_grounded() and throttle > 0.0:
			target = 7200.0
		rpm = lerpf(rpm, target, minf(delta * 8.0, 1.0))
	if _headlight != null:
		_headlight.enabled = not is_crashed


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var dt := state.step
	var xf := state.transform
	var up := -xf.y.normalized()
	var fwd := xf.x.normalized()
	var space := state.get_space_state()
	var r: float = profile["wheel_radius"]
	var wb: float = profile["wheelbase"]
	var rest: float = profile["ride_height"] - r
	var g := float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	var k: float = mass * g * 0.5 / (float(profile["sag"]) * rest)
	var c: float = 2.0 * float(profile["damping_ratio"]) * sqrt(k * mass * 0.5)
	var grip: float = profile["grip"]
	var normal_force: Array[float] = [0.0, 0.0]
	var normals: Array[Vector2] = [Vector2.UP, Vector2.UP]
	var contacts: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	var travel := rest + 3.0
	_wheel_query.shape = _wheel_shape
	_wheel_query.collision_mask = WORLD_MASK
	_wheel_query.exclude = [get_rid()]
	for i in 2:
		var anchor_local := Vector2((-0.5 if i == 0 else 0.5) * wb, 0.0)
		var a := xf * anchor_local
		# a roda é um círculo varrido para baixo: degraus e destroços à frente
		# empurram a roda para cima antes do chassi bater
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
		contacts[i] = info.get("point", a - up * (dist + r))
		var rel := a - xf.origin
		var pv := state.linear_velocity + Vector2(-state.angular_velocity * rel.y, state.angular_velocity * rel.x)
		var f := maxf(k * comp - c * pv.dot(up), 0.0)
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
		var traction := grip * (normal_force[0] + normal_force[1])
		if kind == RideProfiles.MOTO or kind == RideProfiles.BICICLETA:
			traction = grip * maxf(normal_force[0], normal_force[1] * 0.35)
		var impulse := 0.0
		if throttle > 0.05 and can_drive():
			var drive: float = profile["drive_force"] * mass * throttle * drive_factor()
			if kind == RideProfiles.BICICLETA and boost_held and not exhausted:
				drive *= 1.6
			var fall := clampf(1.0 - pow(maxf(speed_along, 0.0) / max_speed, 2.0), 0.0, 1.0)
			impulse = minf(drive * fall, traction) * dt
		elif throttle < -0.05:
			if speed_along > 4.0 or (speed_along < -4.0 and not can_drive()):
				var brake: float = profile["brake_force"] * mass * (-throttle)
				impulse = -signf(speed_along) * minf(minf(brake, traction) * dt, absf(speed_along) * mass)
			elif speed_along > -float(profile["reverse_speed"]) and can_drive():
				impulse = -float(profile["drive_force"]) * 0.4 * mass * (-throttle) * dt
		else:
			impulse = -speed_along * float(profile["rolling_drag"]) * mass * dt
		# tração aplicada no centro de massa: sem empinar sozinho; quem empina é W/S
		state.apply_impulse(tangent * impulse, center_of_mass.rotated(xf.get_rotation()))
		# salto (ollie / bunny hop)
		if jump_pressed and float(profile["jump_impulse"]) > 0.0:
			state.apply_central_impulse(up * float(profile["jump_impulse"]) * mass)
		# impulso dos pés (skate e patinete)
		if boost_held and float(profile.get("dash", 0.0)) > 0.0 and _dash_cd <= 0.0 and speed_along < max_speed:
			state.apply_central_impulse(tangent * float(profile["dash"]) * mass * 0.5)
			_dash_cd = DASH_COOLDOWN
		# inclinação no chão (empinar)
		state.angular_velocity -= pitch * float(profile["air_torque"]) * 0.25 * dt
	else:
		state.angular_velocity -= pitch * float(profile["air_torque"]) * dt
		if absf(pitch) < 0.1:
			# assistência de pouso: sem comando, o veículo tende a nivelar
			var err := wrapf(xf.get_rotation(), -PI, PI)
			state.angular_velocity -= err * float(profile.get("air_assist", 2.0)) * dt
		state.angular_velocity = clampf(state.angular_velocity, -MAX_AIR_SPIN, MAX_AIR_SPIN)
	jump_pressed = false

	if boosting:
		var bf: float = profile.get("boost_force", 520.0)
		state.apply_central_impulse(fwd * bf * mass * dt)

	# pouso
	if grounded and not _was_grounded and air_time > 0.15:
		landed.emit(absf(_last_vy))
	air_time = 0.0 if grounded else air_time + dt
	_was_grounded = grounded
	_last_vy = state.linear_velocity.y

	# queda: cabeça no chão ou de cabeça para baixo apoiado
	if not is_crashed and not god:
		for ci in state.get_contact_count():
			if state.get_contact_local_shape(ci) == _head_shape_idx:
				_crash()
				break
		if absf(wrapf(xf.get_rotation(), -PI, PI)) > 2.0 and state.get_contact_count() > 0:
			_upside_time += dt
			if _upside_time > 0.6:
				_crash()
		else:
			_upside_time = 0.0


func _crash() -> void:
	if is_crashed:
		return
	is_crashed = true
	crashed.emit()


func _draw() -> void:
	var d := {
		"wheels": [wheel_local[0], wheel_local[1]],
		"wheel_r": profile.get("wheel_radius", 6.0),
		"wheel_angle": wheel_angle,
		"crank": crank,
		"push_phase": push_phase,
		"levels": profile.get("levels", {}),
		"boosting": boosting,
		"lost": lost_parts,
		"crouch": 1.0 if not is_grounded() else 0.0,
	}
	Painter.draw_vehicle(self, kind, d)
