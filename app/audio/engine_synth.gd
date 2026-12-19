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
func sample(rpm: float, throttle: float, motorized: bool, roll_speed: float) -> float:
	var dt := 1.0 / RATE
	var out := 0.0
	if motorized:
		var f := rpm / 60.0 * 2.0  # 4 cilindros, 4 tempos: duas explosões por volta
		_phase = fmod(_phase + f * dt, 1.0)
		_phase2 = fmod(_phase2 + f * 0.5 * dt, 1.0)
		var saw := _phase * 2.0 - 1.0
		var pulse := 1.0 if _phase < 0.18 + throttle * 0.12 else -0.25
		var sub := sin(TAU * _phase2)
		out = saw * 0.3 + pulse * 0.25 + sub * 0.25
		_lp = lerpf(_lp, _rng.randf_range(-1.0, 1.0), 0.3)
		out += _lp * (0.05 + 0.2 * throttle)
		out *= 0.5 + 0.5 * throttle
	var roll := clampf(roll_speed / 200.0, 0.0, 1.0)
	if roll > 0.01:
		_lp = lerpf(_lp, _rng.randf_range(-1.0, 1.0), 0.05 + roll * 0.1)
		out += _lp * roll * 0.5
	return clampf(out * 0.6, -1.0, 1.0)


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
