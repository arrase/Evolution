shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform float wind_strength : hint_range(0.0, 1.5) = 0.45;
uniform float roughness : hint_range(0.0, 1.0) = 0.84;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	float height_weight = max(VERTEX.y - 0.015, 0.0);
	if (height_weight > 0.0 && wind_strength > 0.001) {
		vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float freq = 1.65 + wind_strength * 1.15;
		float phase = TIME * freq + world_pos.x * 0.62 + world_pos.z * 0.48;
		float primary = sin(phase) + 0.38 * sin(phase * 2.17 + world_pos.z * 0.75);
		float flutter = sin(TIME * 3.9 + world_pos.x * 2.4 - world_pos.z * 2.1) * 0.22;
		float amp = wind_strength * height_weight * 0.13;
		vec3 world_disp = vec3(
			(primary * 0.86 + flutter * 0.50) * amp,
			0.0,
			(primary * 0.51 - flutter * 0.86) * amp
		);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * world_disp;
	}
}

void fragment() {
	ALBEDO = srgb_to_linear(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)));
	ROUGHNESS = roughness;
	METALLIC = 0.0;
}
