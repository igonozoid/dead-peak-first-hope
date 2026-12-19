extends Node
## Ronco de motor sintetizado em tempo real a partir do RPM do veículo
## (AudioStreamGenerator). Sem motor (motorized = false), só o rolar das rodas.
## `vehicle` precisa expor rpm, throttle, speed_along, profile e is_grounded().

const RATE := 22050.0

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
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.2  # folga: um quadro lento no celular não estala o som
	player = AudioStreamPlayer.new()
	player.stream = gen
	player.volume_db = volume_db
	player.bus = "Efeitos"
	add_child(player)
	player.play()
	_playback = player.get_stream_playback() as AudioStreamGeneratorPlayback


## Uma amostra do motor (exposta para testes): rpm, acelerador 0..1.
## V8 velho: uma explosão por cilindro (4 por volta), cada uma com força um
## pouco diferente (o "borbulhar" do escapamento), passando por um filtro
## ressonante que abre com o giro. Tirar o pé em giro alto dá estalos.
func sample(rpm: float, throttle: float, motorized: bool, roll_speed: float) -> float:
	var dt := 1.0 / RATE
	var out := 0.0
	if motorized:
		var f := rpm / 60.0 * 4.0
		_phase += f * dt
		if _phase >= 1.0:
			_phase -= 1.0
			_cyl = (_cyl + 1) % 8
			_fire_amp = 0.65 + 0.35 * _rng.randf() + (0.25 if _cyl == 3 else 0.0)
			if throttle < 0.1 and rpm > 3200.0 and _rng.randf() < 0.05:
				_pop = 1.0  # estalo de escapamento
		var pulse := _fire_amp * exp(-_phase * (5.0 - 2.5 * throttle))
		_phase2 = fmod(_phase2 + f * 0.25 * dt, 1.0)
		var crank := sin(TAU * _phase2) * 0.35
		var src := pulse * 2.0 - 0.7 + crank
		# filtro de estado variável: corte sobe com o RPM, ressonância do escape
		var fc := 140.0 + rpm * 0.11 + throttle * 300.0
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
	var roll := clampf(roll_speed / 200.0, 0.0, 1.0)
	if roll > 0.01:
		_road = lerpf(_road, _rng.randf_range(-1.0, 1.0), 0.05 + roll * 0.1)
		out += _road * roll * 0.5
	return clampf(out * 0.45, -1.0, 1.0)


func _process(_delta: float) -> void:
	if _playback == null or vehicle == null or not is_instance_valid(vehicle):
		return
	var motorized: bool = bool(vehicle.profile.get("motorized", true))
	var thr := clampf(float(vehicle.throttle), 0.0, 1.0)
	var roll: float = absf(vehicle.speed_along) if vehicle.is_grounded() else 0.0
	var frames := _playback.get_frames_available()
	var target: float = vehicle.rpm
	for i in frames:
		_rpm = lerpf(_rpm, target, 0.0008)
		var s := sample(_rpm, thr, motorized, roll)
		_playback.push_frame(Vector2(s, s))
