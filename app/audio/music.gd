extends Node
## Trilha heavy metal procedural (autoload "Music"). Nada de arquivo: guitarra
## distorcida (dente de serra com clipping e palm mute), baixo e bateria com
## bumbo duplo são sintetizados uma vez, numa thread, em loops AudioStreamWAV.
##
## - "garagem": riff lento e pesado (92 BPM) para menu e garagem.
## - "corrida": riff em Mi frígio a 160 BPM em 4 camadas sincronizadas
##   (bateria, baixo, guitarra, pesado = bumbo duplo + solo). A fase chama
##   `set_intensity(0..1)` e as camadas entram e saem com velocidade, horda e
##   propulsor.
## Tudo sai pelo barramento "Musica", com volume próprio nas configurações.

const RATE := 22050
const BUS := "Musica"
const E2 := 82.40689
const BPM_RACE := 160.0
const BPM_GARAGE := 92.0
const RACE_LAYERS: Array[String] = ["bateria", "baixo", "guitarra", "pesado"]
const MASTER_DB := -5.0

## Riffs: um passo por semicolcheia. "Nm" = nota N (semitons acima de Mi)
## abafada (palm mute), "No" = aberta, "." = segura a anterior, "-" = pausa.
const RIFF_A := "0m 0m 0m 0m 1o . 0m 0m 0m 0m 3o . 1o . 0m 0m"
const RIFF_B := "0m 0m 7o . 0m 0m 6o . 0m 0m 5o . 3o . 1o ."
const RIFF_C := "0m 0m 0m 0m 10o . 8o . 7o . 6o . 5o 3o 1o ."
const RACE_SEQ := [RIFF_A, RIFF_A, RIFF_A, RIFF_B, RIFF_A, RIFF_A, RIFF_A, RIFF_C]
## Solo da camada pesada: duas notas por compasso (semitons acima de Mi3).
const LEAD := [[19, 20], [19, 17], [19, 20], [22, 19], [24, 22], [20, 19], [17, 15], [13, 12]]
const GARAGE_SEQ := [
	"0o . . . . . 0m 0m 1o . . . 0m 0m 0m 0m",
	"0o . . . . . 0m 0m 6o . . . 5o . 3o .",
	"0o . . . . . 0m 0m 1o . . . 0m 0m 0m 0m",
	"0o . . . 3o . . . 1o . . . 0m 0m 0m 0m",
]

var streams: Dictionary = {}  # "garagem", "bateria", "baixo", "guitarra", "pesado"
var players: Dictionary = {}
var mode := ""
var intensity := 0.0
var _target := 0.0
var _thread: Thread
var _rng := RandomNumberGenerator.new()
var _forced := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var Sfx := preload("res://audio/sfx.gd")
	Sfx.ensure_buses()
	for name in ["garagem"] + RACE_LAYERS:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = -80.0
		add_child(p)
		players[name] = p
	_thread = Thread.new()
	_thread.start(_render_all)


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


func is_ready() -> bool:
	return streams.size() == 1 + RACE_LAYERS.size()


## Força um modo ("garagem", "corrida" ou "" = automático pela cena).
func force_mode(m: String) -> void:
	_forced = m


func set_intensity(v: float) -> void:
	_target = clampf(v, 0.0, 1.0)


## Volume (dB) de uma camada da corrida para a intensidade dada.
static func layer_db(layer: String, k: float) -> float:
	match layer:
		"bateria":
			return lerpf(-6.0, 0.0, smoothstep(0.0, 0.3, k))
		"baixo":
			return -2.0
		"guitarra":
			return lerpf(-12.0, 0.0, smoothstep(0.0, 0.45, k))
		"pesado":
			return lerpf(-60.0, -1.0, smoothstep(0.45, 0.85, k))
	return 0.0


func _process(delta: float) -> void:
	if not is_ready():
		return
	var want := _forced
	if want == "":
		var game := get_node_or_null("/root/Game")
		want = "corrida" if game != null and game.get("level") != null else "garagem"
	if want != mode:
		_switch(want)
	intensity = move_toward(intensity, _target, delta * (0.8 if _target > intensity else 0.35))
	if mode == "corrida":
		for l in RACE_LAYERS:
			(players[l] as AudioStreamPlayer).volume_db = MASTER_DB + layer_db(l, intensity)


