shader_type spatial;
#include "res://shaders/puppet.gdshaderinc"
uniform float t = 0.0;
uniform float ex = 0.0; // excitement
void vertex() {
	op = VERTEX; on = NORMAL; v_seed = INSTANCE_CUSTOM.a; v_tint = INSTANCE_CUSTOM.rgb;
	float s = INSTANCE_CUSTOM.a;
	float up = smoothstep(s, s + 0.15, ex);
	float clap = sin(t * (13.0 + s * 5.0)) * 0.16 * up;
	VERTEX.y += 0.44; // the mesh sits down, the joints are described standing up
	pose(VERTEX, NORMAL, UV2, vec4(0.0, 0.0, 0.05 * sin(t * (0.6 + s) + s * 9.0) + 0.06, 0.6 * sin(t * 0.5 * s + s * 30.0)), vec4(-0.35 - 1.0 * up + clap, -0.35 - 1.0 * up - clap, -0.7, -0.7));
	VERTEX.y += -0.44 + abs(sin(t * 7.0 + s * 20.0)) * 0.05 * up;
}
void fragment() {
	dirt(COLOR, UV, pow(v_tint, vec3(2.2)), v_seed, 0.0, 0.0, VERTEX, ALBEDO, ROUGHNESS, METALLIC, NORMAL, SPECULAR);
	ALBEDO *= 0.8;
}
