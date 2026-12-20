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
		"mode": RideProfiles.CARRO, "length_m": 4000.0, "seed": 1001, "style": "montanha",
		"terrain": {"slope": 0.09, "amp": 18.0, "wavelength": 560.0, "ramps": 16, "ramp_h": 34.0, "ramp_len": 128.0},
		"debris": 32, "infected": 107, "night": 0.35, "crates": 43, "snow": 0.0,
		"props": {"barril": 19, "pneu": 16, "vidro": 11, "cerca": 16},
		"story": "A cidade ficou para trás, tomada pelos esporos. O rádio repete 4625 kHz: o sinal vem do alto da serra.",
		"hint": "W acelera · S freia e dá ré · A/D giram o carro no ar · Espaço = propulsor",
		"touch_hint": "Pedais à direita · ↺ ↻ à esquerda giram o carro no ar · Propulsor",
	},
	"2": {
		"title": "Vale dos Esporos", "subtitle": "A névoa cor de âmbar desce do pinheiral",
		"mode": RideProfiles.CARRO, "length_m": 4500.0, "seed": 2002, "style": "montanha",
		"terrain": {"slope": 0.1, "amp": 18.0, "wavelength": 600.0, "ramps": 21, "ramp_h": 36.0, "ramp_len": 140.0},
		"debris": 42, "infected": 159, "night": 0.5, "crates": 48, "snow": 0.0,
		"props": {"barril": 21, "pneu": 16, "vidro": 8, "cerca": 24},
		"story": "No vale, os esporos ficam no ar como poeira. Placas soviéticas enferrujadas apontam para o Monte Kholodny.",
	},
	"3": {
		"title": "Serra Kholodny", "subtitle": "Curvas fechadas e precipícios",
		"mode": RideProfiles.CARRO, "length_m": 5000.0, "seed": 3003, "style": "montanha",
		"terrain": {"slope": 0.11, "amp": 20.0, "wavelength": 680.0, "ramps": 24, "ramp_h": 38.0, "ramp_len": 150.0},
		"debris": 47, "infected": 184, "night": 0.6, "crates": 53, "snow": 0.25,
		"props": {"barril": 21, "pneu": 18, "vidro": 5, "cerca": 26},
		"story": "A estrada vira pedra e gelo. Lá embaixo, a cidade é só uma mancha escura. A primeira neve começa a cair.",
	},
	"4": {
		"title": "Floresta Congelada", "subtitle": "Neve, pinheiros mortos e a horda que não dorme",
		"mode": RideProfiles.CARRO, "length_m": 5500.0, "seed": 4004, "style": "neve",
		"terrain": {"slope": 0.11, "amp": 20.0, "wavelength": 700.0, "ramps": 26, "ramp_h": 38.0, "ramp_len": 150.0},
		"debris": 52, "infected": 223, "night": 0.65, "crates": 58, "snow": 0.7, "uniform": 0.45,
		"props": {"barril": 16, "pneu": 16, "vidro": 5, "cerca": 31},
		"story": "Entre os pinheiros, cercas de arame com placas: ZONA MILITAR. Os infectados aqui usam fardas.",
	},
	"5": {
		"title": "Perímetro Soviético", "subtitle": "Postos de guarda e barricadas de concreto",
		"mode": RideProfiles.CARRO, "length_m": 6000.0, "seed": 5005, "style": "neve",
		"terrain": {"slope": 0.12, "amp": 19.0, "wavelength": 680.0, "ramps": 29, "ramp_h": 40.0, "ramp_len": 160.0},
		"debris": 73, "infected": 261, "night": 0.7, "crates": 63, "snow": 0.85, "uniform": 0.7,
		"props": {"barril": 26, "pneu": 16, "vidro": 10, "cerca": 37},
		"story": "O sinal está forte agora. Atrás do último morro, a luz do bunker pisca no escuro.",
	},
	"6": {
		"title": "Portão do Setor 4", "subtitle": "O bunker do Projeto Grib",
		"mode": RideProfiles.CARRO, "length_m": 5000.0, "seed": 6006, "style": "neve",
		"terrain": {"slope": 0.12, "amp": 19.0, "wavelength": 660.0, "ramps": 25, "ramp_h": 40.0, "ramp_len": 160.0},
		"debris": 65, "infected": 300, "night": 0.8, "crates": 55, "snow": 1.0, "uniform": 0.85,
		"props": {"barril": 25, "pneu": 15, "vidro": 8, "cerca": 35},
		"final": true,
		"story": "",
	},
}


## Postos de gasolina abandonados do trecho (m desde o começo dele), a cada
## ~1,3–1,5 km. O 0 é a largada do trecho (o acampamento quando o comboio chega
## ali). Chegar a um posto reabastece o carro e o libera: na manhã seguinte o
## comboio anda até ele e as tentativas podem largar dali.
const POSTO_SPACING_M := 1600.0
## Veículos abandonados num posto (achar = rebocar para o acampamento).
const CAR_SPOTS := {"2-1": &"picape", "4-1": &"trator", "5-1": &"caminhao"}


