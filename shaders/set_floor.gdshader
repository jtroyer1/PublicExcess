shader_type spatial;
// Tonight's stage. Bought second-hand, never cleaned.
uniform sampler2D decals : source_color, filter_linear, repeat_disable;
uniform sampler2D marks : source_color, filter_linear, repeat_disable;
uniform vec2 center;
uniform vec2 world = vec2(3840.0, 2160.0);
uniform vec3 cam = vec3(1920.0, 1080.0, 1.0); // what the marks viewport is looking at: xy centre, z zoom
uniform vec2 half_size;
uniform float corner = 80.0;
uniform int theme = 0;
uniform float squash = 0.788;
varying vec3 wp;

float hash(vec2 p) { uvec2 q = uvec2(ivec2(floor(p)) + 32768) * uvec2(1597334673u, 3812015801u); return float(((q.x ^ q.y) * 1597334673u) >> 8u) / 16777215.0; }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5; float r = 0.0; for (int i = 0; i < 5; i++) { r += a * noise(p); p = p * 2.03 + 17.1; a *= 0.5; } return r; }
float sd(vec2 p) { vec2 q = abs(p) - half_size + corner; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner; }

vec3 concrete(vec2 p, out float h, out float r) {
	float n = fbm(p / 160.0); float f = fbm(p / 17.0);
	h = f * 0.5;
	r = 0.88 - 0.25 * smoothstep(0.55, 0.7, n);
	vec3 c = mix(vec3(0.075, 0.073, 0.068), vec3(0.14, 0.135, 0.125), n) * (0.7 + 0.55 * f);
	float crack = abs(noise(p / 120.0 + fbm(p / 40.0) * 1.3) - 0.5);
	c *= 0.45 + 0.55 * smoothstep(0.0, 0.012, crack);
	return mix(c, vec3(0.03, 0.026, 0.022), smoothstep(0.62, 0.78, fbm(p / 90.0 + 31.0)) * 0.8);
}

