extends RefCounted
## Estado da campanha: sucata, até que trecho da subida o jogador chegou,
## Arquivos Soviéticos achados, upgrades do carro e se a cartela de abertura
## já foi vista. Puro (sem nós) para ser testado e serializado em JSON.

const UpgradeDefs := preload("res://core/upgrade_defs.gd")
const Balance := preload("res://core/balance.gd")
const RideProfiles := preload("res://core/ride_profiles.gd")

const Archives := preload("res://core/archives.gd")

## Trechos da subida (PhaseDefs.ORDER tem o mesmo tamanho).
const MAX_STRETCH := 6
const SAVE_VERSION := 5
const PhaseDefs := preload("res://game/phase_defs.gd")

## A Escalada é uma corrida contra a água: cada tentativa é um dia; de noite o
## comboio de sobreviventes anda até o posto mais alto liberado e a água das
## chuvas sobe pela estrada. Dureza escolhida no começo da campanha.
const DIFFICULTIES := ["tranquila", "normal", "cruel"]
## Quanto a água sobe por dia (m de estrada).
const WATER_PER_DAY := {"tranquila": 0.0, "normal": 800.0, "cruel": 1100.0}
## A chuva aperta: a cada dia a água sobe tanto a mais (m), para o fim da subida
## também ter pressa.
const WATER_ACCEL := {"tranquila": 0.0, "normal": 80.0, "cruel": 110.0}
## Onde a água está no dia 1 (m de estrada; negativo = ainda no vale, abaixo da cidade).
const WATER_START_M := -7000.0
## Distância (m) em que o rádio começa a avisar que a água está perto.
const WATER_WARN_M := 1000.0
## A água para a esta distância do acampamento quando não pode passar dele.
const WATER_HOLD_M := 60.0
## Sobreviventes que o comboio perde por noite com a água no acampamento (Normal).
const LOSS_PER_NIGHT := 2
const START_SURVIVORS := 12
## Quantas cruzes (onde o carro parou) o mapa guarda.
const MAX_MARKS := 12
## O veículo do começo (o hatch da oficina).
const VEHICLE := "carro"

var scrap: int = 0
## A cartela "Dia 0" (fuga da cidade no carro da oficina) já foi mostrada.
var intro_seen: bool = false
## maior trecho liberado (1..MAX_STRETCH)
var stretch: int = 1
## a subida terminou (portão do Setor 4 arrombado)
var campaign_done: bool = false
## ids dos Arquivos Soviéticos achados ("trecho-n")
var archives: Array = []
## melhor distância (m) em cada trecho: id -> m
var best_by_stretch: Dictionary = {}
var difficulty: String = "normal"
var day: int = 1
## m de estrada (desde a cidade) até onde a água chegou
var water_m: float = WATER_START_M
## posto onde o comboio está acampado
var convoy_posto: String = "1-0"
var survivors: int = START_SURVIVORS
var lost_survivors: int = 0
## sobreviventes resgatados na estrada (ids "trecho-k" de PhaseDefs.hazards)
var rescued: Array = []
## postos liberados ("trecho-k"; o 0 de cada trecho é a largada dele)
var postos: Array = ["1-0"]
## de onde sai a próxima tentativa
var start_posto: String = "1-0"
## onde o carro parou nas últimas tentativas (m de estrada)
var marks: Array = []
## O que resta do portão do Setor 4 (as pancadas ficam de um dia para o outro).
var gate_hp := 1.0
## a água pegou o comboio na dureza Cruel
var campaign_lost: bool = false
var upgrades: Dictionary = {}  # veículo (String) -> {slot: nível}
## veículos prontos no acampamento e o que sai amanhã
var cars: Array = [VEHICLE]
## achados hoje: a mecânica põe para andar durante a noite
var cars_towed: Array = []
var vehicle: String = VEHICLE
var best_distance_m: float = 0.0
var total_kills: int = 0
var runs: int = 0
var unlocked_all: bool = false
var settings: Dictionary = {
	"locale": "auto",  # "auto" segue o idioma do celular/sistema
	"resolution": "leve",
	"gore": true,
	"effects": true,
	"volume": 0.8,  # efeitos sonoros (barramento "Efeitos")
	"music": 0.6,  # trilha heavy metal (barramento "Musica")
	"sound": true,
	"vibration": true,
	"touch": "auto",  # controles na tela: auto (só em tela de toque), on, off
}