func _switch(m: String) -> void:
	mode = m
	for p: AudioStreamPlayer in players.values():
		p.stop()
	if m == "garagem":
		players["garagem"].volume_db = MASTER_DB - 2.0
		players["garagem"].play()
	elif m == "corrida":
		intensity = 0.0
		for l in RACE_LAYERS:
			players[l].volume_db = MASTER_DB + layer_db(l, 0.0)
		for l in RACE_LAYERS:
			players[l].play()


# --- síntese (roda na thread) ---------------------------------------------

func _render_all() -> void:
	_rng.seed = 666
	var g := render_garage()
	_deliver.call_deferred("garagem", _to_bytes(g))
	var race := render_race()
	for l in RACE_LAYERS:
		_deliver.call_deferred(l, _to_bytes(race[l]))


func _deliver(name: String, bytes: PackedByteArray) -> void:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	var frames := bytes.size() / 2
	bytes.append_array(bytes.slice(0, 128))  # folga do loop (Android)
	s.data = bytes
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = frames
	streams[name] = s
	players[name].stream = s


static func _to_bytes(buf: PackedFloat32Array) -> PackedByteArray:
	var peak := 0.0001
	for v in buf:
		peak = maxf(peak, absf(v))
	var k := 0.92 / peak if peak > 0.92 else 1.0
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i] * k, -1.0, 1.0) * 30000.0))
	return bytes


static func parse_riff(riff: String) -> Array:
	var out: Array = []
	for tok in riff.split(" ", false):
		if tok == "." or tok == "-":
			out.append(tok)
		else:
			out.append([int(tok.substr(0, tok.length() - 1)), tok.ends_with("m")])
	return out


## Notas de um compasso: [[passo, duração em passos, semitom, abafada], ...]
static func riff_notes(riff: String) -> Array:
	var steps := parse_riff(riff)
	var notes: Array = []
	for i in steps.size():
		var s = steps[i]
		if s is Array:
			notes.append([i, 1, s[0], s[1]])
		elif s == "." and not notes.is_empty():
			notes[-1][1] += 1
	return notes


func render_race() -> Dictionary:
	var step := int(RATE * 60.0 / BPM_RACE / 4.0)
	var n := step * 16 * RACE_SEQ.size()
	var layers := {}
	for l in RACE_LAYERS:
		var b := PackedFloat32Array()
		b.resize(n)
		layers[l] = b
	var kick := _kick()
	var snare := _snare()
	var hat := _hat()
	var crash := _crash()
	for bar in RACE_SEQ.size():
		var b0 := bar * 16 * step
		for nt in riff_notes(RACE_SEQ[bar]):
			var at: int = b0 + int(nt[0]) * step
			_guitar(layers["guitarra"], at, int(nt[1]) * step, int(nt[2]), bool(nt[3]), 0.55)
			_bass(layers["baixo"], at, int(nt[1]) * step, int(nt[2]), 0.5)
		for s in 16:
			var at := b0 + s * step
			if s in [0, 3, 6, 8, 10, 11, 14]:
				_mix(layers["bateria"], kick, at, 0.9)
			if s == 4 or s == 12:
				_mix(layers["bateria"], snare, at, 0.75)
			if s % 2 == 0:
				_mix(layers["bateria"], hat, at, 0.25 if s % 4 == 0 else 0.15)
			_mix(layers["pesado"], kick, at, 0.55)  # bumbo duplo
		if bar % 4 == 0:
			_mix(layers["bateria"], crash, b0, 0.35)
		_mix(layers["pesado"], crash, b0, 0.25)
		for h in 2:
			_lead(layers["pesado"], b0 + h * 8 * step, 8 * step, int(LEAD[bar][h]), 0.28)
	return layers


func render_garage() -> PackedFloat32Array:
	var step := int(RATE * 60.0 / BPM_GARAGE / 4.0)
	var n := step * 16 * GARAGE_SEQ.size()
	var buf := PackedFloat32Array()
	buf.resize(n)
	var kick := _kick()
	var snare := _snare()
	var hat := _hat()
	var crash := _crash()
	for bar in GARAGE_SEQ.size():
		var b0 := bar * 16 * step
		for nt in riff_notes(GARAGE_SEQ[bar]):
			var at: int = b0 + int(nt[0]) * step
			_guitar(buf, at, int(nt[1]) * step, int(nt[2]), bool(nt[3]), 0.45)
			_bass(buf, at, int(nt[1]) * step, int(nt[2]), 0.4)
		for s in 16:
			var at := b0 + s * step
			if s in [0, 6, 7]:
				_mix(buf, kick, at, 0.85)
			if s == 8:
				_mix(buf, snare, at, 0.7)
			if s % 4 == 0:
				_mix(buf, hat, at, 0.15)
		if bar == 0:
			_mix(buf, crash, b0, 0.3)
	return buf


