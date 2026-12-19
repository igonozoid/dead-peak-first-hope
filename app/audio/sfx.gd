extends Node
## Efeitos sonoros sintetizados na inicialização (autoload "Sfx").
## Nenhum arquivo de áudio externo: cada som vira um AudioStreamWAV.
## Cada material de obstáculo tem o seu som (madeira, barril, pneu, concreto,
## vidro, carcaça, cerca) e `play_impact` varia tom e volume pela força.

const RATE := 22050
const BUS := "Efeitos"
const MATERIALS := ["madeira", "barril", "pneu", "concreto", "vidro", "carcaca", "cerca", "infectado"]
const HISTORY_MAX := 64

var streams: Dictionary = {}
## Sons com várias versões (gemidos, gritos, impactos): cada play sorteia uma,
## para a mesma pancada não soar sempre igual.
var variants: Dictionary = {}
var _last_voice_ms := -10000
## últimos sons tocados (para testes e para o console): [nome, força]
var history: Array = []
var players: Array[AudioStreamPlayer] = []
var wind: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 4625  # a frequência do sinal soviético
	ensure_buses()
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		players.append(p)
	_build_all()
	wind = AudioStreamPlayer.new()
	wind.stream = streams["vento"]
	wind.volume_db = -24.0
	wind.bus = BUS
	add_child(wind)


