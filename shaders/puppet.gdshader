shader_type spatial;
#include "res://shaders/puppet.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec4 anim = vec4(0.0);
instance uniform vec4 arms = vec4(0.0);
instance uniform vec4 misc = vec4(0.0); // seed, gore, flash, dissolve
void vertex() {
	op = VERTEX; on = NORMAL; v_seed = misc.x;
	pose(VERTEX, NORMAL, UV2, anim, arms);
}
void fragment() {
	if (misc.w > 0.0 && n3(op * 24.0) < misc.w) discard;
	dirt(COLOR, UV, tint.rgb, v_seed, misc.y, misc.z, VERTEX, ALBEDO, ROUGHNESS, METALLIC, NORMAL, SPECULAR);
}
