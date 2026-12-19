extends Node
## Ronco de motor sintetizado em tempo real a partir do RPM do veículo
## (AudioStreamGenerator). Sem motor (motorized = false), só o rolar das rodas.
## `vehicle` precisa expor rpm, throttle, speed_along, profile e is_grounded().

const RATE := 22050.0
## Quanto som fica pronto à frente (s): pouco atraso, mas aguenta um tranco.
const LEAD := 0.07

var vehicle: Node
var volume_db := -10.0
var player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _phase := 0.0
var _phase2 := 0.0
var _lp := 0.0
var _lo := 0.0
var _band := 0.0
var _road := 0.0
var _cyl := 0
var _fire_amp := 1.0
var _pop := 0.0
var _rpm := 900.0
var _boost := 0.0
var _capacity := 0
var _jet_lo := 0.0
var _jet_band := 0.0
var _crackle := 0.0
## força de cada explosão na ordem de ignição de um V8 de virabrequim cruzado:
## o desenho se repete a cada volta, por isso o ronco "galopa" no compasso
## certo em vez de soar aleatório
const FIRING := [1.0, 0.78, 0.92, 0.7, 0.96, 0.74, 0.88, 0.8]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.25
	player = AudioStreamPlayer.new()
	player.stream = gen
	player.volume_db = volume_db
	player.bus = "Efeitos"
	add_child(player)
	player.play()
	_playback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	_capacity = _playback.get_frames_available()  # o anel real arredonda o tamanho


## Uma amostra do motor (exposta para testes): rpm, acelerador 0..1.
## V8 velho: uma explosão por cilindro (4 por volta) com o desenho fixo de
## FIRING (o "borbulhar" do escapamento), passando por um filtro ressonante que
## abre com o giro. Tirar o pé em giro alto dá estalos. `boost` 0..1 soma o
## ronco do propulsor: um sopro grave e contínuo com estalinhos de chama.
func sample(rpm: float, throttle: float, motorized: bool, roll_speed: float, boost: float = 0.0) -> float:
	var dt := 1.0 / RATE
	var out := 0.0
	if motorized:
		# meia ordem de ignição: o ronco fica uma oitava abaixo (grave e cheio,
		# em vez do zumbido agudo de 400 Hz no giro alto)
		var f := rpm / 60.0 * 2.0
		_phase += f * dt
		if _phase >= 1.0:
			_phase -= 1.0
			_cyl = (_cyl + 1) % 8
			_fire_amp = float(FIRING[_cyl]) * (0.96 + 0.04 * _rng.randf())
			if throttle < 0.1 and rpm > 3200.0 and _rng.randf() < 0.05:
				_pop = 1.0  # estalo de escapamento
		var pulse := _fire_amp * exp(-_phase * (5.0 - 2.5 * throttle))
		_phase2 = fmod(_phase2 + f * 0.25 * dt, 1.0)
		var crank := sin(TAU * _phase2) * 0.35
		var src := pulse * 2.0 - 0.7 + crank
		# filtro de estado variável: corte sobe com o RPM, ressonância do escape
		var fc := 110.0 + rpm * 0.06 + throttle * 220.0
		var g := 2.0 * sin(PI * fc * dt)
		var hi := src - _lo - 0.45 * _band
		_band += g * hi
		_lo += g * _band
		out = _lo * 0.9 + _band * 0.35
		_lp = lerpf(_lp, _rng.randf_range(-1.0, 1.0), 0.3)
		out += _lp * (0.03 + 0.14 * throttle)  # admissão chiando com o pé no fundo
		out *= 0.55 + 0.45 * throttle
		if _pop > 0.01:
			out += _rng.randf_range(-1.0, 1.0) * _pop * 0.8
			_pop *= 0.992
	_boost = lerpf(_boost, boost, 0.0006)
	if _boost > 0.005:
		var n := _rng.randf_range(-1.0, 1.0)
		var jg := 2.0 * sin(PI * 170.0 * dt)
		var jh := n - _jet_lo - 0.7 * _jet_band
		_jet_band += jg * jh
		_jet_lo += jg * _jet_band
		if _rng.randf() < 0.0006:
			_crackle = 1.0
		_crackle *= 0.98
		out += (_jet_lo * 0.8 + _jet_band * 0.25 + n * _crackle * 0.25) * _boost * 0.7
	var roll := clampf(roll_speed / 200.0, 0.0, 1.0)
	if roll > 0.01:
		_road = lerpf(_road, _rng.randf_range(-1.0, 1.0), 0.05 + roll * 0.1)
		out += _road * roll * 0.25
	return clampf(out * 0.45, -1.0, 1.0)


func _process(_delta: float) -> void:
	if _playback == null or vehicle == null or not is_instance_valid(vehicle):
		return
	var motorized: bool = bool(vehicle.profile.get("motorized", true))
	# carga do motor: o pé no acelerador; na troca de marcha a carga some um
	# instante (o "respiro" entre as marchas)
	var thr := clampf(float(vehicle.throttle), 0.0, 1.0)
	if float(vehicle.get("shifting")) > 0.0:
		thr *= 0.25
	var roll: float = absf(vehicle.speed_along) if vehicle.is_grounded() else 0.0
	# só LEAD s à frente: o buffer é grande para um quadro lento não estalar,
	# mas enchê-lo todo deixava o ronco 0,2 s atrasado em relação ao pedal
	var queued := _capacity - _playback.get_frames_available()
	var frames := clampi(int(RATE * LEAD) - queued, 0, _playback.get_frames_available())
	var target: float = vehicle.rpm
	var boost := 1.0 if bool(vehicle.get("boosting")) else 0.0
	for i in frames:
		_rpm = lerpf(_rpm, target, 0.003)
		var s := sample(_rpm, thr, motorized, roll, boost)
		_playback.push_frame(Vector2(s, s))