## Cria os barramentos "Musica" e "Efeitos" (filhos do Master) se faltarem, e
## põe compressor + limitador no Master (mais peso e sem estourar).
static func ensure_buses() -> void:
	if AudioServer.get_bus_effect_count(0) == 0:
		var comp := AudioEffectCompressor.new()
		# leve: só segura os picos (forte demais ele "bombeava" tudo junto)
		comp.threshold = -10.0
		comp.ratio = 2.5
		comp.attack_us = 3000.0
		comp.release_ms = 150.0
		comp.gain = 1.0
		AudioServer.add_bus_effect(0, comp)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)
	for b in ["Musica", "Efeitos"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	# a trilha abre espaço para o carro: sem os graves que brigam com o motor e
	# abaixando um pouco quando os efeitos (motor, pancadas, propulsor) sobem
	var mi := AudioServer.get_bus_index("Musica")
	if mi >= 0 and AudioServer.get_bus_effect_count(mi) == 0:
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 140.0
		AudioServer.add_bus_effect(mi, hp)
		var duck := AudioEffectCompressor.new()
		duck.sidechain = &"Efeitos"
		duck.threshold = -22.0
		duck.ratio = 3.0
		duck.attack_us = 5000.0
		duck.release_ms = 300.0
		AudioServer.add_bus_effect(mi, duck)

func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not streams.has(sound):
		return
	history.append([sound, db_to_linear(volume_db)])
	if history.size() > HISTORY_MAX:
		history.pop_front()
	var chosen: AudioStreamPlayer = null
	for p in players:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = players[0]
		players.push_back(players.pop_front())
	var st: AudioStream = streams[sound]
	if variants.has(sound):
		var vs: Array = variants[sound]
		st = vs[randi() % vs.size()]
	chosen.stream = st
	chosen.volume_db = volume_db
	chosen.pitch_scale = pitch * randf_range(0.94, 1.06)
	chosen.play()


## Impacto com força 0..1: mais forte = mais alto e mais grave.
func play_impact(sound: String, strength: float) -> void:
	var k := clampf(strength, 0.0, 1.0)
	play(sound, lerpf(-16.0, 2.0, k), lerpf(1.18, 0.82, k))


## Som de um material de obstáculo ("infectado" = carne + osso + grito).
func play_material(material: String, strength: float) -> void:
	if material == "infectado":
		play_impact("splat", strength)
		play_impact("osso", strength * 0.8)
		if randf() < 0.75:
			play_voice("grito", -4.0)
		return
	play_impact(material, strength)


## Voz de infectado (gemido ao ver o carro, grito ao ser atingido). Limita a
## uma voz a cada 0,35 s para a horda não virar um coral.
func play_voice(kind: String, volume_db: float = -8.0, pitch: float = 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_voice_ms < 350:
		return
	_last_voice_ms = now
	play(kind, volume_db, pitch)


func last_sounds(n: int = 8) -> Array:
	var out: Array = []
	for h in history.slice(maxi(history.size() - n, 0)):
		out.append(h[0])
	return out


func start_wind() -> void:
	if not wind.playing:
		wind.play()


func stop_wind() -> void:
	wind.stop()


func has_sound(sound: String) -> bool:
	return streams.has(sound)


func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)


func _to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	if loop:
		# folga no fim do loop evita leitura além do buffer no Android
		bytes.append_array(bytes.slice(0, mini(64, samples.size()) * 2))
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	s.data = bytes
	return s


func _env(i: int, n: int, attack: float = 0.005) -> float:
	var t := float(i) / RATE
	var a := clampf(t / attack, 0.0, 1.0)
	return a * pow(1.0 - float(i) / n, 2.0)


func _build_all() -> void:
	# baque surdo (pouso, batida)
	var n := int(RATE * 0.25)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.08)
		buf[i] = (sin(TAU * (70.0 - 120.0 * t) * t) * 0.8 + lp * 0.6) * _env(i, n)
	streams["thud"] = _to_stream(buf)
	# respingo (infectado atropelado)
	n = int(RATE * 0.22)
	buf = PackedFloat32Array()
	buf.resize(n)
	lp = 0.0
	for i in n:
		lp = lerpf(lp, _noise(), 0.35)
		buf[i] = (lp * 0.9 + sin(TAU * 110.0 * i / RATE) * 0.3) * _env(i, n, 0.002)
	streams["splat"] = _to_stream(buf)
	# queda / batida forte
	n = int(RATE * 0.6)
	buf = PackedFloat32Array()
	buf.resize(n)
	lp = 0.0
	for i in n:
		lp = lerpf(lp, _noise(), 0.25)
		var crack := _noise() * 0.5 if i % 900 < 120 else 0.0
		buf[i] = (lp + crack + sin(TAU * 55.0 * i / RATE) * 0.5) * _env(i, n, 0.001)
	streams["crash"] = _to_stream(buf)
	# caixa quebrando
	n = int(RATE * 0.2)
	buf = PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var click := 1.0 if i % 600 < 40 else 0.0
		buf[i] = (_noise() * 0.4 + click * _noise()) * _env(i, n, 0.001)
	streams["crate"] = _to_stream(buf)
	# tiro da arma de teto
	n = int(RATE * 0.12)
	buf = PackedFloat32Array()
	buf.resize(n)
	for i in n:
		buf[i] = (_noise() * 0.8 + sin(TAU * 180.0 * i / RATE) * 0.4) * _env(i, n, 0.0005)
	streams["gun"] = _to_stream(buf)
	# compra na garagem (dois tons metálicos)
	n = int(RATE * 0.35)
	buf = PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 880.0 if t < 0.1 else 1320.0
		buf[i] = (sin(TAU * f * t) * 0.5 + sin(TAU * f * 2.76 * t) * 0.2) * _env(i, n)
	streams["buy"] = _to_stream(buf)
	# clique de interface
	n = int(RATE * 0.04)
	buf = PackedFloat32Array()
	buf.resize(n)
	for i in n:
		buf[i] = sin(TAU * 1600.0 * i / RATE) * _env(i, n, 0.0005) * 0.5
	streams["click"] = _to_stream(buf)
	# vento em loop: ruído bem filtrado, quase parado, com variação lenta e
	# irregular. O fim é cruzado com o começo para a emenda não estalar, e não
	# há rajada periódica (a antiga, a cada 2 s, soava como um bumerangue).
	n = RATE * 8
	var xf := int(RATE * 1.0)
	var raw := PackedFloat32Array()
	raw.resize(n + xf)
	lp = 0.0
	var lp2 := 0.0
	for i in n + xf:
		var t := float(i) / n
		lp = lerpf(lp, _noise(), 0.012)
		lp2 = lerpf(lp2, lp, 0.05)
		raw[i] = lp2 * (0.85 + 0.1 * sin(TAU * t) + 0.05 * sin(TAU * t * 3.0 + 1.3))
	buf = PackedFloat32Array()
	buf.resize(n)
	for i in n:
		buf[i] = raw[i]
		if i < xf:
			var a := float(i) / xf
			buf[i] = raw[i] * a + raw[n + i] * (1.0 - a)
	streams["vento"] = _to_stream(_normalize(buf, 0.6), true)
	_build_materials()


