shader_type canvas_item;
render_mode unshaded;
// Heat ripple off the biggest explosions, and the odd dip to white.
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 waves[8]; // xy position px, z radius, w strength
uniform vec4 flash = vec4(0.0);

void fragment() {
	vec2 res = vec2(1920.0, 1080.0);
	vec2 px = SCREEN_UV * res;
	vec2 off = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		if (waves[i].w > 0.0) {
			vec2 d = px - waves[i].xy;
			float l = length(d);
			off += d / max(l, 1.0) * (1.0 - smoothstep(0.0, 70.0, abs(l - waves[i].z))) * waves[i].w;
		}
	}
	COLOR = vec4(mix(texture(scr, SCREEN_UV - off / res).rgb, flash.rgb, flash.a), 1.0);
}