static func car_at(pid: String) -> StringName:
	return CAR_SPOTS.get(pid, &"")


## Perigos e sobreviventes de cada trecho, em m locais. No trecho 1 cada coisa
## aparece primeiro onde errar custa pouco; nos outros eles se alternam.
## Um perigo nunca fica a menos de 200 m de um posto.
const HAZARD_PLAN := {
	"1": [["sobrevivente", 350.0], ["ponte", 800.0], ["viaduto", 1800.0], ["sobrevivente", 2200.0],
		["ponte", 3100.0], ["sobrevivente", 3450.0], ["viaduto", 3700.0]],
	# trecho 2: a manada corre atrás do carro numa reta longa, sem rampas
	"2": [["sobrevivente", 350.0], ["ponte", 800.0], ["manada", 1700.0], ["viaduto", 3350.0],
		["sobrevivente", 3700.0], ["ponte", 4100.0]],
	# trecho 3: túneis de mina escuros, de teto baixo
	"3": [["sobrevivente", 400.0], ["ponte", 900.0], ["tunel", 1600.0], ["sobrevivente", 2000.0],
		["viaduto", 2900.0], ["tunel", 3300.0], ["ponte", 4200.0], ["sobrevivente", 4500.0]],
}
## Manada: comprimento da reta da perseguição (m), velocidade da manada
## (px/s; 180 = 65 km/h) e a que distância atrás do carro ela aparece (px).
const MANADA_LEN_M := 700.0
const MANADA_SPEED := 180.0
const MANADA_GAP := 560.0
## De longe ela não fica mais atrás que isto (px): sempre à vista na câmera aberta.
const MANADA_HOLD := 240.0
const HAZARD_CYCLE := ["sobrevivente", "ponte", "viaduto", "sobrevivente", "viaduto", "ponte", "sobrevivente"]
## Velocidade máxima sobre a ponte fraca (px/s; 150 = 54 km/h).
const BRIDGE_LIMIT := 150.0


static func hazards(id: String) -> Array:
	var out: Array = []
	if HAZARD_PLAN.has(id):
		for h: Array in HAZARD_PLAN[id]:
			out.append({"kind": h[0], "m": float(h[1])})
	else:
		var length: float = float(get_phase(id)["length_m"])
		var ps: Array = postos(id)
		var n := int(length / 560.0)
		var m := 380.0
		var k := index_of(id)
		for i in n:
			var mm := m
			for p in ps:
				if absf(mm - float(p)) < 220.0:
					mm = float(p) + 240.0
			if mm > length - 300.0:
				break
			out.append({"kind": HAZARD_CYCLE[(i + k) % HAZARD_CYCLE.size()], "m": mm})
			m = mm + length / float(n + 1)
	var si := 0
	for h: Dictionary in out:
		h["id"] = "%s-%d" % [id, si]
		si += 1
	return out


static func survivor_ids() -> Array:
	var out: Array = []
	for id in ORDER:
		for h: Dictionary in hazards(id):
			if h["kind"] == "sobrevivente":
				out.append(h["id"])
	return out


static func postos(id: String) -> Array:
	var length: float = float(get_phase(id).get("length_m", 0.0))
	var n := maxi(int(ceil(length / POSTO_SPACING_M)) - 1, 0)
	var out: Array = [0.0]
	for k in n:
		out.append(roundf(length * float(k + 1) / float(n + 1) / 10.0) * 10.0)
	return out


static func posto_id(id: String, k: int) -> String:
	return "%s-%d" % [id, k]


## "3-2" -> ["3", 2]
static func split_posto(pid: String) -> Array:
	var parts := pid.split("-")
	if parts.size() != 2 or not PHASES.has(parts[0]):
		return []
	var k := int(parts[1])
	if k < 0 or k >= postos(parts[0]).size():
		return []
	return [parts[0], k]


static func is_valid_posto(pid: String) -> bool:
	return not split_posto(pid).is_empty()


## Metros de estrada desde a cidade até o posto.
static func posto_abs_m(pid: String) -> float:
	var sp := split_posto(pid)
	if sp.is_empty():
		return 0.0
	return start_m(sp[0]) + float(postos(sp[0])[sp[1]])


## Todos os postos da estrada, em ordem de subida.
static func all_postos() -> Array:
	var out: Array = []
	for id in ORDER:
		for k in postos(id).size():
			out.append(posto_id(id, k))
	return out


## Trecho em que fica um ponto da estrada (m desde a cidade).
static func stretch_at(abs_m: float) -> String:
	for id in ORDER:
		if abs_m < start_m(id) + float(PHASES[id]["length_m"]):
			return id
	return ORDER[ORDER.size() - 1]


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
	var feats: Array = []
	for h: Dictionary in hazards(id):
		var k: String = "parada" if h["kind"] == "sobrevivente" else h["kind"]
		feats.append({"kind": k, "x": 80.0 + float(h["m"]) * Balance.PX_PER_M})
	t["features"] = feats
	return t