## Buffer vazio de `seconds`.
func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * seconds))
	return b


## Parciais inarmônicas de metal: [[freq, amp, decaimento/s], ...]
func _metal(buf: PackedFloat32Array, partials: Array, start: int = 0, gain: float = 1.0) -> void:
	for i in range(start, buf.size()):
		var t := float(i - start) / RATE
		var v := 0.0
		for p in partials:
			v += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-float(p[2]) * t)
		buf[i] += v * gain


func _normalize(buf: PackedFloat32Array, peak: float = 0.9) -> PackedFloat32Array:
	var m := 0.0001
	for v in buf:
		m = maxf(m, absf(v))
	for i in buf.size():
		buf[i] = buf[i] / m * peak
	return buf


func _build_materials() -> void:
	# madeira (caixa): estalo seco + farpas
	var buf := _buf(0.32)
	var lp := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var nz := _noise()
		lp = lerpf(lp, nz, 0.3)
		var hp := nz - lp
		var cracks := 0.0
		for c in [0.0, 0.035, 0.07, 0.12, 0.19]:
			var dt: float = t - c
			if dt >= 0.0:
				cracks += exp(-dt * 90.0)
		buf[i] = hp * cracks * 0.8 + sin(TAU * (160.0 - 200.0 * t) * t) * exp(-t * 30.0) * 0.6
	streams["madeira"] = _to_stream(_normalize(buf))
	# barril de metal: clang oco
	buf = _buf(0.8)
	_metal(buf, [[212.0, 0.6, 5.0], [523.0, 0.5, 7.0], [871.0, 0.35, 9.0], [1290.0, 0.25, 14.0], [1733.0, 0.15, 18.0]])
	for i in 600:
		buf[i] += _noise() * (1.0 - i / 600.0)
	streams["barril"] = _to_stream(_normalize(buf))
	# pneu: baque de borracha que quica
	buf = _buf(0.4)
	lp = 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.04)
		var f := 110.0 - 50.0 * t + 12.0 * sin(TAU * 18.0 * t)
		buf[i] = (sin(TAU * f * t) * 0.9 + lp * 0.8) * exp(-t * 9.0) * minf(t * 400.0, 1.0)
	streams["pneu"] = _to_stream(_normalize(buf, 0.8))
	# concreto: esmagamento grave + poeira
	buf = _buf(0.6)
	lp = 0.0
	var lp2 := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.12)
		lp2 = lerpf(lp2, _noise(), 0.02)
		var grit := _noise() * 0.6 if _rng.randf() < 0.04 else 0.0
		buf[i] = (sin(TAU * (60.0 - 25.0 * t) * t) * 1.0 + lp * 0.9 + lp2 * 1.2 + grit) * exp(-t * 6.0)
	streams["concreto"] = _to_stream(_normalize(buf))
	# vidro: estilhaço agudo + cacos tilintando
	buf = _buf(0.7)
	for i in buf.size():
		var t := float(i) / RATE
		var nz := _noise()
		lp = lerpf(lp, nz, 0.5)
		buf[i] = (nz - lp) * exp(-t * 14.0) * 0.7
	for k in 26:
		var at := int(RATE * _rng.randf_range(0.0, 0.5) * pow(_rng.randf(), 0.6))
		var f := _rng.randf_range(2200.0, 7500.0)
		var amp := _rng.randf_range(0.15, 0.4)
		for i in range(at, mini(at + int(RATE * 0.08), buf.size())):
			var t := float(i - at) / RATE
			buf[i] += sin(TAU * f * t) * amp * exp(-t * 60.0)
	streams["vidro"] = _to_stream(_normalize(buf))
	# carcaça de carro: metal pesado amassando
	buf = _buf(1.0)
	_metal(buf, [[96.0, 0.7, 4.0], [151.0, 0.5, 5.0], [287.0, 0.4, 6.0], [433.0, 0.3, 9.0], [688.0, 0.25, 12.0]])
	lp = 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.2)
		var crunch := _noise() if _rng.randf() < 0.08 * exp(-t * 4.0) else 0.0
		buf[i] += (lp * 0.9 + crunch * 0.7) * exp(-t * 5.0)
	streams["carcaca"] = _to_stream(_normalize(buf))
	# cerca / tábua: estalo curto
	buf = _buf(0.18)
	lp = 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var nz := _noise()
		lp = lerpf(lp, nz, 0.4)
		buf[i] = ((nz - lp) * 1.2 * exp(-t * 60.0) + (nz - lp) * 0.5 * exp(-maxf(t - 0.05, 0.0) * 70.0) * float(t > 0.05)
			+ sin(TAU * 240.0 * t) * exp(-t * 40.0) * 0.4)
	streams["cerca"] = _to_stream(_normalize(buf, 0.8))
	# osso quebrando: estalos secos curtíssimos
	buf = _buf(0.14)
	for c in [0.0, 0.018, 0.041, 0.07]:
		var at := int(RATE * c)
		for i in range(at, mini(at + 160, buf.size())):
			buf[i] += _noise() * (1.0 - float(i - at) / 160.0)
	streams["osso"] = _to_stream(_normalize(buf, 0.7))
	# respingo de carne (substitui o simples): úmido e grave
	buf = _buf(0.3)
	lp = 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.18 + 0.15 * sin(TAU * 31.0 * t))
		buf[i] = (lp * 1.1 + sin(TAU * (90.0 - 60.0 * t) * t) * 0.7) * exp(-t * 11.0) * minf(t * 900.0, 1.0)
	streams["splat"] = _to_stream(_normalize(buf))
	# raspar o chassi no chão: ruído com ressonância metálica oscilando
	buf = _buf(0.5)
	var bp := 0.0
	var bv := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var f := 1400.0 + 500.0 * sin(TAU * 7.0 * t)
		var w := TAU * f / RATE
		bv += (_noise() - bp) * w * 0.5 - bv * 0.08
		bp += bv * w
		buf[i] = bp * minf(t * 40.0, 1.0) * (1.0 - t / 0.5)
	streams["metal_raspa"] = _to_stream(_normalize(buf, 0.6))
	# pouso pesado: baque + chassi metálico
	buf = _buf(0.5)
	_metal(buf, [[180.0, 0.4, 10.0], [410.0, 0.3, 14.0], [760.0, 0.2, 20.0]])
	lp = 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.1)
		buf[i] += (sin(TAU * (75.0 - 60.0 * t) * t) * 1.2 + lp * 0.6) * exp(-t * 10.0)
	streams["pouso_metal"] = _to_stream(_normalize(buf))
	# explosão: estrondo grave longo + estalos de fogo
	buf = _buf(1.8)
	lp = 0.0
	lp2 = 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.08)
		lp2 = lerpf(lp2, _noise(), 0.015)
		var crackle := _noise() * 0.5 if _rng.randf() < 0.015 else 0.0
		var boom := sin(TAU * (55.0 - 30.0 * minf(t, 1.0)) * t) * exp(-t * 3.0)
		buf[i] = (boom * 1.3 + lp * 1.0 * exp(-t * 2.2) + lp2 * 1.6 * exp(-t * 1.5) + crackle * exp(-t * 1.2)) * minf(t * 300.0, 1.0)
	streams["explosao"] = _to_stream(_normalize(buf, 0.95))
	_build_voices()
	# versões extras de impactos, com tom e corpo sorteados
	for name in ["splat", "osso", "thud", "pouso_metal"]:
		var base_st: AudioStreamWAV = streams[name]
		variants[name] = [base_st]
	for k in 2:
		variants["splat"].append(_to_stream(_normalize(_splat_variant(0.8 + 0.25 * k))))
		variants["osso"].append(_to_stream(_normalize(_bone_variant(), 0.7)))
		variants["thud"].append(_to_stream(_normalize(_thud_variant(55.0 + 20.0 * k), 0.85)))


