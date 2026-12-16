extends RefCounted
## Texturas procedurais pequenas, geradas uma vez e guardadas em cache
## (luzes radiais, cone de farol). Nada é carregado do disco.

static var _cache: Dictionary = {}


## Gradiente radial branco -> transparente, para PointLight2D.
static func radial_light(size: int = 128) -> Texture2D:
	var key := "radial_%d" % size
	if _cache.has(key):
		return _cache[key]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	_cache[key] = t
	return t


## Cone de farol apontando para +x (origem na borda esquerda, centro vertical).
static func headlight_cone(length: int = 256, height: int = 128) -> Texture2D:
	var key := "cone_%d_%d" % [length, height]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(length, height, false, Image.FORMAT_LA8)
	var cy := height * 0.5
	for x in length:
		var along := float(x) / length
		var half := lerpf(2.0, cy, pow(along, 0.8))
		var fall := pow(1.0 - along, 1.4)
		for y in height:
			var d := absf(y - cy) / maxf(half, 1.0)
			var a := 0.0
			if d < 1.0:
				a = fall * (1.0 - d * d)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t
