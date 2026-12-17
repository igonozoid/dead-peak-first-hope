extends RigidBody2D
## O carro da oficina: corpo rígido de dois eixos com suspensão por raios.
## Cada roda varre um círculo do ponto de fixação para baixo, aplica mola +
## amortecedor e, com tração nas 4 rodas, força ao longo da tangente do solo
## limitada pela aderência. Só 3 comandos: frente, trás e propulsor.
## No chão a tração vai no centro de massa (não empina por tecla); no ar,
## frente gira o nariz para cima e trás para baixo; sem comando, a assistência
## de pouso nivela o carro. A simulação fica em _integrate_forces; o desenho em
## _draw só lê o estado.

signal crashed
signal landed(impact: float)

const RideProfiles := preload("res://core/ride_profiles.gd")
const Balance := preload("res://core/balance.gd")
const Painter := preload("res://gfx/vehicle_painter.gd")
const Textures := preload("res://gfx/textures.gd")

const WORLD_MASK := 1 | 4  # terreno + destroços
const MAX_AIR_SPIN := 6.5
## Inclinação no ar (rad) a partir da qual o comando de giro perde força, para
## segurar o acelerador num salto não virar uma cambalhota sem querer.
const AIR_TILT_SOFT := 0.9
const AIR_TILT_FADE := 0.35
const UPSIDE_DOWN := 2.0
const UPSIDE_TIME := 0.6
const BOOST_TOP := 1.3

var profile: Dictionary = {}
var kind: StringName = RideProfiles.CARRO

## Entradas. Com use_player_input, são lidas do InputMap.
## throttle: +1 frente, -1 trás (freia e depois dá ré). No ar, gira o carro.
var use_player_input := true
var throttle := 0.0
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
var rpm := 900.0
var gear := 1
var lost_parts: Array = []
var _upside_time := 0.0
var _roof_shape_idx := -1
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
	mat.friction = 0.25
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
	hull.points = PackedVector2Array([Vector2(-half, -8), Vector2(half, -6), Vector2(half, 2),
		Vector2(half - 4, 5), Vector2(-half + 4, 5), Vector2(-half, 2)])
	body.shape = hull
	add_child(body)
	# batentes de suspensão: tocam o chão só quando a mola comprime demais
	for sx: float in [-0.5, 0.5]:
		var stop := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = r * 0.55
		stop.shape = c
		stop.position = Vector2(sx * wb, rest)
		add_child(stop)
	# cabine: o teto tocar o chão = queda (substitui a cabeça do piloto da moto)
	var roof := CollisionShape2D.new()
	var cab := ConvexPolygonShape2D.new()
	cab.points = PackedVector2Array([Vector2(-24, -11), Vector2(-20, -21), Vector2(5, -21), Vector2(13, -11)])
	roof.shape = cab
	add_child(roof)
	_roof_shape_idx = roof.get_index()
	for i in 2:
		wheel_local[i] = Vector2((-0.5 if i == 0 else 0.5) * wb, rest)
	fuel_max = p.get("fuel", 0.0)
	fuel = fuel_max
	boost_max = p.get("boost", 0.0)
	boost_left = boost_max
	_add_lights()


func _add_lights() -> void:
	var lantern := PointLight2D.new()
	lantern.texture = Textures.radial_light(128)
	lantern.texture_scale = 1.3
	lantern.energy = 0.5
	lantern.color = Color(1.0, 0.86, 0.66)
	lantern.position = Vector2(0, -12.0)
	add_child(lantern)
	_headlight = PointLight2D.new()
	_headlight.texture = Textures.headlight_cone(256, 128)
	_headlight.offset = Vector2(128, 0)
	_headlight.energy = 1.15
	_headlight.color = Color(1.0, 0.93, 0.75)
	_headlight.position = Vector2(profile["wheelbase"] * 0.5 + 7.0, -3.0)
	_headlight.shadow_enabled = false
	add_child(_headlight)


func is_grounded() -> bool:
	return wheel_contact[0] or wheel_contact[1]


func speed() -> float:
	return linear_velocity.length()


func distance_m(start_x: float) -> float:
	return Balance.to_meters(global_position.x - start_x)


func can_drive() -> bool:
	return god or fuel > 0.0


func refill() -> void:
	fuel = fuel_max
	boost_left = boost_max


## Ponta do cano da arma de teto, em coordenadas locais.
func muzzle_local() -> Vector2:
	return Painter.gun_muzzle(int((profile.get("levels", {}) as Dictionary).get(&"arma", 1)))


func _physics_process(delta: float) -> void:
	if use_player_input and not is_crashed:
		throttle = Input.get_action_strength("acelerar") - Input.get_action_strength("frear")
		boost_held = Input.is_action_pressed("propulsor")
	if is_crashed:
		throttle = 0.0
		boost_held = false
	_update_resources(delta)
	_update_visual_state(delta)
	queue_redraw()


