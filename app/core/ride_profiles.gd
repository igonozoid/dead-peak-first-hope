extends RefCounted
## Perfis da base física compartilhada de duas rodas (MECHANICS.md §2).
## Skate, patinete e bicicleta variam atrito, impulso e altura de salto; a moto
## é o primeiro veículo motorizado e recebe upgrades da garagem.
## Unidades: px, px/s, px/s². Massa em kg "de jogo". `sag` é a fração do curso
## da suspensão comprimida em repouso; `damping_ratio` é a razão de amortecimento.

const UpgradeDefs := preload("res://core/upgrade_defs.gd")

const SKATE := &"skate"
const PATINETE := &"patinete"
const BICICLETA := &"bicicleta"
const MOTO := &"moto"

const KINDS: Array[StringName] = [SKATE, PATINETE, BICICLETA, MOTO]

const BASE := {
	SKATE: {
		"wheelbase": 18.0, "wheel_radius": 3.5, "ride_height": 9.0, "mass": 70.0,
		"drive_force": 260.0, "max_speed": 150.0, "reverse_speed": 30.0,
		"rolling_drag": 0.04, "brake_force": 380.0, "grip": 1.6,
		"jump_impulse": 290.0, "air_torque": 9.0, "sag": 0.22, "damping_ratio": 0.55, "air_assist": 2.5,
		"motorized": false, "stamina": 0.0, "fuel": 0.0, "boost": 0.0, "dash": 120.0,
	},
	PATINETE: {
		"wheelbase": 22.0, "wheel_radius": 4.0, "ride_height": 10.0, "mass": 72.0,
		"drive_force": 330.0, "max_speed": 175.0, "reverse_speed": 30.0,
		"rolling_drag": 0.10, "brake_force": 460.0, "grip": 1.9,
		"jump_impulse": 220.0, "air_torque": 7.0, "sag": 0.22, "damping_ratio": 0.55, "air_assist": 2.5,
		"motorized": false, "stamina": 0.0, "fuel": 0.0, "boost": 0.0, "dash": 160.0,
	},
	BICICLETA: {
		"wheelbase": 30.0, "wheel_radius": 7.0, "ride_height": 14.0, "mass": 80.0,
		"drive_force": 420.0, "max_speed": 200.0, "reverse_speed": 35.0,
		"rolling_drag": 0.12, "brake_force": 560.0, "grip": 2.2,
		"jump_impulse": 230.0, "air_torque": 6.5, "sag": 0.22, "damping_ratio": 0.55, "air_assist": 2.5,
		"motorized": false, "stamina": 100.0, "fuel": 0.0, "boost": 0.0, "dash": 0.0,
	},
	MOTO: {
		"wheelbase": 36.0, "wheel_radius": 8.0, "ride_height": 16.0, "mass": 150.0,
		"drive_force": 520.0, "max_speed": 230.0, "reverse_speed": 50.0,
		"rolling_drag": 0.10, "brake_force": 700.0, "grip": 2.0,
		"jump_impulse": 0.0, "air_torque": 6.0, "sag": 0.22, "damping_ratio": 0.55, "air_assist": 1.5,
		"motorized": true, "stamina": 0.0, "fuel": 100.0, "boost": 0.0, "dash": 0.0,
		"fuel_per_s": 4.0, "armor": 0.0, "gun_rate": 0.0,
	},
}


static func has_kind(kind: StringName) -> bool:
	return BASE.has(kind)


## Perfil final do veículo com os upgrades aplicados. Só a moto recebe upgrades
## no vertical slice; os leves ignoram `levels`.
static func build(kind: StringName, levels: Dictionary = {}) -> Dictionary:
	var p: Dictionary = (BASE[kind] as Dictionary).duplicate()
	p["kind"] = kind
	if not bool(p["motorized"]):
		return p
	var lv := func(s: StringName) -> int: return clampi(int(levels.get(s, 0)), 0, UpgradeDefs.MAX_LEVEL)
	var motor: int = lv.call(&"motor")
	var trans: int = lv.call(&"transmissao")
	var pneus: int = lv.call(&"pneus")
	var tanque: int = lv.call(&"tanque")
	var grade: int = lv.call(&"grade")
	var prop: int = lv.call(&"propulsor")
	var arma: int = lv.call(&"arma")
	p["max_speed"] = float(p["max_speed"]) * (1.0 + 0.13 * motor)
	p["drive_force"] = float(p["drive_force"]) * (1.0 + 0.10 * motor + 0.14 * trans)
	p["grip"] = float(p["grip"]) * (1.0 + 0.15 * pneus)
	p["damping_ratio"] = float(p["damping_ratio"]) + 0.06 * pneus
	p["air_assist"] = float(p["air_assist"]) + 0.4 * pneus
	p["fuel"] = float(p["fuel"]) * (1.0 + 0.40 * tanque)
	p["armor"] = [0.0, 0.35, 0.5, 0.62, 0.72][grade]
	p["boost"] = [0.0, 3.0, 4.5, 6.0, 8.0][prop]  # segundos de queima
	p["boost_force"] = 520.0 + 60.0 * prop
	p["gun_rate"] = [0.0, 1.2, 1.8, 2.5, 3.3][arma]  # tiros por segundo
	p["levels"] = levels.duplicate()
	return p