static func _mix(buf: PackedFloat32Array, sample: PackedFloat32Array, at: int, gain: float) -> void:
	var n := mini(sample.size(), buf.size() - at)
	for i in n:
		buf[at + i] += sample[i] * gain


## Power chord distorcido (fundamental + quinta + oitava), com palm mute.
func _guitar(buf: PackedFloat32Array, at: int, length: int, semi: int, muted: bool, gain: float) -> void:
	var f := E2 * pow(2.0, semi / 12.0)
	var freqs := [f, f * 1.4983, f * 2.0, f * 1.0035]
	var ph := [0.0, 0.25, 0.5, 0.75]
	var lp := 0.0
	var lp2 := 0.0
	var cut := 0.12 if muted else 0.3
	var decay := 22.0 if muted else 1.8
	var drive := 9.0 if muted else 6.0
	var total := mini(length + int(RATE * 0.01), buf.size() - at)
	for i in total:
		var t := float(i) / RATE
		var x := 0.0
		for k in 4:
			ph[k] = fmod(ph[k] + freqs[k] / RATE, 1.0)
			x += ph[k] * 2.0 - 1.0
		x *= 0.3 * drive
		x = x / (1.0 + absf(x))  # saturação
		lp = lerpf(lp, x, cut)
		lp2 = lerpf(lp2, lp, cut * 1.5)
		var env := exp(-t * decay) * minf(t * 500.0, 1.0)
		if i > length:
			env *= 1.0 - float(i - length) / (RATE * 0.01)
		buf[at + i] += lp2 * env * gain * (1.3 if muted else 1.0)


func _bass(buf: PackedFloat32Array, at: int, length: int, semi: int, gain: float) -> void:
	var f := E2 * pow(2.0, semi / 12.0)
	var ph := 0.0
	var lp := 0.0
	var total := mini(length, buf.size() - at)
	for i in total:
		var t := float(i) / RATE
		ph = fmod(ph + f / RATE, 1.0)
		var x := (ph * 2.0 - 1.0) * 0.6 + (1.0 if ph < 0.5 else -1.0) * 0.4
		lp = lerpf(lp, x, 0.08)
		var env := minf(t * 300.0, 1.0) * (1.0 - 0.4 * minf(t * 4.0, 1.0)) * minf(float(total - i) / 80.0, 1.0)
		buf[at + i] += clampf(lp * 1.6, -1.0, 1.0) * env * gain


## Solo: nota longa, menos distorção, vibrato.
func _lead(buf: PackedFloat32Array, at: int, length: int, semi: int, gain: float) -> void:
	var f := E2 * 2.0 * pow(2.0, semi / 12.0)
	var ph := 0.0
	var lp := 0.0
	var total := mini(length, buf.size() - at)
	for i in total:
		var t := float(i) / RATE
		var vib := 1.0 + 0.006 * sin(TAU * 5.5 * t) * minf(t * 3.0, 1.0)
		ph = fmod(ph + f * vib / RATE, 1.0)
		var x := (ph * 2.0 - 1.0) * 3.0
		x = x / (1.0 + absf(x))
		lp = lerpf(lp, x, 0.25)
		var env := minf(t * 60.0, 1.0) * minf(float(total - i) / 400.0, 1.0)
		buf[at + i] += lp * env * gain


func _kick() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * 0.2))
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += (45.0 + 110.0 * exp(-t * 35.0)) / RATE
		b[i] = sin(TAU * ph) * exp(-t * 16.0) + (_rng.randf_range(-1, 1) * 0.6 if i < 60 else 0.0)
	return b


func _snare() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * 0.22))
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var nz := _rng.randf_range(-1, 1)
		lp = lerpf(lp, nz, 0.6)
		b[i] = lp * exp(-t * 16.0) * 0.9 + sin(TAU * 190.0 * t) * exp(-t * 30.0) * 0.6
	return b


func _hat() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * 0.05))
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var nz := _rng.randf_range(-1, 1)
		lp = lerpf(lp, nz, 0.5)
		b[i] = (nz - lp) * exp(-t * 90.0)
	return b


func _crash() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * 1.4))
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var nz := _rng.randf_range(-1, 1)
		lp = lerpf(lp, nz, 0.45)
		b[i] = (nz - lp) * exp(-t * 2.8) * minf(t * 800.0, 1.0)
	return b
