// Everybody and everything on set. One mesh per actor; limbs are posed here, not on the CPU.
// COLOR.rgb = albedo, COLOR.a = how much the instance tint applies, UV = (roughness, metallic)
// UV2.x = body part, UV2.y = side (-1 left, 1 right)
uniform float clean = 0.0; // 1 = been through hair and make-up
varying vec3 op;
varying vec3 on;
varying float v_seed;
varying vec3 v_tint;

float h3(vec3 p) { uvec3 q = uvec3(ivec3(floor(p)) + 4096) * uvec3(1597334673u, 3812015801u, 2798796415u); return float(((q.x ^ q.y ^ q.z) * 1597334673u) >> 8u) / 16777215.0; }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void rx(inout vec3 p, inout vec3 n, vec3 c, float a) {
	float s = sin(a); float k = cos(a);
	p -= c;
	p = vec3(p.x, p.y * k - p.z * s, p.y * s + p.z * k) + c;
	n = vec3(n.x, n.y * k - n.z * s, n.y * s + n.z * k);
}
// anim: walk phase, stride, lean, head turn. arms: L shoulder, R shoulder, L elbow, R elbow (negative = forward)
void pose(inout vec3 p, inout vec3 n, vec2 part, vec4 an, vec4 ar) {
	int id = int(part.x + 0.5);
	float sd = part.y;
	float ph = an.x + (sd > 0.0 ? 3.14159 : 0.0);
	if (id == 1 || id == 2) {
		if (id == 2) rx(p, n, vec3(0.0, 0.5, 0.0), max(0.0, sin(ph + 0.9)) * an.y * 1.15);
		rx(p, n, vec3(0.0, 0.92, 0.0), -sin(ph) * an.y * 0.62);
	} else if (id == 3 || id == 4) {
		float sh = sd > 0.0 ? ar.y : ar.x;
		if (id == 4) rx(p, n, vec3(0.0, 1.12, 0.0), sd > 0.0 ? ar.w : ar.z);
		rx(p, n, vec3(0.0, 1.4, 0.0), sh + sin(ph) * an.y * 0.4 * step(-0.4, sh));
	} else if (id == 5) {
		float s = sin(an.w); float k = cos(an.w);
		p.xz = vec2(p.x * k + p.z * s, -p.x * s + p.z * k);
		n.xz = vec2(n.x * k + n.z * s, -n.x * s + n.z * k);
	} else if (id == 6) { // spinning bits: fan blades, reels
		float s = sin(an.x); float k = cos(an.x);
		p.xy = vec2(p.x * k - (p.y - 1.0) * s, p.x * s + (p.y - 1.0) * k + 1.0);
	}
	if (id >= 3 || id == 0) {
		rx(p, n, vec3(0.0, 0.92, 0.0), an.z);
	}
	p.y += abs(cos(an.x)) * 0.045 * an.y * step(id == 6 ? 1.0 : 0.0, 0.5);
}
void dirt(vec4 vc, vec2 uv, vec3 tint, float sd, float gore, float flash, vec3 vp,
		inout vec3 alb, inout float rough, inout float metal, inout vec3 nrm, inout float spec) {
	vec3 c = pow(vc.rgb, vec3(2.2));
	c = mix(c, c * tint, vc.a) * 1.18;
	vec3 fresh = c;
	vec3 q = op + sd * 17.0;
	float a = n3(q * 5.0); float b = n3(q * 19.0); float f = n3(q * 70.0);
	c *= 0.62 + 0.55 * a;                      // sun-faded, badly washed
	c *= 0.86 + 0.28 * f;                      // weave
	c = mix(c, vec3(0.05, 0.036, 0.022), smoothstep(0.52, 0.85, a * 0.6 + b * 0.5) * 0.65);
	c = mix(c, vec3(0.06, 0.05, 0.04), smoothstep(0.35, 0.0, op.y) * 0.45);
	c = mix(c, fresh * 0.92, clean);
	float bl = smoothstep(1.02 - gore * 0.75, 1.08 - gore * 0.75, a * 0.55 + b * 0.6);
	c = mix(c, vec3(0.085, 0.004, 0.003), bl * 0.92);
	c *= 1.0 + min(flash, 0.0);                // the dead are lit less flatteringly
	alb = c + max(flash, 0.0) * vec3(0.55, 0.42, 0.35);
	rough = clamp(uv.x + (a - 0.5) * 0.3, 0.05, 1.0) * mix(1.0, 0.35, bl);
	metal = uv.y * (1.0 - bl);
	spec = 0.4;
	// creases, from screen-space slope of the noise
	float hgt = (b * 0.7 + f * 0.3) * 0.022 * (1.0 - clean);
	vec3 sx = dFdx(vp); vec3 sy = dFdy(vp);
	vec3 r1 = cross(sy, nrm); vec3 r2 = cross(nrm, sx);
	float det = dot(sx, r1);
	nrm = normalize(abs(det) * nrm - sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2));
}
