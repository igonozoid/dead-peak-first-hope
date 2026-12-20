extends RefCounted
## Gerador procedural de terreno inclinado. Puro e determinístico por semente:
## a mesma semente e configuração produzem sempre o mesmo perfil.
## y cresce para baixo; "subir a montanha" é y diminuir com x.

const STEP := 16.0
const MAX_RAMP_RATIO := 3.75
## Perigos da estrada (px): ponte fraca sobre uma ravina e viaduto caído baixo.
const BRIDGE_W := 352.0
const RAVINE_D := 260.0
const VIA_W := 272.0
const BUMP_BEFORE := 110.0  # lombada antes do viaduto: quem vem rápido demais decola
const BUMP_H := 22.0
const BUMP_LEN := 140.0
## Túnel de mina: comprimento, lombadas de pedra no chão (quem passa rápido
## salta e bate no teto) e o vão livre até o teto.
const TUN_W := 900.0
const TUN_BUMPS := [300.0, 620.0]
const TUN_CLEAR := 70.0
## Reta da manada (px): sem rampas, para a perseguição ser de velocidade.
const MANADA_W := 7000.0

const DEFAULTS := {
	"length_px": 4000.0,
	"start_y": 300.0,
	"slope": 0.0,          # subida média (px de altura por px andado); negativo = descida
	"amp": 18.0,           # rugosidade (px)
	"wavelength": 420.0,   # comprimento da ondulação principal (px)
	"ramps": 0,            # rampas de salto
	"ramp_h": 36.0,
	"ramp_len": 112.0,
	"flat_start_px": 240.0,
	"flat_end_px": 240.0,
	"features": [],        # [{"kind": "ponte"|"viaduto", "x": px}]
}


static func config(overrides: Dictionary) -> Dictionary:
	var c := DEFAULTS.duplicate()
	c.merge(overrides, true)
	return c


## Retorna {"points": PackedVector2Array, "ramps": PackedFloat32Array (x do lábio)}.
static func generate(seed_value: int, overrides: Dictionary = {}) -> Dictionary:
	var c := config(overrides)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var length: float = c["length_px"]
	var n := int(ceil(length / STEP)) + 1
	var start_y: float = c["start_y"]
	var slope: float = c["slope"]
	var amp: float = c["amp"]
	var wl: float = maxf(c["wavelength"], 64.0)
	var flat_s: float = c["flat_start_px"]
	var flat_e: float = c["flat_end_px"]
	var ph_a := rng.randf() * TAU
	var ph_b := rng.randf() * TAU
	var ramp_h: float = c["ramp_h"]
	# inclinação máxima da rampa (1,5·h/len) fica abaixo de ~22° para dar
	# para subir acelerando; o salto vem da velocidade, não de um muro
	var ramp_len: float = maxf(c["ramp_len"], ramp_h * MAX_RAMP_RATIO)

	var ramps := PackedFloat32Array()
	var ramp_count: int = c["ramps"]
	if ramp_count > 0:
		var usable := length - flat_s - flat_e - ramp_len * 2.0
		for i in ramp_count:
			var slot := usable / ramp_count
			var x := flat_s + ramp_len * 1.5 + slot * (i + 0.5) + rng.randf_range(-0.2, 0.2) * slot
			ramps.append(snappedf(x, STEP))
	# rampa nenhuma perto de um perigo: ele tem de ser lido com calma
	var feats: Array = c["features"]
	var keep := PackedFloat32Array()
	for r in ramps:
		var near := false
		for f: Dictionary in feats:
			var fx: float = f["x"]
			# depois do perigo, chão livre para retomar a velocidade antes de outra rampa
			var after: float = {"ponte": BRIDGE_W + 1300.0, "viaduto": VIA_W + 700.0, "tunel": TUN_W + 700.0,
				"manada": MANADA_W + 300.0}.get(f["kind"], 300.0)
			var before: float = 300.0 if f["kind"] == "parada" else 560.0
			if r > fx - before and r < fx + after:
				near = true
		if not near:
			keep.append(r)
	ramps = keep

	var end_x := length - flat_e
	var points := PackedVector2Array()
	points.resize(n)
	for i in n:
		var x := i * STEP
		var climb_x := clampf(x, flat_s, end_x) - flat_s
		var y := start_y - slope * climb_x
		var fade := smoothstep(flat_s, flat_s + 200.0, x) * (1.0 - smoothstep(end_x - 200.0, end_x, x))
		var wob := sin(x / wl * TAU + ph_a) * 0.65 + sin(x / (wl * 0.37) * TAU + ph_b) * 0.35
		y += amp * wob * fade
		for r in ramps:
			if x > r - ramp_len and x <= r:
				var t := (x - (r - ramp_len)) / ramp_len
				y -= ramp_h * pow(t, 1.5)
		points[i] = Vector2(x, y)
	var cuts := PackedVector2Array()
	for f: Dictionary in feats:
		var fx: float = snappedf(float(f["x"]), STEP)
		if f["kind"] == "parada":
			_flatten(points, fx - 160.0, fx + 160.0)
			continue
		if f["kind"] == "manada":
			continue
		if f["kind"] == "tunel":
			_flatten(points, fx - 300.0, fx + TUN_W + 300.0)
			for bx: float in TUN_BUMPS:
				_bump(points, fx + bx, BUMP_H, BUMP_LEN)
			continue
		var w := BRIDGE_W if f["kind"] == "ponte" else VIA_W
		var a := fx - 360.0
		var b := fx + w + 240.0
		_flatten(points, a, b)
		if f["kind"] == "ponte":
			for i in n:
				var x := points[i].x
				if x > fx and x < fx + w:
					points[i].y += RAVINE_D
			cuts.append(Vector2(fx, fx + w))
		else:
			_bump(points, fx - BUMP_BEFORE, BUMP_H, BUMP_LEN)
	return {"points": points, "ramps": ramps, "cuts": cuts}


