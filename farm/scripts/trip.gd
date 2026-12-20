extends CanvasLayer
## Afterhour: färbt und verzerrt das fertige Bild. Alles gleitet weich, nichts blitzt.

var _rect := ColorRect.new()
var _t := 0.0
var _warm := 10

func _ready() -> void:
	layer = 0
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float peyote; uniform float shroom; uniform float coca; uniform float kater; uniform float t; uniform float wobble;
vec3 hue(vec3 c, float a) { vec3 k = vec3(0.57735); return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a)); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float cloud(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	vec2 d = SCREEN_UV - 0.5;
	float s = shroom * wobble;
	vec2 uv = 0.5 + d * (1.0 - 0.05 * s * (0.6 + 0.4 * sin(t * 1.7)));
	uv += s * 0.008 * vec2(sin(uv.y * 11.0 + t * 1.4), cos(uv.x * 9.0 + t * 1.1));
	uv.x += peyote * wobble * 0.0016 * sin(uv.y * 60.0 - t * 4.0) * smoothstep(0.2, 0.6, length(d)); // Hitzeflimmern
	vec3 c = texture(screen, uv).rgb;
	c = mix(c, texture(screen, uv + vec2(0.014 * sin(t * 1.3), 0.006 * cos(t))).rgb, 0.5 * kater);
	vec2 px = SCREEN_PIXEL_SIZE * 1.6;
	vec3 soft = 0.25 * (texture(screen, uv + vec2(px.x, 0.0)).rgb + texture(screen, uv - vec2(px.x, 0.0)).rgb + texture(screen, uv + vec2(0.0, px.y)).rgb + texture(screen, uv - vec2(0.0, px.y)).rgb);
	// Schärfe und Kontrast nur dort, wo das Bild nicht ohnehin hell ist, damit Blitze nie verstärkt werden
	float calm = coca * (1.0 - smoothstep(0.35, 0.7, dot(soft, vec3(0.3, 0.59, 0.11))));
	c += clamp(c - soft, -0.15, 0.15) * 1.3 * calm;
	c = mix(c, c * 1.15, calm);
	c = mix(c, hue(c, 1.5 * sin(t * 0.7 + length(d) * 6.0)), shroom);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(lum) + (c - vec3(lum)) * 1.5, shroom);
	// Peyote: Wüstenabend, am Rand warm und violett, in der Mitte bleibt das Feld klar
	float haze = cloud(uv * 3.0 + vec2(t * 0.12, t * 0.05));
	vec3 dusk = mix(vec3(1.0, 0.62, 0.25), vec3(0.62, 0.35, 0.95), clamp(uv.y + 0.4 * haze, 0.0, 1.0));
	c = mix(c, dusk * (0.25 + 0.95 * lum), peyote * clamp(0.12 + (0.4 + 0.6 * haze) * smoothstep(0.15, 0.75, length(d)), 0.0, 0.7));
	c = mix(c, vec3(0.10 + lum * 1.05), 0.92 * kater);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}"""
	_rect.material = ShaderMaterial.new()
	_rect.material.shader = sh
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_fx(fx: Dictionary, dt: float) -> void:
	_t += dt
	var sum := 0.0
	for k in fx:
		sum += fx[k]
		_rect.material.set_shader_parameter(k, fx[k])
	_warm -= 1
	visible = sum > 0.003 or _warm > 0
	_rect.material.set_shader_parameter("t", _t)
	_rect.material.set_shader_parameter("wobble", 1.0 if S.flashes else 0.3)
