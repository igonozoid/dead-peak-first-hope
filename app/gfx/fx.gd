extends RefCounted
## Efeitos de partículas e luz curtos (one-shot), leves para celular:
## CPUParticles2D + PointLight2D que se apagam sozinhos.

const Textures := preload("res://gfx/textures.gd")
const P := preload("res://gfx/palette.gd")

const BLOOD_DARK := Color("4a0606")
const BLOOD_BRIGHT := Color("a3140f")
const DUST := Color("8d8a82")


## Rajada de partículas. opts: amount, speed, spread, gravity, life, size,
## color, color2 (gradiente até), dir.
static func burst(parent: Node, at: Vector2, opts: Dictionary) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = float(opts.get("explosiveness", 0.95))
	p.amount = int(opts.get("amount", 16))
	p.lifetime = float(opts.get("life", 0.8))
	var dir: Vector2 = opts.get("dir", Vector2.UP)
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector2.UP
	p.spread = float(opts.get("spread", 50.0))
	var sp: float = opts.get("speed", 140.0)
	p.initial_velocity_min = sp * 0.4
	p.initial_velocity_max = sp
	p.gravity = Vector2(0, float(opts.get("gravity", 500.0)))
	p.damping_min = float(opts.get("damping", 0.0))
	p.damping_max = float(opts.get("damping", 0.0))
	var sz: float = opts.get("size", 1.5)
	p.scale_amount_min = sz * 0.6
	p.scale_amount_max = sz * 1.4
	p.angular_velocity_min = -float(opts.get("spin", 0.0))
	p.angular_velocity_max = float(opts.get("spin", 0.0))
	var c1: Color = opts.get("color", Color.WHITE)
	var g := Gradient.new()
	g.set_color(0, c1)
	g.set_color(1, Color(opts.get("color2", c1), 0.0))
	p.color_ramp = g
	if opts.get("soft", false):
		# bolha macia (fumaça, poeira, fogo): textura radial em vez de pixel
		p.texture = Textures.radial_light(32)
		p.scale_amount_min = sz * 0.06
		p.scale_amount_max = sz * 0.14
	if opts.get("additive", false):
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = m
	p.local_coords = false
	p.z_index = int(opts.get("z", 6))
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


## Clarão de luz que ilumina o entorno e se apaga em `time` segundos.
static func flash(parent: Node, at: Vector2, color: Color, energy: float, scale: float, time: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = Textures.radial_light(128)
	l.texture_scale = scale
	l.color = color
	l.energy = energy
	parent.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "energy", 0.0, time).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)
	return l


static func sparks(parent: Node, at: Vector2, dir: Vector2, strength: float) -> void:
	burst(parent, at, {"amount": int(8 + 18 * strength), "speed": 220.0, "spread": 70.0, "gravity": 420.0,
		"life": 0.45, "size": 1.0, "color": Color("fff2b0"), "color2": Color("ff7a1a"), "dir": dir})
	flash(parent, at, Color("ffb35c"), 0.9 * strength + 0.3, 0.6, 0.18)


static func dust(parent: Node, at: Vector2, strength: float, color: Color = DUST) -> void:
	burst(parent, at, {"amount": int(6 + 14 * strength), "speed": 70.0, "spread": 80.0, "gravity": -10.0,
		"damping": 40.0, "life": 1.1, "size": 3.0, "color": Color(color, 0.55), "dir": Vector2.UP, "soft": true})


## Jato de sangue exagerado (ou poeira cinza com gore desligado).
static func blood_spray(parent: Node, at: Vector2, dir: Vector2, strength: float, gore: bool) -> void:
	if not gore:
		dust(parent, at, strength, Color("6f6d68"))
		burst(parent, at, {"amount": 10, "speed": 120.0, "spread": 50.0, "gravity": 300.0, "life": 0.6,
			"size": 1.2, "color": Color("77746e"), "dir": dir})
		return
	burst(parent, at, {"amount": int(30 + 40 * strength), "speed": 260.0 + 120.0 * strength, "spread": 45.0,
		"gravity": 650.0, "life": 0.9, "size": 1.6, "color": BLOOD_BRIGHT, "color2": BLOOD_DARK, "dir": dir})
	burst(parent, at, {"amount": 18, "speed": 120.0, "spread": 120.0, "gravity": 380.0, "life": 0.7,
		"size": 2.6, "color": Color(BLOOD_BRIGHT, 0.85), "color2": BLOOD_DARK, "dir": Vector2.UP})
	# névoa vermelha
	burst(parent, at, {"amount": 10, "speed": 50.0, "spread": 180.0, "gravity": -20.0, "damping": 30.0,
		"life": 0.9, "size": 5.0, "color": Color(BLOOD_BRIGHT, 0.35), "dir": dir, "soft": true})


static func explosion(parent: Node, at: Vector2) -> void:
	burst(parent, at, {"amount": 60, "speed": 320.0, "spread": 180.0, "gravity": 200.0, "damping": 60.0,
		"life": 1.0, "size": 9.0, "color": Color("fff1a8"), "color2": Color("c2310e"), "z": 8, "soft": true, "additive": true})
	burst(parent, at, {"amount": 30, "speed": 120.0, "spread": 180.0, "gravity": -60.0, "damping": 30.0,
		"life": 2.4, "size": 14.0, "color": Color(0.15, 0.13, 0.12, 0.85), "color2": Color(0.3, 0.3, 0.3), "z": 7, "soft": true})
	burst(parent, at, {"amount": 40, "speed": 420.0, "spread": 180.0, "gravity": 500.0, "life": 1.4,
		"size": 1.0, "color": Color("ffe28a"), "color2": Color("ff5a1a"), "z": 8})
	flash(parent, at, Color("ff9a3c"), 3.2, 4.0, 1.4)
