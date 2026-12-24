shader_type spatial;
// Plywood and painted flats: grain, screw holes, water marks, last season's paint.
uniform vec3 paint : source_color = vec3(0.45, 0.2, 0.15);
uniform float cover = 0.55;
varying vec3 wp;
varying vec3 wn;
float hash(vec2 p) { uvec2 q = uvec2(ivec2(floor(p)) + 32768) * uvec2(1597334673u, 3812015801u); return float(((q.x ^ q.y) * 1597334673u) >> 8u) / 16777215.0; }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	vec2 p = abs(wn.y) > 0.7 ? wp.xz : (abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy);
	float g = noise(vec2(p.x * 3.0, p.y * 60.0)) * 0.6 + noise(vec2(p.x * 9.0, p.y * 140.0)) * 0.4;
	vec3 wood = mix(vec3(0.24, 0.155, 0.08), vec3(0.45, 0.32, 0.18), g);
	float n = noise(p * 2.3) * 0.6 + noise(p * 9.0) * 0.3 + noise(p * 40.0) * 0.1;
	vec3 c = mix(wood, paint * (0.75 + 0.4 * noise(p * 14.0)), smoothstep(cover + 0.06, cover, n));
	c *= 0.55 + 0.45 * smoothstep(0.0, 0.25, wp.y) ;
	c *= 0.35 + 0.65 * smoothstep(0.0, 0.012, abs(fract(p.x / 1.22) - 0.5) * 1.22);
	c *= 0.75 + 0.4 * noise(p * 1.1 + 40.0);
	ALBEDO = c; ROUGHNESS = 0.85; SPECULAR = 0.3;
}