void surface(vec2 p, out vec3 c, out float h, out float r) {
	float d = sd(p);
	float hh; float rr;
	vec3 base = concrete(p, hh, rr);
	c = base; h = hh; r = rr;
	if (d < 0.0) {
		float wear = fbm(p / 130.0 + 7.0) * 0.65 + fbm(p / 30.0) * 0.35;
		if (theme == 0) { // arcade carpet, trodden flat since 1987
			vec2 g = p / 118.0;
			vec2 id = floor(g); vec2 f = fract(g) - 0.5;
			vec3 cc = mix(vec3(0.050, 0.040, 0.085), vec3(0.066, 0.050, 0.105), noise(p / 40.0));
			float pick = hash(id + 5.0); float an = hash(id + 11.0) * 6.28318;
			f += (vec2(hash(id + 21.0), hash(id + 31.0)) - 0.5) * 0.3;
			vec2 q = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * f;
			float hue = hash(id + 41.0);
			vec3 ink = hue < 0.3 ? vec3(0.30, 0.055, 0.16) : (hue < 0.58 ? vec3(0.035, 0.20, 0.21) : (hue < 0.8 ? vec3(0.32, 0.20, 0.035) : vec3(0.16, 0.08, 0.27)));
			float m = 1.0;
			if (pick < 0.32) m = max(abs(q.y - 0.055 * sin(q.x * 26.0)) - 0.022, abs(q.x) - 0.27);            // squiggle
			else if (pick < 0.52) m = abs(max(abs(q.x) * 0.866 + q.y * 0.5, -q.y) - 0.10) - 0.018;             // triangle
			else if (pick < 0.7) m = abs(length(q) - 0.12) - 0.02;                                              // ring
			else if (pick < 0.88) m = max(abs(abs(q.x + q.y * 0.4) - 0.07) - 0.018, abs(q.y) - 0.17);           // two bars
			cc = mix(cc, ink, smoothstep(0.012, -0.004, m));
			vec2 g2 = p / 31.0; vec2 id2 = floor(g2);
			float dot2 = length(fract(g2) - 0.5 - (vec2(hash(id2 + 3.0), hash(id2 + 9.0)) - 0.5) * 0.6);
			cc = mix(cc, hash(id2 + 13.0) < 0.5 ? vec3(0.24, 0.055, 0.14) : vec3(0.05, 0.18, 0.19), step(0.8, hash(id2)) * smoothstep(0.11, 0.07, dot2) * step(0.02, m));
			float pile = noise(p / 2.6) * 0.6 + noise(p / 1.3) * 0.4;
			cc *= 0.55 + 0.8 * pile;
			float bald = smoothstep(0.56, 0.66, wear);
			cc = mix(cc, vec3(0.13, 0.112, 0.088) * (0.7 + 0.5 * pile), bald * 0.85);
			float seam = min(abs(mod(p.x + 210.0, 420.0) - 210.0), 9999.0);
			cc *= 0.5 + 0.5 * smoothstep(0.0, 3.0, seam);
			c = cc; h = pile * (1.0 - bald * 0.6) * 0.9; r = 0.96;
		} else if (theme == 1) { // green-screen paint over concrete, several coats, all of them bad
			float chip = smoothstep(0.55, 0.58, wear + 0.05 * noise(p / 6.0));
			vec3 g = vec3(0.055, 0.118, 0.062) * (0.75 + 0.5 * fbm(p / 60.0));
			g *= 0.9 + 0.2 * noise(vec2(p.x / 3.0, p.y / 90.0)); // roller marks
			c = mix(g, base, chip); h = mix(0.5 + 0.1 * noise(p / 5.0), hh * 0.5, chip); r = mix(0.55, 0.9, chip);
		} else if (theme == 2) { // "mahogany" laminate, water damaged
			vec2 q = p / vec2(190.0, 27.0);
			float row = floor(q.y); q.x += hash(vec2(row, 3.0)) * 7.0;
			vec2 id = vec2(floor(q.x), row); vec2 f = fract(q);
			float grain = fbm(vec2(p.x / 70.0 + hash(id) * 50.0, p.y / 3.2));
			c = mix(vec3(0.085, 0.038, 0.022), vec3(0.18, 0.09, 0.046), grain) * (0.72 + 0.5 * hash(id));
			float gap = min(min(f.x, 1.0 - f.x) * 190.0, min(f.y, 1.0 - f.y) * 27.0);
			c *= smoothstep(0.0, 1.6, gap) * 0.85 + 0.15;
			float rot = smoothstep(0.55, 0.68, wear);
			c = mix(c, vec3(0.09, 0.075, 0.06) * (0.6 + grain), rot * 0.8);
			h = smoothstep(0.0, 3.0, gap) * 0.7 + grain * 0.12 + hash(id) * 0.12 * rot; r = mix(0.38 + 0.25 * grain, 0.95, rot);
		} else if (theme == 4) { // kitchen lino, not mopped
			vec2 g = p / 92.0; vec2 id = floor(g); vec2 fr = fract(g);
			float ck = mod(id.x + id.y, 2.0);
			c = mix(vec3(0.20, 0.185, 0.14), vec3(0.15, 0.045, 0.035), ck) * (0.75 + 0.4 * hash(id)) * (0.8 + 0.3 * fbm(p / 24.0));
			float gr = min(min(fr.x, 1.0 - fr.x), min(fr.y, 1.0 - fr.y)) * 92.0;
			c *= 0.3 + 0.7 * smoothstep(0.5, 3.0, gr);
			float grease = smoothstep(0.5, 0.64, fbm(p / 110.0 + 40.0));
			c = mix(c, c * vec3(0.8, 0.66, 0.38), grease * 0.8);
			float lost = step(0.95, hash(id + 71.0));
			c = mix(c, base, lost); h = smoothstep(0.0, 4.0, gr) * 0.5 * (1.0 - lost); r = mix(0.42, 0.14, grease);
		} else if (theme == 5) { // light-up dance floor, most of the bulbs gone
			vec2 g = p / 150.0; vec2 id = floor(g); vec2 fr = fract(g) - 0.5;
			float beat = floor(TIME * 1.1 + hash(id + 3.0) * 6.0);
			float hue = hash(id + beat * 7.0);
			vec3 ink = hue < 0.3 ? vec3(0.27, 0.045, 0.17) : (hue < 0.58 ? vec3(0.03, 0.19, 0.21) : (hue < 0.8 ? vec3(0.27, 0.17, 0.03) : vec3(0.13, 0.06, 0.28)));
			float dead = step(0.52, hash(id + 19.0));
			float e = max(abs(fr.x), abs(fr.y));
			c = mix(ink * (1.35 - 1.5 * length(fr)), vec3(0.035, 0.032, 0.042), dead) * (0.75 + 0.4 * fbm(p / 30.0));
			c = mix(c, vec3(0.05, 0.05, 0.055), smoothstep(0.455, 0.47, e));
			h = smoothstep(0.49, 0.46, e) * 0.5; r = 0.25 + 0.4 * wear;
		} else if (theme == 6) { // builders' sand, with a tide line painted on
			float rip = sin(p.y / 11.0 + 5.0 * fbm(p / 130.0) + p.x / 80.0);
			float gn = noise(p / 1.6);
			c = mix(vec3(0.21, 0.155, 0.085), vec3(0.30, 0.235, 0.14), fbm(p / 70.0)) * (0.78 + 0.1 * rip + 0.3 * gn);
			float sea = p.y - half_size.y * 0.62 + 46.0 * sin(p.x / 210.0) + 24.0 * noise(p / 50.0);
			c = mix(c, vec3(0.03, 0.13, 0.155) * (0.75 + 0.5 * fbm(p / 34.0)), smoothstep(-4.0, 4.0, sea));
			c = mix(c, vec3(0.38, 0.38, 0.34), smoothstep(16.0, 5.0, abs(sea)) * step(0.35, noise(p / 9.0)));
			h = (rip * 0.35 + gn * 0.5) * smoothstep(4.0, -4.0, sea); r = mix(0.97, 0.3, smoothstep(-4.0, 4.0, sea));
		} else if (theme == 7) { // car park
			float gn = noise(p / 1.7);
			c = vec3(0.058, 0.06, 0.064) * (0.65 + 0.6 * gn) * (0.75 + 0.5 * fbm(p / 90.0));
			float bay = abs(mod(p.x + 130.0, 260.0) - 130.0);
			float ay = abs(p.y);
			float ln = step(bay, 5.0) * step(250.0, ay) * step(ay, 610.0);
			ln = max(ln, step(abs(ay - 250.0), 5.0));
			float ar = max(abs(mod(p.x, 520.0) - 260.0) * 0.55 + abs(p.y) - 34.0, -mod(p.x, 520.0) + 246.0);
			ln = max(ln, step(ar, 0.0));
			ln *= step(noise(p / 7.0) * 0.5 + wear, 0.86);
			c = mix(c, vec3(0.40, 0.33, 0.07), ln * 0.85);
			float oil = smoothstep(0.64, 0.74, fbm(p / 64.0 + 12.0));
			c = mix(c, vec3(0.012, 0.012, 0.018), oil); h = gn * 0.55 * (1.0 - oil); r = mix(0.93, 0.13, oil);
		} else if (theme == 8) { // ice, resurfaced once
			c = mix(vec3(0.15, 0.21, 0.26), vec3(0.27, 0.35, 0.40), fbm(p / 150.0));
			float sc = 0.0;
			for (int i = 0; i < 4; i++) {
				float an = float(i) * 0.83 + 0.3; vec2 q = vec2(p.x * cos(an) + p.y * sin(an), p.y * cos(an) - p.x * sin(an));
				q.y += 60.0 * sin(q.x / (240.0 + float(i) * 70.0));
				float row = floor(q.y / 47.0);
				sc = max(sc, smoothstep(1.7, 0.4, abs(fract(q.y / 47.0) - 0.5) * 47.0) * step(0.62, hash(vec2(row, floor(q.x / 230.0) + float(i) * 9.0))));
			}
			c = mix(c, vec3(0.48, 0.54, 0.57), sc * 0.55);
			float ring = min(abs(length(p) - 250.0), abs(p.x));
			c = mix(c, vec3(0.38, 0.07, 0.10), smoothstep(8.0, 5.0, ring) * 0.7);
			float melt = smoothstep(0.6, 0.68, wear); c = mix(c, base, melt * 0.75);
			h = sc * -0.3; r = mix(0.12, 0.5, melt);
		} else if (theme == 9) { // the moon: cement dust over chicken wire
			float gn = noise(p / 2.4);
			c = vec3(0.17, 0.168, 0.165) * (0.62 + 0.5 * fbm(p / 60.0) + 0.2 * gn); h = gn * 0.5;
			for (int i = 0; i < 2; i++) {
				float sz = i == 0 ? 330.0 : 140.0;
				vec2 g = p / sz + float(i) * 5.3; vec2 id = floor(g);
				vec2 o = (vec2(hash(id + 4.0), hash(id + 14.0)) - 0.5) * 0.4;
				float rad = 0.13 + 0.15 * hash(id + 24.0);
				vec2 q = fract(g) - 0.5 - o; float l = length(q) / rad;
				float on_ = step(0.4, hash(id + 34.0));
				c *= 1.0 - 0.5 * on_ * smoothstep(1.0, 0.55, l);
				c *= 1.0 + on_ * smoothstep(0.28, 0.0, abs(l - 1.05)) * (0.35 - 0.75 * q.y / rad);
				h += on_ * smoothstep(0.3, 0.0, abs(l - 1.05)) * 0.9;
			}
			r = 0.97;
		} else if (theme == 10) { // cemetery turf, by the roll
			float bl = noise(vec2(p.x / 2.0, p.y / 5.5)) * 0.6 + noise(p / 1.4) * 0.4;
			float strip = floor((p.x + 14.0 * noise(vec2(p.y / 40.0, 2.0))) / 240.0);
			c = mix(vec3(0.030, 0.062, 0.026), vec3(0.058, 0.098, 0.036), fbm(p / 80.0)) * (0.5 + 0.85 * bl) * (0.82 + 0.3 * hash(vec2(strip, 1.0)));
			float mud = smoothstep(0.52, 0.62, wear);
			c = mix(c, vec3(0.072, 0.050, 0.033) * (0.6 + 0.6 * fbm(p / 14.0)), mud); h = bl * 0.9; r = 0.96;
		} else { // the last set: bare floor, a clock in leftover road paint
			float rad = length(p) * 0.52; float a = atan(p.y, p.x) / 6.28318;
			float paint = smoothstep(4.0, 2.0, abs(rad - 346.0) - 5.0);
			float tk = abs(fract(a * 12.0 + 0.5) - 0.5) / 12.0 * 6.28318 * rad;
			paint = max(paint, step(tk, 9.0) * step(286.0, rad) * step(rad, 336.0));
			float tm = abs(fract(a * 60.0 + 0.5) - 0.5) / 60.0 * 6.28318 * rad;
			paint = max(paint, step(tm, 3.0) * step(316.0, rad) * step(rad, 336.0));
			paint *= smoothstep(0.62, 0.52, wear + 0.08 * noise(p / 5.0));
			c = mix(base, vec3(0.42, 0.33, 0.09), paint); h = hh * 0.5 + paint * 0.06; r = mix(rr, 0.7, paint);
		}
		c *= 1.0 - 0.45 * smoothstep(-90.0, 0.0, d); // muck gathers at the edges
	} else {
		// gaffer tape, more or less following the edge of the set
		float tw = d - 60.0 + 5.0 * noise(p / 80.0);
		float tape = step(abs(tw), 5.0) * step(0.14, noise(p / 55.0));
		c = mix(c, vec3(0.24, 0.19, 0.045) * (0.6 + 0.5 * noise(p / 8.0)), tape * 0.85);
		// cables nobody taped down
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float y = d - 84.0 - fi * 34.0 + 26.0 * sin(p.x / (90.0 + fi * 37.0) + fi * 2.0) + 12.0 * sin(p.y / 60.0 + fi);
			float cb = smoothstep(4.5, 3.0, abs(y));
			c = mix(c, vec3(0.02), cb); h += cb * 0.8; r = mix(r, 0.5, cb);
		}
	}
	// ground-in stains everywhere
	float st = smoothstep(0.6, 0.72, fbm(p / 75.0 + 90.0));
	c = mix(c, c * vec3(0.45, 0.36, 0.28), st * 0.75);
}

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 px = vec2(wp.x * 100.0, wp.z * squash * 100.0) + center;
	vec2 p = px - center;
	vec3 c; float h; float r; vec3 c2; float hx; float hy; float r2;
	surface(p, c, h, r);
	surface(p + vec2(1.5, 0.0), c2, hx, r2);
	surface(p + vec2(0.0, 1.5), c2, hy, r2);
	vec2 uv = px / world;
	float bump = 0.55;
	vec4 dc = texture(decals, uv);
	if (dc.a > 0.003) {
		vec3 dcol = dc.rgb / max(dc.a, 0.02);
		c = mix(c, dcol, clamp(dc.a * 1.1, 0.0, 0.94));
		float wet = clamp(dc.a * 1.3, 0.0, 1.0) * step(dcol.g * 1.8, dcol.r); // only the red stuff is wet
		r = mix(r, 0.16, wet); bump *= 1.0 - 0.7 * wet;
	}
	vec4 mk = texture(marks, (px - cam.xy) * cam.z / vec2(1920.0, 1080.0) + 0.5);
	c = mix(c, mk.rgb / max(mk.a, 0.02), mk.a);
	ALBEDO = c;
	ROUGHNESS = r;
	if (theme == 5 && sd(p) < 0.0) EMISSION = c * 0.55;
	SPECULAR = 0.45;
	vec3 nn = normalize(vec3((h - hx) * bump, 1.0, (h - hy) * bump));
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
