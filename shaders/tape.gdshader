shader_type canvas_item;
render_mode unshaded;
// The only camera they could afford: slightly tired colour, fine grain, darker corners. Nothing moves.
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float t = 0.0;
uniform float wear = 1.0;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
void fragment() {
	vec3 c = texture(scr, SCREEN_UV).rgb;
	const vec3 L = vec3(0.299, 0.587, 0.114);
	float lum = dot(c, L);
	vec3 g = mix(vec3(lum), c, 0.93) * vec3(1.02, 1.0, 0.94) + vec3(0.008, 0.009, 0.010);
	c = mix(c, g, wear);
	vec2 q = floor(FRAGCOORD.xy) + vec2(floor(t * 24.0) * 7.0, floor(t * 24.0) * 13.0);
	c += (hash(q) + hash(q + 91.7) - 1.0) * 0.032 * wear * (1.0 - 0.6 * lum);
	float vig = smoothstep(0.45, 1.0, length((SCREEN_UV - 0.5) * vec2(1.15, 1.05)));
	COLOR = vec4(c * (1.0 - vig * 0.38), 1.0);
}