func _splat_variant(body: float) -> PackedFloat32Array:
	var buf := _buf(0.26 + 0.08 * body)
	var lp := 0.0
	var squish := _rng.randf_range(20.0, 45.0)
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.15 + 0.2 * absf(sin(TAU * squish * t)))
		var drip := _noise() * 0.4 if _rng.randf() < 0.01 * exp(-t * 6.0) else 0.0
		buf[i] = (lp * 1.1 + sin(TAU * (80.0 * body - 50.0 * t) * t) * 0.8 + drip) * exp(-t * 10.0 / body) * minf(t * 900.0, 1.0)
	return buf


func _bone_variant() -> PackedFloat32Array:
	var buf := _buf(0.16)
	var at := 0
	for c in 3 + _rng.randi() % 3:
		at += int(RATE * _rng.randf_range(0.008, 0.03))
		var w := _rng.randi_range(80, 200)
		for i in range(at, mini(at + w, buf.size())):
			buf[i] += _noise() * (1.0 - float(i - at) / w) * _rng.randf_range(0.6, 1.0)
	return buf


func _thud_variant(f0: float) -> PackedFloat32Array:
	var buf := _buf(0.3)
	var lp := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, _noise(), 0.07)
		buf[i] = (sin(TAU * (f0 - 80.0 * t) * t) * 0.9 + lp * 0.7) * exp(-t * 12.0) * minf(t * 600.0, 1.0)
	return buf


