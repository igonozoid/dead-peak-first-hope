extends CanvasLayer
## Pós-processamento leve da tela de jogo (só com "Efeitos de tela" ligado):
## gradação de cor (sombras frias, luzes quentes), vinheta, granulação de
## filme, borda vermelha quando o carro apanha e clarão de explosão.
## Um único passe em tela cheia a 640×360: barato até no celular.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float vignette = 0.5;
uniform float grain = 0.045;
uniform float hurt = 0.0;
uniform float flash = 0.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c *= mix(vec3(0.86, 0.97, 1.07), vec3(1.08, 1.0, 0.86), smoothstep(0.12, 0.7, l));
	c = mix(vec3(l), c, 0.9);
	c = (c - 0.5) * 1.08 + 0.5;
	vec2 d = UV - 0.5;
	float v = smoothstep(0.82, 0.28, length(d * vec2(1.0, 0.85)));
	c *= mix(1.0 - vignette, 1.0, v);
	c = mix(c, vec3(0.55, 0.02, 0.02), clamp(hurt, 0.0, 1.0) * (1.0 - v) * 0.85);
	c += flash * vec3(1.0, 0.72, 0.4);
	float n = fract(sin(dot(floor(UV * vec2(640.0, 360.0)) + fract(TIME * 7.0) * 113.0, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
"""

var rect: ColorRect
var mat: ShaderMaterial
var hurt := 0.0
var flash := 0.0


func _ready() -> void:
	layer = 5
	rect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	add_child(rect)


func pulse_hurt(amount: float) -> void:
	hurt = clampf(hurt + amount, 0.0, 1.0)


func pulse_flash(amount: float) -> void:
	flash = clampf(flash + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	hurt = move_toward(hurt, 0.0, delta * 1.5)
	flash = move_toward(flash, 0.0, delta * 2.5)
	mat.set_shader_parameter("hurt", hurt)
	mat.set_shader_parameter("flash", flash)