func _init() -> void:
	upgrades[VEHICLE] = UpgradeDefs.empty_levels()


func levels_for(vehicle: String) -> Dictionary:
	if not upgrades.has(vehicle):
		upgrades[vehicle] = UpgradeDefs.empty_levels()
	return upgrades[vehicle]


func level_of(vehicle: String, slot: StringName) -> int:
	return int(levels_for(vehicle).get(slot, 0))


func next_cost(vehicle: String, slot: StringName) -> int:
	var l := level_of(vehicle, slot)
	if l >= UpgradeDefs.MAX_LEVEL:
		return -1
	return UpgradeDefs.cost(slot, l + 1)


func can_buy(vehicle: String, slot: StringName) -> bool:
	var c := next_cost(vehicle, slot)
	return c > 0 and scrap >= c


## Compra o próximo nível. Retorna false sem alterar nada se não puder.
func buy(vehicle: String, slot: StringName) -> bool:
	if not UpgradeDefs.is_valid_slot(slot) or not can_buy(vehicle, slot):
		return false
	scrap -= next_cost(vehicle, slot)
	levels_for(vehicle)[slot] = level_of(vehicle, slot) + 1
	return true


## Registra o fim de uma corrida e devolve a sucata ganha.
func record_run(distance_m: float, kills: int, crates: int) -> int:
	var reward := Balance.run_reward(distance_m, kills, crates)
	scrap += reward
	runs += 1
	total_kills += maxi(kills, 0)
	best_distance_m = maxf(best_distance_m, distance_m)
	return reward


## Achou um veículo abandonado: vai rebocado e fica pronto amanhã.
func find_car(kind: String) -> bool:
	if kind == "" or kind in cars or kind in cars_towed:
		return false
	cars_towed.append(kind)
	return true


func has_car(kind: String) -> bool:
	return kind in cars


func set_vehicle(kind: String) -> void:
	if kind in cars:
		vehicle = kind


## Os veículos de trechos já passados (saves antigos, console).
func _grant_cars_before(n: int) -> void:
	for pid: String in PhaseDefs.CAR_SPOTS:
		if PhaseDefs.index_of(PhaseDefs.split_posto(pid)[0]) < n and not String(PhaseDefs.CAR_SPOTS[pid]) in cars:
			cars.append(String(PhaseDefs.CAR_SPOTS[pid]))


func unlock_all() -> void:
	unlocked_all = true
	_grant_cars_before(MAX_STRETCH + 1)
	intro_seen = true
	for pid in PhaseDefs.all_postos():
		free_posto(pid)
	stretch = MAX_STRETCH


## Libera até o começo do trecho n (console e testes).
func set_stretch(n: int) -> void:
	n = clampi(n, 1, MAX_STRETCH)
	intro_seen = true
	for pid in PhaseDefs.all_postos():
		if PhaseDefs.index_of(PhaseDefs.split_posto(pid)[0]) <= n and PhaseDefs.split_posto(pid)[1] == 0:
			free_posto(pid)
	stretch = n
	_grant_cars_before(n)
	convoy_posto = PhaseDefs.posto_id(PhaseDefs.id_at(n), 0)
	start_posto = convoy_posto


## Chegou ao fim do trecho n: libera o seguinte. Retorna true se liberou um novo.
func complete_stretch(n: int) -> bool:
	if n >= MAX_STRETCH:
		var first := not campaign_done
		campaign_done = true
		return first
	var first_time := free_posto(PhaseDefs.posto_id(PhaseDefs.id_at(n + 1), 0))
	stretch = maxi(stretch, n + 1)
	return first_time


func free_posto(pid: String) -> bool:
	if not PhaseDefs.is_valid_posto(pid) or pid in postos:
		return false
	postos.append(pid)
	return true


func posto_free(pid: String) -> bool:
	return pid in postos


func convoy_m() -> float:
	return PhaseDefs.posto_abs_m(convoy_posto)


## Posto liberado mais alto da estrada.
func highest_posto() -> String:
	var best := "1-0"
	for pid in postos:
		if PhaseDefs.posto_abs_m(pid) > PhaseDefs.posto_abs_m(best):
			best = pid
	return best