## Voz por formantes: pulsos glotais (com tremor) passando por três filtros
## passa-banda. Gemido = grave e arrastado; grito = agudo e rasgado.
func _voice(seconds: float, f_start: float, f_end: float, formants: Array, rasp: float, tremolo: float) -> PackedFloat32Array:
	var buf := _buf(seconds)
	var ph := 0.0
	var st: Array = []
	for f in formants:
		st.append([0.0, 0.0])
	var jitter := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var u := t / seconds
		jitter = lerpf(jitter, _noise(), 0.002)
		var f0 := lerpf(f_start, f_end, u) * (1.0 + 0.04 * jitter + 0.03 * sin(TAU * tremolo * t))
		ph += f0 / RATE
		var glot := 0.0
		if ph >= 1.0:
			ph -= 1.0
		glot = (1.0 - ph) * (1.0 - ph) * 2.0 - 0.66  # pulso glotal áspero
		var src := glot + _noise() * rasp
		var out := 0.0
		for k in formants.size():
			var fc: float = formants[k][0]
			var amp: float = formants[k][1]
			var g := 2.0 * sin(PI * minf(fc, RATE * 0.45) / RATE)
			var lo: float = st[k][0]
			var band: float = st[k][1]
			var hi := src - lo - 0.25 * band
			band += g * hi
			lo += g * band
			st[k][0] = lo
			st[k][1] = band
			out += band * amp
		var env := minf(t * 12.0, 1.0) * minf((seconds - t) * 6.0, 1.0) * (0.75 + 0.25 * sin(TAU * 3.3 * t))
		buf[i] = clampf(out * 0.5, -1.2, 1.2) * env
	return buf


func _build_voices() -> void:
	var groans: Array = []
	for k in 4:
		var f0 := _rng.randf_range(70.0, 105.0)
		var vowel: Array = [[_rng.randf_range(380, 620), 1.0], [_rng.randf_range(800, 1100), 0.6], [_rng.randf_range(2300, 2700), 0.25]]
		groans.append(_to_stream(_normalize(_voice(_rng.randf_range(0.9, 1.5), f0 * 1.15, f0 * 0.85, vowel, 0.35, 6.0), 0.8)))
	streams["gemido"] = groans[0]
	variants["gemido"] = groans
	var screams: Array = []
	for k in 3:
		var f0 := _rng.randf_range(210.0, 320.0)
		var vowel: Array = [[_rng.randf_range(750, 950), 1.0], [_rng.randf_range(1150, 1450), 0.7], [_rng.randf_range(2600, 3100), 0.4]]
		screams.append(_to_stream(_normalize(_voice(_rng.randf_range(0.35, 0.6), f0 * 1.25, f0 * 0.7, vowel, 0.8, 11.0), 0.85)))
	streams["grito"] = screams[0]
	variants["grito"] = screams
