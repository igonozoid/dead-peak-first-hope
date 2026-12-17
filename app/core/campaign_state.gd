extends RefCounted
## Estado da campanha: sucata, ato, upgrades do carro e se a cartela de
## abertura já foi vista. Puro (sem nós) para ser testado e serializado em JSON.

const UpgradeDefs := preload("res://core/upgrade_defs.gd")
const Balance := preload("res://core/balance.gd")

const MAX_ACT := 3
const SAVE_VERSION := 2
## O único veículo do vertical slice (chave dos upgrades).
const VEHICLE := "carro"

var scrap: int = 0
## A cartela "Dia 0" (fuga da cidade no carro da oficina) já foi mostrada.
var intro_seen: bool = false
var act: int = 1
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


func set_act(n: int) -> void:
	act = clampi(n, 1, MAX_ACT)
	intro_seen = true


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
		"act": act,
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
	s.act = clampi(int(d.get("act", 1)), 1, MAX_ACT)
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
