shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform float wind_strength : hint_range(0.0, 1.5) = 0.45;
uniform float roughness : hint_range(0.0, 1.0) = 0.84;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	float canopy_weight = smoothstep(0.14, 0.42, VERTEX.y);
	if (canopy_weight > 0.0 && wind_strength > 0.001) {
		vec3 inst_origin = MODEL_MATRIX[3].xyz;
		float h_phase = hash31(inst_origin * 19.37 + vec3(7.13, 11.41, 3.89));
		float h_var = hash31(inst_origin * 31.17 + vec3(19.73, 5.29, 23.11));
		float freq = mix(0.85, 1.15, h_var);
		float sway = sin(TIME * freq + h_phase * 6.2831853);
		float dir_ang = 0.55 + (h_var - 0.5) * 0.65;
		float eff_wind = min(wind_strength, 0.85);
		float amp = eff_wind * canopy_weight * 0.019;
		vec3 world_disp = vec3(cos(dir_ang) * sway * amp, 0.0, sin(dir_ang) * sway * amp);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * world_disp;
	}
}

void fragment() {
	ALBEDO = srgb_to_linear(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)));
	ROUGHNESS = roughness;
	METALLIC = 0.0;
}