## Postos de onde dá para largar: liberados, sem água e não acima do comboio.
func can_start_from(pid: String) -> bool:
	if not posto_free(pid):
		return false
	var m := PhaseDefs.posto_abs_m(pid)
	return m >= water_m + WATER_HOLD_M * 0.5 and (m <= convoy_m() or unlocked_all or campaign_done)


func set_start(pid: String) -> bool:
	if not can_start_from(pid):
		return false
	start_posto = pid
	return true


## Quanto a água sobe na noite de hoje.
func water_rate() -> float:
	return float(WATER_PER_DAY.get(difficulty, 800.0)) + float(WATER_ACCEL.get(difficulty, 40.0)) * (day - 1)


## Água a quantos metros do acampamento (negativo = já chegou).
func water_gap_m() -> float:
	return convoy_m() - water_m


func set_difficulty(d: String) -> void:
	if d in DIFFICULTIES:
		difficulty = d


func add_mark(abs_m: float) -> void:
	marks.append(roundf(abs_m))
	while marks.size() > MAX_MARKS:
		marks.pop_front()


## A noite depois de uma tentativa: o comboio sobe até o posto liberado mais
## alto, a água sobe e, se alcançar o acampamento, custa gente (ou, no Cruel,
## a campanha). Devolve o relatório para a cartela da noite.
func end_day() -> Dictionary:
	var rep := {"day": day, "convoy_from": convoy_posto, "water_from": water_m, "lost": 0, "game_over": false,
		"cars_ready": cars_towed.duplicate()}
	for k in cars_towed:
		if not k in cars:
			cars.append(k)
	cars_towed.clear()
	var top := highest_posto()
	if PhaseDefs.posto_abs_m(top) > convoy_m():
		convoy_posto = top
	if not campaign_done:
		water_m += water_rate()
		var limit := convoy_m() - WATER_HOLD_M
		if water_m >= limit:
			if difficulty == "cruel":
				rep["game_over"] = true
				campaign_lost = true
			elif difficulty != "tranquila":
				var lost := mini(LOSS_PER_NIGHT, survivors)
				survivors -= lost
				lost_survivors += lost
				rep["lost"] = lost
			water_m = minf(water_m, limit)
	day += 1
	if not can_start_from(start_posto) or PhaseDefs.posto_abs_m(start_posto) < convoy_m():
		start_posto = convoy_posto
	rep["convoy_to"] = convoy_posto
	rep["water_to"] = water_m
	rep["gap_m"] = water_gap_m()
	return rep


func add_archive(id: String) -> bool:
	if not Archives.is_valid(id) or id in archives:
		return false
	archives.append(id)
	return true


func has_archive(id: String) -> bool:
	return id in archives


func record_best(stretch_id: String, distance_m: float) -> void:
	best_by_stretch[stretch_id] = maxf(float(best_by_stretch.get(stretch_id, 0.0)), distance_m)


func to_dict() -> Dictionary:
	var up := {}
	for v in upgrades:
		var lv := {}
		for s in upgrades[v]:
			lv[String(s)] = int(upgrades[v][s])
		up[v] = lv
	return {
		"version": SAVE_VERSION,
		"scrap": scrap,
		"intro_seen": intro_seen,
		"stretch": stretch,
		"campaign_done": campaign_done,
		"difficulty": difficulty,
		"day": day,
		"water_m": water_m,
		"convoy_posto": convoy_posto,
		"survivors": survivors,
		"lost_survivors": lost_survivors,
		"rescued": rescued.duplicate(),
		"postos": postos.duplicate(),
		"start_posto": start_posto,
		"marks": marks.duplicate(),
		"gate_hp": gate_hp,
		"cars": cars.duplicate(),
		"cars_towed": cars_towed.duplicate(),
		"vehicle": vehicle,
		"campaign_lost": campaign_lost,
		"archives": archives.duplicate(),
		"best_by_stretch": best_by_stretch.duplicate(),
		"upgrades": up,
		"best_distance_m": best_distance_m,
		"total_kills": total_kills,
		"runs": runs,
		"unlocked_all": unlocked_all,
		"settings": settings.duplicate(),
	}


