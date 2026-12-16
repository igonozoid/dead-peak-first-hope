extends Node
## Efeitos sonoros sintetizados na inicialização (autoload "Sfx").
## Nenhum arquivo de áudio externo: cada som vira um AudioStreamWAV.

const RATE := 22050

var streams: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var wind: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 4625  # a frequência do sinal soviético
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	_build_all()
	wind = AudioStreamPlayer.new()
	wind.stream = streams["vento"]
	wind.volume_db = -20.0
	add_child(wind)


func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not streams.has(sound):
		return
	var chosen: AudioStreamPlayer = null
	for p in players:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = players[0]
		players.push_back(players.pop_front())
	chosen.stream = streams[sound]
	chosen.volume_db = volume_db
	chosen.pitch_scale = pitch * randf_range(0.94, 1.06)
	chosen.play()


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
	# golpe do bastão
	n = int(RATE * 0.14)
	buf = PackedFloat32Array()
	buf.resize(n)
	lp = 0.0
	for i in n:
		var t := float(i) / n
		lp = lerpf(lp, _noise(), 0.1 + t * 0.5)
		buf[i] = lp * sin(PI * t) * 0.8
	streams["swing"] = _to_stream(buf)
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
	# vento em loop (ruído filtrado com rajadas lentas)
	n = RATE * 4
	buf = PackedFloat32Array()
	buf.resize(n)
	lp = 0.0
	for i in n:
		var t := float(i) / n
		lp = lerpf(lp, _noise(), 0.02)
		buf[i] = lp * (0.6 + 0.4 * sin(TAU * t * 2.0))
	streams["vento"] = _to_stream(buf, true)
