extends RefCounted
## Perfis físicos dos veículos (MECHANICS.md §2). O hatch da oficina é o do
## começo; os outros são achados quebrados na estrada e a mecânica do comboio
## põe para andar. Cada um tem os próprios 7 upgrades.
## Unidades: px, px/s, px/s². Massa em kg "de jogo". `sag` é a fração do curso
## da suspensão comprimida em repouso; `damping_ratio` é a razão de amortecimento.

const UpgradeDefs := preload("res://core/upgrade_defs.gd")

const CARRO := &"carro"
const PICAPE := &"picape"
const TRATOR := &"trator"
const CAMINHAO := &"caminhao"

const KINDS: Array[StringName] = [CARRO, PICAPE, TRATOR, CAMINHAO]

const NAMES := {
	&"carro": "Hatch da oficina",
	&"picape": "Picape 4x4",
	&"trator": "Trator de neve",
	&"caminhao": "Caminhão militar 6x6",
}
const BLURBS := {
	&"carro": "Leve e ágil, gira bem no ar.",
	&"picape": "Tração forte e lataria grossa; pesa nos saltos.",
	&"trator": "Esteiras: não escorrega e sobe qualquer rampa. Lento e quase não gira no ar.",
	&"caminhao": "Arromba portões e aguenta pancada; bebe muito combustível.",
}

const BASE := {
	CARRO: {
		"wheelbase": 46.0, "wheel_radius": 9.0, "ride_height": 19.0, "mass": 300.0, "gravity_scale": 0.4,
		"drive_force": 470.0, "max_speed": 235.0, "reverse_speed": 60.0,
		"rolling_drag": 0.08, "brake_force": 620.0, "grip": 1.6,
		"air_torque": 14.0, "air_spin": 3.2, "air_brake": 30.0, "air_assist": 2.4, "ground_tilt": 2.5,
		"sag": 0.25, "damping_ratio": 0.7, "integrity": 100.0,
		"fuel": 100.0, "fuel_per_s": 3.2, "boost": 0.0, "armor": 0.0, "gun_rate": 0.0,
		"gate_mult": 1.0, "base_armor": 0.0, "seats": 2,
		"cab": [Vector2(-24, -11), Vector2(-20, -21), Vector2(5, -21), Vector2(13, -11)],
	},
	# cabine curta e caçamba aberta; mais alta, mais pesada e mais forte
	PICAPE: {
		"wheelbase": 52.0, "wheel_radius": 10.5, "ride_height": 22.0, "mass": 380.0, "gravity_scale": 0.44,
		"drive_force": 560.0, "max_speed": 228.0, "reverse_speed": 60.0,
		"rolling_drag": 0.08, "brake_force": 620.0, "grip": 2.0,
		"air_torque": 11.0, "air_spin": 2.6, "air_brake": 26.0, "air_assist": 2.2, "ground_tilt": 2.2,
		"sag": 0.25, "damping_ratio": 0.75, "integrity": 140.0,
		"fuel": 125.0, "fuel_per_s": 3.7, "boost": 0.0, "armor": 0.0, "gun_rate": 0.0,
		"gate_mult": 1.4, "base_armor": 0.1, "seats": 4,
		"cab": [Vector2(-9, -11), Vector2(-6, -23), Vector2(11, -23), Vector2(20, -11)],
	},
	# esteiras: muita tração e força, pouca velocidade, quase não gira no ar
	TRATOR: {
		"wheelbase": 44.0, "wheel_radius": 8.0, "ride_height": 17.0, "mass": 450.0, "gravity_scale": 0.55,
		"drive_force": 640.0, "max_speed": 165.0, "reverse_speed": 70.0,
		"rolling_drag": 0.12, "brake_force": 900.0, "grip": 3.6,
		"air_torque": 5.0, "air_spin": 1.1, "air_brake": 20.0, "air_assist": 3.0, "ground_tilt": 1.4,
		"sag": 0.18, "damping_ratio": 0.9, "integrity": 170.0,
		"fuel": 140.0, "fuel_per_s": 2.9, "boost": 0.0, "armor": 0.0, "gun_rate": 0.0,
		"gate_mult": 1.6, "base_armor": 0.15, "tracks": true, "seats": 1,
		"cab": [Vector2(-15, -9), Vector2(-15, -30), Vector2(8, -30), Vector2(9, -9)],
	},
	# 6x6 do quartel: pesado, blindado, arromba portões; bebe muito
	CAMINHAO: {
		"wheelbase": 62.0, "wheel_radius": 12.0, "ride_height": 26.0, "mass": 620.0, "gravity_scale": 0.5,
		"drive_force": 520.0, "max_speed": 215.0, "reverse_speed": 55.0,
		"rolling_drag": 0.09, "brake_force": 560.0, "grip": 2.1,
		"air_torque": 7.0, "air_spin": 1.7, "air_brake": 20.0, "air_assist": 2.6, "ground_tilt": 1.6,
		"sag": 0.22, "damping_ratio": 0.8, "integrity": 230.0,
		"fuel": 170.0, "fuel_per_s": 6.0, "boost": 0.0, "armor": 0.0, "gun_rate": 0.0,
		"gate_mult": 2.4, "base_armor": 0.25, "six_wheels": true, "seats": 6,
		"cab": [Vector2(-37, -10), Vector2(-37, -29), Vector2(27, -27), Vector2(30, -10)],
	},
}


static func has_kind(kind: StringName) -> bool:
	return BASE.has(kind)


## Perfil final do carro com os upgrades aplicados (níveis 0..MAX_LEVEL).
static func build(kind: StringName = CARRO, levels: Dictionary = {}) -> Dictionary:
	if not BASE.has(kind):
		kind = CARRO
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
	var ba: float = p.get("base_armor", 0.0)
	p["armor"] = ba + (1.0 - ba) * [0.0, 0.35, 0.5, 0.62, 0.72][grade]
	p["integrity"] = float(p["integrity"]) + 15.0 * grade  # chapas soldadas
	p["boost"] = [0.0, 3.0, 4.5, 6.0, 8.0][prop]  # segundos de queima
	p["boost_force"] = 520.0 + 60.0 * prop
	p["gun_rate"] = [0.0, 1.2, 1.8, 2.5, 3.3][arma]  # tiros por segundo
	p["levels"] = levels.duplicate()
	return p
