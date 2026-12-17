extends RefCounted
## Definição das fases jogáveis do vertical slice (PRD §2). Sem prólogo: o jogo
## começa no carro da oficina, direto no Ato I.

const Balance := preload("res://core/balance.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")

const PHASES := {
	"1": {
		"title": "Ato I — Estrada Vicinal", "subtitle": "O carro da oficina",
		"mode": RideProfiles.CARRO, "length_m": Balance.ACT1_LENGTH_M, "seed": 1001,
		"terrain": {"slope": 0.09, "amp": 18.0, "wavelength": 560.0, "ramps": 6, "ramp_h": 34.0, "ramp_len": 128.0},
		"debris": 0, "infected": 40, "night": 0.35, "crates": 16,
		"hint": "D acelera · A freia e dá ré · no ar, D e A giram o carro · Espaço = propulsor",
		"touch_hint": "▶ acelera · ◀ freia e dá ré · no ar, ▶ e ◀ giram o carro · Propulsor",
	},
}


static func get_phase(id: String) -> Dictionary:
	return PHASES.get(id, {})


static func terrain_config(id: String) -> Dictionary:
	var p: Dictionary = PHASES[id]
	var t: Dictionary = (p["terrain"] as Dictionary).duplicate()
	t["length_px"] = float(p["length_m"]) * Balance.PX_PER_M + 600.0
	return t
