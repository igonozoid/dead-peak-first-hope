extends RefCounted
## As 7 categorias de upgrade (MECHANICS.md §4), custos e efeito em atributos.
## Nível 0 = peça de fábrica. Tanque, Grade, Propulsor e Arma em nível 0 = peça
## básica (tanque) ou ausente (grade, propulsor, arma).

const MAX_LEVEL := 4

const SLOTS: Array[StringName] = [
	&"motor", &"transmissao", &"pneus", &"tanque", &"grade", &"propulsor", &"arma",
]

const NAMES := {
	&"motor": "Motor",
	&"transmissao": "Transmissão",
	&"pneus": "Pneus / Suspensão",
	&"tanque": "Tanque de Combustível",
	&"grade": "Grade Frontal / Blindagem",
	&"propulsor": "Propulsor",
	&"arma": "Arma de Teto",
}

const DESCRIPTIONS := {
	&"motor": "Mais velocidade máxima e torque nas subidas",
	&"transmissao": "Arranca mais rápido e retoma depois das hordas",
	&"pneus": "Mais tração em terra e aterrissagens estáveis",
	&"tanque": "Mais combustível em cada tentativa",
	&"grade": "Perde menos velocidade ao atropelar infectados",
	&"propulsor": "Foguete traseiro para cruzar abismos",
	&"arma": "Disparo automático contra infectados à frente",
}

## Custo do nível 1 de cada slot; cada nível seguinte custa COST_GROWTH vezes mais.
const BASE_COST := {
	&"motor": 120,
	&"transmissao": 100,
	&"pneus": 90,
	&"tanque": 80,
	&"grade": 110,
	&"propulsor": 180,
	&"arma": 220,
}
const COST_GROWTH := 1.85


static func is_valid_slot(slot: StringName) -> bool:
	return SLOTS.has(slot)


## Custo para comprar `level` (1..MAX_LEVEL). Arredondado a múltiplos de 5.
static func cost(slot: StringName, level: int) -> int:
	if not is_valid_slot(slot) or level < 1 or level > MAX_LEVEL:
		return -1
	var raw: float = float(BASE_COST[slot]) * pow(COST_GROWTH, level - 1)
	return int(round(raw / 5.0)) * 5


static func empty_levels() -> Dictionary:
	var d := {}
	for s in SLOTS:
		d[s] = 0
	return d


## Soma de tudo que já foi gasto num conjunto de níveis (útil para testes e resumo).
static func total_spent(levels: Dictionary) -> int:
	var total := 0
	for s in SLOTS:
		for l in range(1, int(levels.get(s, 0)) + 1):
			total += cost(s, l)
	return total
