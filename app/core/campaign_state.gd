extends RefCounted
## Estado da campanha: sucata, até que trecho da subida o jogador chegou,
## Arquivos Soviéticos achados, upgrades do carro e se a cartela de abertura
## já foi vista. Puro (sem nós) para ser testado e serializado em JSON.

const UpgradeDefs := preload("res://core/upgrade_defs.gd")
const Balance := preload("res://core/balance.gd")

const Archives := preload("res://core/archives.gd")

## Trechos da subida (PhaseDefs.ORDER tem o mesmo tamanho).
const MAX_STRETCH := 6
const SAVE_VERSION := 3
## O único veículo do vertical slice (chave dos upgrades).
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
var upgrades: Dictionary = {}  # veículo (String) -> {slot: nível}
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


func unlock_all() -> void:
	unlocked_all = true
	intro_seen = true
	stretch = MAX_STRETCH


func set_stretch(n: int) -> void:
	stretch = clampi(n, 1, MAX_STRETCH)
	intro_seen = true


## Chegou ao fim do trecho n: libera o seguinte. Retorna true se liberou um novo.
func complete_stretch(n: int) -> bool:
	if n >= MAX_STRETCH:
		var first := not campaign_done
		campaign_done = true
		return first
	if n + 1 > stretch:
		stretch = n + 1
		return true
	return false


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
	return s
