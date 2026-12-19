extends RefCounted
## A Escalada: uma estrada só, da saída da cidade até o portão do Setor 4 no
## topo do Monte Kholodny, sem divisão por atos. Ela é cortada em trechos (como
## as áreas do Earn to Die 2): cada tentativa começa no início do trecho
## escolhido, e chegar ao fim dele libera o próximo. A paisagem, a subida e a
## horda mudam aos poucos de um trecho para o outro. O último termina no
## portão do bunker, que precisa ser arrombado.

const Balance := preload("res://core/balance.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")

## Ordem da subida.
const ORDER := ["1", "2", "3", "4", "5", "6"]

const PHASES := {
	"1": {
		"title": "Estrada Vicinal", "subtitle": "A saída da cidade, no carro da oficina",
		"mode": RideProfiles.CARRO, "length_m": Balance.ACT1_LENGTH_M, "seed": 1001, "style": "montanha",
		"terrain": {"slope": 0.09, "amp": 18.0, "wavelength": 560.0, "ramps": 6, "ramp_h": 34.0, "ramp_len": 128.0},
		"debris": 12, "infected": 40, "night": 0.35, "crates": 16, "snow": 0.0,
		"props": {"barril": 7, "pneu": 6, "vidro": 4, "cerca": 6},
		"story": "A cidade ficou para trás, tomada pelos esporos. O rádio repete 4625 kHz: o sinal vem do alto da serra.",
		"hint": "W acelera · S freia e dá ré · A/D giram o carro no ar · Espaço = propulsor",
		"touch_hint": "Pedais à direita · ↺ ↻ à esquerda giram o carro no ar · Propulsor",
	},
	"2": {
		"title": "Vale dos Esporos", "subtitle": "A névoa cor de âmbar desce do pinheiral",
		"mode": RideProfiles.CARRO, "length_m": 1700.0, "seed": 2002, "style": "montanha",
		"terrain": {"slope": 0.1, "amp": 18.0, "wavelength": 600.0, "ramps": 8, "ramp_h": 36.0, "ramp_len": 140.0},
		"debris": 16, "infected": 60, "night": 0.5, "crates": 18, "snow": 0.0,
		"props": {"barril": 8, "pneu": 6, "vidro": 3, "cerca": 9},
		"story": "No vale, os esporos ficam no ar como poeira. Placas soviéticas enferrujadas apontam para o Monte Kholodny.",
	},
	"3": {
		"title": "Serra Kholodny", "subtitle": "Curvas fechadas e precipícios",
		"mode": RideProfiles.CARRO, "length_m": 1900.0, "seed": 3003, "style": "montanha",
		"terrain": {"slope": 0.11, "amp": 20.0, "wavelength": 680.0, "ramps": 9, "ramp_h": 38.0, "ramp_len": 150.0},
		"debris": 18, "infected": 70, "night": 0.6, "crates": 20, "snow": 0.25,
		"props": {"barril": 8, "pneu": 7, "vidro": 2, "cerca": 10},
		"story": "A estrada vira pedra e gelo. Lá embaixo, a cidade é só uma mancha escura. A primeira neve começa a cair.",
	},
	"4": {
		"title": "Floresta Congelada", "subtitle": "Neve, pinheiros mortos e a horda que não dorme",
		"mode": RideProfiles.CARRO, "length_m": 2100.0, "seed": 4004, "style": "neve",
		"terrain": {"slope": 0.11, "amp": 20.0, "wavelength": 700.0, "ramps": 10, "ramp_h": 38.0, "ramp_len": 150.0},
		"debris": 20, "infected": 85, "night": 0.65, "crates": 22, "snow": 0.7, "uniform": 0.45,
		"props": {"barril": 6, "pneu": 6, "vidro": 2, "cerca": 12},
		"story": "Entre os pinheiros, cercas de arame com placas: ZONA MILITAR. Os infectados aqui usam fardas.",
	},
	"5": {
		"title": "Perímetro Soviético", "subtitle": "Postos de guarda e barricadas de concreto",
		"mode": RideProfiles.CARRO, "length_m": 2300.0, "seed": 5005, "style": "neve",
		"terrain": {"slope": 0.12, "amp": 19.0, "wavelength": 680.0, "ramps": 11, "ramp_h": 40.0, "ramp_len": 160.0},
		"debris": 28, "infected": 100, "night": 0.7, "crates": 24, "snow": 0.85, "uniform": 0.7,
		"props": {"barril": 10, "pneu": 6, "vidro": 4, "cerca": 14},
		"story": "O sinal está forte agora. Atrás do último morro, a luz do bunker pisca no escuro.",
	},
	"6": {
		"title": "Portão do Setor 4", "subtitle": "O bunker do Projeto Grib",
		"mode": RideProfiles.CARRO, "length_m": 2000.0, "seed": 6006, "style": "neve",
		"terrain": {"slope": 0.12, "amp": 19.0, "wavelength": 660.0, "ramps": 10, "ramp_h": 40.0, "ramp_len": 160.0},
		"debris": 26, "infected": 120, "night": 0.8, "crates": 22, "snow": 1.0, "uniform": 0.85,
		"props": {"barril": 10, "pneu": 6, "vidro": 3, "cerca": 14},
		"final": true,
		"story": "",
	},
}


static func get_phase(id: String) -> Dictionary:
	return PHASES.get(id, {})


static func count() -> int:
	return ORDER.size()


## Número do trecho (1..N) a partir do id.
static func index_of(id: String) -> int:
	return ORDER.find(id) + 1


static func id_at(n: int) -> String:
	return ORDER[clampi(n, 1, ORDER.size()) - 1]


static func is_final(id: String) -> bool:
	return bool(get_phase(id).get("final", false))


## Metros acumulados da subida até o começo do trecho (para o mapa da montanha).
static func start_m(id: String) -> float:
	var total := 0.0
	for k in ORDER:
		if k == id:
			return total
		total += float(PHASES[k]["length_m"])
	return total


static func total_m() -> float:
	var total := 0.0
	for k in ORDER:
		total += float(PHASES[k]["length_m"])
	return total


static func terrain_config(id: String) -> Dictionary:
	var p: Dictionary = PHASES[id]
	var t: Dictionary = (p["terrain"] as Dictionary).duplicate()
	t["length_px"] = float(p["length_m"]) * Balance.PX_PER_M + 600.0
	return t
