extends RefCounted
## Estado da campanha: sucata, progresso do prólogo, ato e upgrades.
## Puro (sem nós) para ser testado e serializado em JSON.

const UpgradeDefs := preload("res://core/upgrade_defs.gd")
const Balance := preload("res://core/balance.gd")

## Fases do prólogo (PRD §2). Índice 0..3; PROLOGUE_DONE = 4.
const PROLOGUE_PHASES: Array[String] = ["0.1", "0.2", "0.3", "0.4"]
const PROLOGUE_DONE := 4
const MAX_ACT := 3

var scrap: int = 0
var prologue_phase: int = 0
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
	"volume": 0.8,
	"sound": true,
	"vibration": true,
	"touch": "auto",  # controles na tela: auto (só em tela de toque), on, off
}


func _init() -> void:
	upgrades["moto"] = UpgradeDefs.empty_levels()


func is_prologue_done() -> bool:
	return prologue_phase >= PROLOGUE_DONE


func current_phase_id() -> String:
	if is_prologue_done():
		return "1"
	return PROLOGUE_PHASES[prologue_phase]


func complete_prologue_phase() -> void:
	prologue_phase = mini(prologue_phase + 1, PROLOGUE_DONE)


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
	prologue_phase = PROLOGUE_DONE


func set_act(n: int) -> void:
	act = clampi(n, 1, MAX_ACT)
	if not is_prologue_done():
		prologue_phase = PROLOGUE_DONE


func to_dict() -> Dictionary:
	var up := {}
	for v in upgrades:
		var lv := {}
		for s in upgrades[v]:
			lv[String(s)] = int(upgrades[v][s])
		up[v] = lv
	return {
		"version": 1,
		"scrap": scrap,
		"prologue_phase": prologue_phase,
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
	s.prologue_phase = clampi(int(d.get("prologue_phase", 0)), 0, PROLOGUE_DONE)
	s.act = clampi(int(d.get("act", 1)), 1, MAX_ACT)
	s.best_distance_m = float(d.get("best_distance_m", 0.0))
	s.total_kills = int(d.get("total_kills", 0))
	s.runs = int(d.get("runs", 0))
	s.unlocked_all = bool(d.get("unlocked_all", false))
	var up: Dictionary = d.get("upgrades", {})
	for v in up:
		var lv := UpgradeDefs.empty_levels()
		for slot in UpgradeDefs.SLOTS:
			lv[slot] = clampi(int(up[v].get(String(slot), 0)), 0, UpgradeDefs.MAX_LEVEL)
		s.upgrades[v] = lv
	var st: Dictionary = d.get("settings", {})
	for k in st:
		if s.settings.has(k):
			s.settings[k] = st[k]
	return s
