shader_type canvas_item;
render_mode unshaded;
// Scoreboard: painted chipboard that has been dropped at least twice.
float hash(vec2 p) { uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768) * uvec2(1597334673u, 3812015801u); return float(((q.x ^ q.y) * 1597334673u) >> 8u) / 16777215.0; }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	p = FRAGCOORD.xy * SCREEN_PIXEL_SIZE * vec2(1920.0, 1080.0);
	float g = noise(vec2(p.x / 60.0, p.y / 1.6)) * 0.5 + noise(p / 2.0) * 0.5;
	vec3 wood = mix(vec3(0.20, 0.135, 0.075), vec3(0.34, 0.24, 0.14), g);
	float w = noise(p / 70.0) * 0.55 + noise(p / 14.0) * 0.3 + noise(p / 4.0) * 0.15;
	vec3 c = mix(vec3(0.105, 0.125, 0.115) * (0.8 + 0.4 * noise(p / 9.0)), wood, smoothstep(0.62, 0.68, w));
	float scratch = smoothstep(0.985, 1.0, noise(vec2(p.x / 140.0 + p.y / 9.0, p.y * 1.3 - p.x / 50.0)));
	c += scratch * 0.12;
	c *= 0.7 + 0.5 * noise(p / 110.0 + 5.0);
	c *= smoothstep(0.0, 5.0, 118.0 - p.y) * 0.6 + 0.4;
	COLOR = vec4(c, 1.0);
}
