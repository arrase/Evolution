shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec4 flag_color : source_color = vec4(0.88, 0.48, 0.37, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.95, 0.76, 0.30, 1.0);
uniform float split_flag : hint_range(0.0, 1.0) = 0.0;
uniform float wind_strength : hint_range(0.0, 1.5) = 0.5;

varying float v_fold;

void vertex() {
	float u = clamp(UV.x, 0.0, 1.0);
	float pin = smoothstep(0.0, 0.18, u) * u;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float world_phase = origin.x * 1.73 + origin.z * 2.31;
	float speed = 4.2 + wind_strength * 3.8;
	float wave_arg = u * 7.5 - TIME * speed + world_phase;
	float ripple_arg = u * 14.5 - TIME * (speed * 1.45) + UV.y * 2.4 + world_phase * 1.3;
	float amp = (0.018 + 0.036 * wind_strength) * pin;

	float dz = (sin(wave_arg) + 0.28 * sin(ripple_arg)) * amp;
	float dy = cos(wave_arg * 0.85) * amp * 0.24 - pin * 0.014 * (1.0 - clamp(wind_strength, 0.0, 1.0));
	float dx = -abs(dz) * 0.35;

	VERTEX.x += dx;
	VERTEX.y += dy;
	VERTEX.z += dz;

	float slope = (cos(wave_arg) * 7.5 + 0.28 * cos(ripple_arg) * 14.5) * amp;
	NORMAL = normalize(vec3(-slope * 0.45, 0.0, 1.0));
	v_fold = clamp(slope * 0.35, -0.18, 0.18);
}

void fragment() {
	float lower_half = smoothstep(0.47, 0.53, UV.y);
	vec3 base_col = mix(flag_color.rgb, secondary_color.rgb, lower_half * split_flag);

	// Deepen heraldic dye saturation so flags stay rich and vivid under ACES sunlight
	base_col = pow(max(base_col, vec3(0.0001)), vec3(1.22)) * 0.78;

	// Crisp golden heraldic stripe on merged union banners
	float center_stripe = (1.0 - smoothstep(0.035, 0.065, abs(UV.y - 0.5))) * split_flag;
	vec3 gold_trim = vec3(0.78, 0.52, 0.10);
	base_col = mix(base_col, gold_trim, center_stripe * 0.92);

	// Subtle hoist edge seam and top/bottom border highlight
	float hoist_band = 1.0 - smoothstep(0.04, 0.08, UV.x);
	float edge_trim = 1.0 - smoothstep(0.04, 0.09, min(UV.y, 1.0 - UV.y));
	base_col = mix(base_col, base_col * 0.68, hoist_band * 0.45);
	base_col = mix(base_col, base_col * 1.16 + vec3(0.02), edge_trim * 0.24);

	float fold_shade = 1.0 + v_fold * 0.48;
	ALBEDO = clamp(base_col * COLOR.rgb * fold_shade, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.88;
	SPECULAR = 0.15;
	METALLIC = 0.02;
}
