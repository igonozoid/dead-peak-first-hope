extends RefCounted
## Perfil físico do carro da oficina (MECHANICS.md §2): um hatch soviético velho,
## de dois eixos, entre-eixos longo, centro de massa baixo e tração nas 4 rodas.
## É o único veículo do vertical slice e recebe os upgrades da garagem.
## Unidades: px, px/s, px/s². Massa em kg "de jogo". `sag` é a fração do curso
## da suspensão comprimida em repouso; `damping_ratio` é a razão de amortecimento.

const UpgradeDefs := preload("res://core/upgrade_defs.gd")

const CARRO := &"carro"

const KINDS: Array[StringName] = [CARRO]

const BASE := {
	CARRO: {
		"wheelbase": 46.0, "wheel_radius": 9.0, "ride_height": 19.0, "mass": 300.0, "gravity_scale": 0.4,
		"drive_force": 470.0, "max_speed": 235.0, "reverse_speed": 60.0,
		"rolling_drag": 0.08, "brake_force": 620.0, "grip": 1.6,
		"air_torque": 14.0, "air_spin": 3.2, "air_brake": 30.0, "air_assist": 2.4, "ground_tilt": 2.5,
		"sag": 0.25, "damping_ratio": 0.7, "integrity": 100.0,
		"fuel": 100.0, "fuel_per_s": 3.2, "boost": 0.0, "armor": 0.0, "gun_rate": 0.0,
	},
}


static func has_kind(kind: StringName) -> bool:
	return BASE.has(kind)


## Perfil final do carro com os upgrades aplicados (níveis 0..MAX_LEVEL).
static func build(kind: StringName = CARRO, levels: Dictionary = {}) -> Dictionary:
	var p: Dictionary = (BASE[kind] as Dictionary).duplicate()
	p["kind"] = kind
	var lv := func(s: StringName) -> int: return clampi(int(levels.get(s, 0)), 0, UpgradeDefs.MAX_LEVEL)
	var motor: int = lv.call(&"motor")
	var trans: int = lv.call(&"transmissao")
	var pneus: int = lv.call(&"pneus")
	var tanque: int = lv.call(&"tanque")
	var grade: int = lv.call(&"grade")
	var prop: int = lv.call(&"propulsor")
	var arma: int = lv.call(&"arma")
	p["max_speed"] = float(p["max_speed"]) * (1.0 + 0.12 * motor)
	p["drive_force"] = float(p["drive_force"]) * (1.0 + 0.10 * motor + 0.14 * trans)
	p["grip"] = float(p["grip"]) * (1.0 + 0.15 * pneus)
	# pneus maiores: mais vão livre e aterrissagens mais estáveis
	p["wheel_radius"] = float(p["wheel_radius"]) + 0.5 * pneus
	p["ride_height"] = float(p["ride_height"]) + 0.8 * pneus
	p["damping_ratio"] = float(p["damping_ratio"]) + 0.05 * pneus
	p["air_assist"] = float(p["air_assist"]) + 0.3 * pneus
	p["fuel"] = float(p["fuel"]) * (1.0 + 0.28 * tanque)
	p["armor"] = [0.0, 0.35, 0.5, 0.62, 0.72][grade]
	p["integrity"] = float(p["integrity"]) + 15.0 * grade  # chapas soldadas
	p["boost"] = [0.0, 3.0, 4.5, 6.0, 8.0][prop]  # segundos de queima
	p["boost_force"] = 520.0 + 60.0 * prop
	p["gun_rate"] = [0.0, 1.2, 1.8, 2.5, 3.3][arma]  # tiros por segundo
	p["levels"] = levels.duplicate()
	return p