static func from_dict(d: Dictionary) -> RefCounted:
	var s: RefCounted = load("res://core/campaign_state.gd").new()
	s.scrap = maxi(int(d.get("scrap", 0)), 0)
	s.runs = int(d.get("runs", 0))
	# saves da versão 1 tinham o prólogo a pé/skate/patinete/bicicleta: quem já
	# começou o jogo não vê a cartela de abertura de novo
	s.intro_seen = bool(d.get("intro_seen", false)) or int(d.get("prologue_phase", 0)) > 0 or s.runs > 0
	# saves antigos tinham "act" (só existia o 1º trecho): começam no trecho 1
	s.stretch = clampi(int(d.get("stretch", 1)), 1, MAX_STRETCH)
	s.campaign_done = bool(d.get("campaign_done", false))
	s.set_difficulty(str(d.get("difficulty", "normal")))
	s.day = maxi(int(d.get("day", 1)), 1)
	s.survivors = clampi(int(d.get("survivors", START_SURVIVORS)), 0, 999)
	s.lost_survivors = maxi(int(d.get("lost_survivors", 0)), 0)
	var rs = d.get("rescued", [])
	if rs is Array:
		for r in rs:
			if not str(r) in s.rescued:
				s.rescued.append(str(r))
	s.campaign_lost = bool(d.get("campaign_lost", false))
	var ps = d.get("postos", [])
	if ps is Array:
		for p in ps:
			s.free_posto(str(p))
	# saves da versão 3 (sem postos): os começos dos trechos já liberados
	for n in range(1, s.stretch + 1):
		s.free_posto(PhaseDefs.posto_id(PhaseDefs.id_at(n), 0))
	var cp := str(d.get("convoy_posto", ""))
	s.convoy_posto = cp if s.posto_free(cp) else s.highest_posto()
	s.water_m = float(d.get("water_m", WATER_START_M))
	s.gate_hp = clampf(float(d.get("gate_hp", 1.0)), 0.0, 1.0)
	var cs = d.get("cars", null)
	if cs is Array:
		s.cars = [VEHICLE]
		for k in cs:
			if RideProfiles.has_kind(StringName(str(k))) and not str(k) in s.cars:
				s.cars.append(str(k))
	var ct = d.get("cars_towed", [])
	if ct is Array:
		for k in ct:
			if RideProfiles.has_kind(StringName(str(k))):
				s.find_car(str(k))
	s.vehicle = str(d.get("vehicle", VEHICLE))
	if not s.vehicle in s.cars:
		s.vehicle = VEHICLE
	var mk = d.get("marks", [])
	if mk is Array:
		for m in mk:
			s.add_mark(float(m))
	var sp := str(d.get("start_posto", ""))
	if not s.set_start(sp):
		s.start_posto = s.convoy_posto
	var arch = d.get("archives", [])
	if arch is Array:
		for a in arch:
			if Archives.is_valid(str(a)) and not s.archives.has(str(a)):
				s.archives.append(str(a))
	var best = d.get("best_by_stretch", {})
	if best is Dictionary:
		for k in best:
			s.best_by_stretch[str(k)] = maxf(float(best[k]), 0.0)
	s.best_distance_m = float(d.get("best_distance_m", 0.0))
	s.total_kills = int(d.get("total_kills", 0))
	s.unlocked_all = bool(d.get("unlocked_all", false))
	var up: Dictionary = d.get("upgrades", {})
	for v: String in up:
		if not up[v] is Dictionary:
			continue
		var lv := UpgradeDefs.empty_levels()
		for slot in UpgradeDefs.SLOTS:
			lv[slot] = clampi(int(up[v].get(String(slot), 0)), 0, UpgradeDefs.MAX_LEVEL)
		# a moto do save antigo vira o carro (o que foi comprado não se perde)
		var key := VEHICLE if v == "moto" and not up.has(VEHICLE) else v
		if key == "moto":
			continue
		s.upgrades[key] = lv
	var st: Dictionary = d.get("settings", {})
	for k in st:
		if s.settings.has(k):
			s.settings[k] = st[k]
	# save de antes dos veículos: o que ficou para trás na estrada já foi rebocado
	if not d.has("cars"):
		s._grant_cars_before(s.stretch + (1 if s.campaign_done else 0))
	return s


## Um sobrevivente da estrada chegou ao comboio. Devolve false se já estava salvo.
func add_rescued(id: String) -> bool:
	if id in rescued:
		return false
	rescued.append(id)
	survivors += 1
	return true
