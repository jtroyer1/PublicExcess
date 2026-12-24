// Stateless particles: the CPU writes spawn data once, the GPU does the rest.
uniform float now = 0.0;
varying flat float kind;
varying flat float sd;
varying float fade;
varying float kk;

// integer hash: float ones get re-associated by the driver and leave square seams
float h1(vec2 p) { uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768) * uvec2(1597334673u, 3812015801u); return float(((q.x ^ q.y) * 1597334673u) >> 8u) / 16777215.0; }
float nz(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y); }

void vertex() {
	vec2 v = MODEL_MATRIX[0].xy;
	float grav = MODEL_MATRIX[1].x;
	kind = MODEL_MATRIX[1].y;
	vec2 org = MODEL_MATRIX[3].xy;
	float t = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	float drag = max(INSTANCE_CUSTOM.z, 0.01);
	float size = INSTANCE_CUSTOM.w;
	float k = t / max(life, 0.001);
	float seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	sd = seed; kk = k;
	vec2 q = (UV - 0.5) * 2.0;
	if (life <= 0.0 || k < 0.0 || k >= 1.0) {
		VERTEX = vec2(-99999.0);
		fade = 0.0;
	} else {
		float e = exp(-drag * t);
		vec2 p = org + v * (1.0 - e) / drag + vec2(0.0, grav * t * t * 0.5);
		vec2 cv = v * e + vec2(0.0, grav * t);
		float a = seed * 6.28 + t * (seed - 0.5) * 24.0;
		mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		if (kind < 0.5) { // spark
			float sp = length(cv);
			vec2 d = sp > 0.01 ? cv / sp : vec2(1.0, 0.0);
			fade = 1.0 - k * k;
			p += d * q.x * (size + sp * 0.03) + vec2(-d.y, d.x) * q.y * size * 0.6 * (1.0 - k * 0.8);
		} else if (kind < 1.5) { // fire
			fade = 1.0 - k;
			p += q * size * (0.5 + 0.8 * sqrt(k));
		} else if (kind < 2.5) { // paper scraps
			fade = 1.0 - smoothstep(0.75, 1.0, k);
			p += rot * vec2(q.x, q.y * 0.6 * cos(t * (6.0 + seed * 10.0) + seed * 20.0)) * size;
			p.x += sin(t * 5.0 + seed * 30.0) * 10.0;
		} else if (kind < 3.5) { // smoke
			fade = (1.0 - k) * smoothstep(0.0, 0.1, k);
			p += q * size * (0.6 + 1.6 * sqrt(k));
		} else { // debris
			fade = 1.0 - smoothstep(0.75, 1.0, k);
			p += rot * q * vec2(1.0, 0.4 + 0.5 * fract(seed * 7.0)) * size;
		}
		VERTEX = p;
	}
}

void fragment() {
	vec4 c = COLOR;
	vec2 q = UV - 0.5;
	float d = length(q) * 2.0;
	float a = 1.0;
	if (kind < 0.5) {
		a = smoothstep(1.0, 0.0, d);
	} else if (kind < 1.5) {
		float n = nz(UV * 3.2 + sd * 40.0 - vec2(0.0, kk * 1.5)) * 0.65 + nz(UV * 8.0 + sd * 90.0) * 0.35;
		float heat = clamp((1.0 - d) * 1.5 + (n - 0.5) * 1.6 - kk * 1.1, 0.0, 1.0);
		c.rgb = mix(vec3(0.32, 0.05, 0.01), mix(vec3(0.95, 0.36, 0.07), vec3(1.0, 0.78, 0.42), smoothstep(0.6, 1.0, heat)), smoothstep(0.05, 0.5, heat)) * c.rgb;
		c.rgb = mix(c.rgb, vec3(0.13, 0.095, 0.075) * (0.7 + 0.6 * n), smoothstep(0.18, 0.62, kk + (0.5 - n) * 0.4)); // burns down to soot
		a = 0.8 * smoothstep(0.0, 0.4, heat) * smoothstep(1.0, 0.45, d);
	} else if (kind > 2.5 && kind < 3.5) {
		float n = nz(UV * 3.0 + sd * 40.0) * 0.6 + nz(UV * 7.0 + sd * 17.0 + kk) * 0.4;
		a = smoothstep(0.0, 0.6, (1.0 - d) + (n - 0.55) * 1.0) * smoothstep(1.0, 0.4, d);
		c.rgb *= 0.65 + 0.7 * n - 0.3 * q.y;
	}
	else if (kind > 3.5) {
		float an = atan(q.y, q.x);
		float edge = 0.62 + 0.24 * sin(an * 2.0 + sd * 40.0) + 0.14 * sin(an * 5.0 + sd * 90.0);
		a = smoothstep(edge, edge - 0.14, d);
		c.rgb *= 0.75 + 0.5 * smoothstep(0.5, -0.5, q.y + q.x);
	}
	COLOR = vec4(c.rgb, c.a * a * fade);
}