func _update_resources(delta: float) -> void:
	if not god:
		var burn: float = profile.get("fuel_per_s", 3.2) * (0.15 + 0.85 * absf(throttle))
		fuel = maxf(fuel - burn * delta, 0.0)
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
	var ratio := clampf(absf(speed_along) / float(profile["max_speed"]), 0.0, 1.2)
	gear = clampi(int(ratio * 4.0) + 1, 1, 4)
	var in_gear := ratio * 4.0 - (gear - 1)
	var target := 900.0 + 5200.0 * clampf(in_gear, 0.0, 1.0) + 900.0 * absf(throttle)
	if not is_grounded() and throttle > 0.0:
		target = 6800.0
	rpm = lerpf(rpm, target, minf(delta * 8.0, 1.0))
	if _headlight != null:
		_headlight.enabled = not is_crashed


## Comando de giro no ar: frente (+1) gira o nariz para cima, trás (-1) para baixo.
## Perto de AIR_TILT_SOFT na direção comandada o comando some aos poucos.
static func air_command(tilt: float, rot: float) -> float:
	if absf(tilt) < 0.1:
		return 0.0
	var toward := -signf(tilt) * rot  # quanto já está inclinado para o lado pedido
	var fade := clampf((AIR_TILT_SOFT + AIR_TILT_FADE - toward) / AIR_TILT_FADE, 0.0, 1.0)
	return tilt * fade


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
	var travel := rest + 3.0
	_wheel_query.shape = _wheel_shape
	_wheel_query.collision_mask = WORLD_MASK
	_wheel_query.exclude = [get_rid()]
	for i in 2:
		var anchor_local := Vector2((-0.5 if i == 0 else 0.5) * wb, 0.0)
		var a := xf * anchor_local
		# a roda é um círculo varrido para baixo: degraus e destroços à frente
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
		var traction := grip * (normal_force[0] + normal_force[1])  # 4x4
		var impulse := 0.0
		if throttle > 0.05 and can_drive():
			var drive: float = profile["drive_force"] * mass * throttle
			var fall := clampf(1.0 - pow(maxf(speed_along, 0.0) / max_speed, 2.0), 0.0, 1.0)
			impulse = minf(drive * fall, traction) * dt
		elif throttle < -0.05:
			if speed_along > 4.0 or (speed_along < -4.0 and not can_drive()):
				var brake: float = profile["brake_force"] * mass * (-throttle)
				impulse = -signf(speed_along) * minf(minf(brake, traction) * dt, absf(speed_along) * mass)
			elif speed_along > -float(profile["reverse_speed"]) and can_drive():
				impulse = -float(profile["drive_force"]) * 0.5 * mass * (-throttle) * dt
		else:
			impulse = -speed_along * float(profile["rolling_drag"]) * mass * dt
		# tração aplicada no centro de massa: o carro não empina por tecla
		state.apply_impulse(tangent * impulse, center_of_mass.rotated(xf.get_rotation()))
	else:
		var rot := wrapf(xf.get_rotation(), -PI, PI)
		var cmd := air_command(throttle, rot)
		var target_w: float
		if cmd != 0.0:
			target_w = -cmd * float(profile["air_spin"])
		else:
			# assistência de pouso: sem comando, o carro volta a nivelar
			target_w = clampf(-rot * float(profile["air_assist"]) * 0.5, -float(profile["air_spin"]), float(profile["air_spin"]))
		state.angular_velocity = move_toward(state.angular_velocity, target_w, float(profile["air_torque"]) * dt)
		state.angular_velocity = clampf(state.angular_velocity, -MAX_AIR_SPIN, MAX_AIR_SPIN)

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
	_was_grounded = grounded
	_last_vy = state.linear_velocity.y

	# queda: teto no chão ou de cabeça para baixo apoiado
	if not is_crashed and not god:
		for ci in state.get_contact_count():
			if state.get_contact_local_shape(ci) == _roof_shape_idx:
				_crash()
				break
		if absf(wrapf(xf.get_rotation(), -PI, PI)) > UPSIDE_DOWN and state.get_contact_count() > 0:
			_upside_time += dt
			if _upside_time > UPSIDE_TIME:
				_crash()
		else:
			_upside_time = 0.0


func _crash() -> void:
	if is_crashed:
		return
	is_crashed = true
	crashed.emit()


func _draw() -> void:
	Painter.draw_car(self, {
		"wheels": [wheel_local[0], wheel_local[1]],
		"wheel_r": profile.get("wheel_radius", 9.0),
		"rest": float(profile.get("ride_height", 19.0)) - float(profile.get("wheel_radius", 9.0)),
		"wheelbase": profile.get("wheelbase", 46.0),
		"wheel_angle": wheel_angle,
		"levels": profile.get("levels", {}),
		"boosting": boosting,
		"lost": lost_parts,
	})
