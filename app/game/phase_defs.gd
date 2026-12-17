extends RefCounted
## Definição das fases jogáveis do vertical slice (PRD §2).

const Balance := preload("res://core/balance.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")

const FOOT := &"pe"

const PHASES := {
	"0.1": {
		"title": "Fase 0.1 — A Pé", "subtitle": "A fuga começa no beco",
		"mode": FOOT, "length_m": 160.0, "seed": 101,
		"terrain": {"slope": 0.0, "amp": 6.0, "wavelength": 300.0},
		"debris": 4, "infected": 3, "night": 0.55,
		"hint": "D para correr · W para pular · Espaço para golpear com o bastão",
		"touch_hint": "▶ para correr · Pular · Golpe com o bastão",
	},
	"0.2": {
		"title": "Fase 0.2 — Skate", "subtitle": "Embalo ladeira abaixo",
		"mode": RideProfiles.SKATE, "length_m": 300.0, "seed": 202,
		"terrain": {"slope": -0.07, "amp": 14.0, "wavelength": 380.0, "ramps": 3, "ramp_h": 30.0},
		"debris": 3, "infected": 4, "night": 0.5,
		"hint": "D para remar · W pula no chão · W/S inclinam no ar · Espaço dá um impulso",
		"touch_hint": "▶ para remar · Empinar pula no chão · Empinar/Inclinar giram no ar · Arrancar dá um impulso",
	},
	"0.3": {
		"title": "Fase 0.3 — Patinete", "subtitle": "Velocidade entre destroços",
		"mode": RideProfiles.PATINETE, "length_m": 360.0, "seed": 303,
		"terrain": {"slope": -0.02, "amp": 10.0, "wavelength": 260.0, "ramps": 2, "ramp_h": 24.0},
		"debris": 8, "infected": 6, "night": 0.45,
		"hint": "Pule os destroços com W e desvie dos infectados",
		"touch_hint": "Pule os destroços com Empinar e desvie dos infectados",
	},
	"0.4": {
		"title": "Fase 0.4 — Bicicleta", "subtitle": "Fôlego até a oficina",
		"mode": RideProfiles.BICICLETA, "length_m": 450.0, "seed": 404,
		"terrain": {"slope": 0.04, "amp": 12.0, "wavelength": 460.0, "ramps": 2, "ramp_h": 22.0},
		"debris": 5, "infected": 8, "night": 0.4,
		"hint": "Pedalar gasta fôlego · solte D para recuperar · Espaço = arrancada",
		"touch_hint": "Pedalar gasta fôlego · solte ▶ para recuperar · Arrancar = arrancada",
	},
	"1": {
		"title": "Ato I — Estrada Vicinal", "subtitle": "A moto da oficina",
		"mode": RideProfiles.MOTO, "length_m": Balance.ACT1_LENGTH_M, "seed": 1001,
		"terrain": {"slope": 0.09, "amp": 18.0, "wavelength": 560.0, "ramps": 6, "ramp_h": 34.0, "ramp_len": 128.0},
		"debris": 0, "infected": 40, "night": 0.35, "crates": 16,
		"hint": "D acelera · A freia · W/S inclinam · Espaço/Shift = propulsor",
		"touch_hint": "▶ acelera · ◀ freia · Empinar/Inclinar giram a moto · Propulsor",
	},
}


static func get_phase(id: String) -> Dictionary:
	return PHASES.get(id, {})


static func is_foot(id: String) -> bool:
	return PHASES.has(id) and PHASES[id]["mode"] == FOOT


static func terrain_config(id: String) -> Dictionary:
	var p: Dictionary = PHASES[id]
	var t: Dictionary = (p["terrain"] as Dictionary).duplicate()
	t["length_px"] = float(p["length_m"]) * Balance.PX_PER_M + 600.0
	return t
