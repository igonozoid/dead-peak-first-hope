extends RefCounted
## Constantes globais de escala e economia. Regras puras, sem nós visuais.

const PX_PER_M := 10.0
## Velocidade em km/h a partir de px/s.
const KMH_PER_PXS := 3.6 / PX_PER_M

## Sucata ganha por metro, por infectado e por caixa destruída (estilo Earn to Die:
## a primeira corrida rende o bastante para um ou dois upgrades baratos).
const SCRAP_PER_METER := 0.35
const SCRAP_PER_KILL := 5
const SCRAP_PER_CRATE := 15

## Comprimento do trecho de Ato I no vertical slice, em metros, e intervalo entre
## checkpoints de altitude.
const ACT1_LENGTH_M := 1500.0
const CHECKPOINT_EVERY_M := 300.0


static func to_meters(px: float) -> float:
	return px / PX_PER_M


static func to_kmh(px_per_s: float) -> float:
	return px_per_s * KMH_PER_PXS


## Sucata de uma corrida. Distância conta em metros inteiros.
static func run_reward(distance_m: float, kills: int, crates: int) -> int:
	var d := maxf(distance_m, 0.0)
	return int(floor(d * SCRAP_PER_METER)) + maxi(kills, 0) * SCRAP_PER_KILL + maxi(crates, 0) * SCRAP_PER_CRATE