## Lombada em seno centrada em cx.
static func _bump(points: PackedVector2Array, cx: float, h: float, w: float) -> void:
	for i in points.size():
		var x := points[i].x
		if x > cx - w * 0.5 and x < cx + w * 0.5:
			points[i].y -= h * sin(PI * (x - (cx - w * 0.5)) / w)


## Deixa o chão entre a e b em linha reta (o perigo fica num trecho plano).
static func _flatten(points: PackedVector2Array, a: float, b: float) -> void:
	var ya := height_at(points, a)
	var yb := height_at(points, b)
	for i in points.size():
		var x := points[i].x
		if x > a and x < b:
			points[i].y = lerpf(ya, yb, (x - a) / (b - a))


## Altura do terreno em x (interpolação linear; fora do intervalo usa as bordas).
static func height_at(points: PackedVector2Array, x: float) -> float:
	if points.is_empty():
		return 0.0
	var f := x / STEP
	var i := clampi(int(floor(f)), 0, points.size() - 1)
	if i >= points.size() - 1:
		return points[points.size() - 1].y
	var t := clampf(f - i, 0.0, 1.0)
	return lerpf(points[i].y, points[i + 1].y, t)


## Normal do terreno em x (aponta para cima, y negativo).
static func normal_at(points: PackedVector2Array, x: float) -> Vector2:
	var a := height_at(points, x - STEP * 0.5)
	var b := height_at(points, x + STEP * 0.5)
	var tangent := Vector2(STEP, b - a).normalized()
	return Vector2(tangent.y, -tangent.x)


## Maior degrau entre pontos vizinhos, ignorando o lábio das rampas.
static func max_step_delta(result: Dictionary) -> float:
	var points: PackedVector2Array = result["points"]
	var ramps: PackedFloat32Array = result["ramps"]
	var cuts: PackedVector2Array = result.get("cuts", PackedVector2Array())
	var worst := 0.0
	for i in range(1, points.size()):
		var is_lip := false
		for r in ramps:
			if absf(points[i - 1].x - r) < 0.5:
				is_lip = true
		for cut in cuts:
			if points[i].x >= cut.x - 0.5 and points[i - 1].x <= cut.y + 0.5 and (absf(points[i - 1].x - cut.x) < STEP + 0.5 or absf(points[i].x - cut.y) < STEP + 0.5):
				is_lip = true
		if not is_lip:
			worst = maxf(worst, absf(points[i].y - points[i - 1].y))
	return worst
