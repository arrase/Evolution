shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled;

uniform vec4 arc_color : source_color = vec4(0.94, 0.27, 0.27, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform float flow_speed = 1.3;
uniform int pattern_mode = 0; // 0=chevrons, 1=treaty double-line, 2=jagged fracture, 3=spaced dashes, 4=bio-dots, 5=intertwined double strand
uniform float dim_factor = 1.0;
uniform float progress_reveal = 1.0;
uniform float emission_energy = 0.34;
uniform float arc_length = 4.0;
uniform float opacity_scale = 0.74;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float d = abs(v - 0.5) * 2.0;
	float dist_u = u * max(arc_length, 1.0);
	float t = TIME * flow_speed;

	float end_fade = smoothstep(0.0, 0.04, u) * smoothstep(1.0, 0.96, u);
	float reveal_mask = 1.0;
	float lead_accent = 0.0;
	if (progress_reveal < 0.995) {
		reveal_mask = smoothstep(progress_reveal + 0.02, progress_reveal - 0.05, u);
		float head_d = abs(u - progress_reveal);
		lead_accent = exp(-head_d * head_d * 220.0) * (1.0 - smoothstep(0.72, 0.94, d)) * step(0.02, progress_reveal);
	}

	vec3 ink_col = vec3(0.055, 0.075, 0.115);
	float edge_mask = 1.0 - smoothstep(0.92, 1.0, d);
	float rim_ink = smoothstep(0.76, 0.83, d);

	vec3 col = arc_color.rgb;
	float shape_alpha = 0.0;
	float ink_mask = 0.0;
	float accent_boost = 0.0;

	if (pattern_mode == 0) {
		// Clean directional chevrons inside a crisp dark-outlined tactical ribbon
		float chev_phase = fract(dist_u * 1.35 - t + d * 0.62);
		float chev = smoothstep(0.36, 0.44, chev_phase) * smoothstep(0.68, 0.58, chev_phase);
		chev *= (1.0 - rim_ink);
		vec3 fill = mix(arc_color.rgb, secondary_color.rgb, clamp(chev * 0.52, 0.0, 0.58));
		col = mix(fill, ink_col, rim_ink);
		ink_mask = rim_ink;
		shape_alpha = edge_mask;
		accent_boost = chev * 0.08;
	} else if (pattern_mode == 1) {
		// Solid double-line treaty strip
		float rail = exp(-pow((d - 0.36) * 11.5, 2.0)) * (1.0 - rim_ink);
		float center_groove = (1.0 - smoothstep(0.10, 0.22, d)) * 0.18;
		float glide = 0.88 + 0.12 * sin(dist_u * 2.2 - t * 1.4);
		vec3 fill = mix(arc_color.rgb * (1.0 - center_groove), secondary_color.rgb, clamp(rail * 0.72 * glide, 0.0, 0.78));
		col = mix(fill, ink_col, rim_ink);
		ink_mask = rim_ink;
		shape_alpha = edge_mask;
		accent_boost = rail * 0.07;
	} else if (pattern_mode == 2) {
		// Crisp jagged fracture line for betrayal / broken pact
		float seg = dist_u * 3.6;
		float idx = floor(seg);
		float frac_s = fract(seg);
		float j0 = (hash11(idx + 3.1) - 0.5) * 0.52;
		float j1 = (hash11(idx + 1.0 + 3.1) - 0.5) * 0.52;
		float zig_v = 0.5 + mix(j0, j1, frac_s);
		float dv = abs(v - zig_v) * 2.0;
		float bolt_in = 1.0 - smoothstep(0.20, 0.28, dv);
		float bolt_out = 1.0 - smoothstep(0.38, 0.48, dv);
		float notch = step(0.16, fract(dist_u * 2.4));
		float backing = edge_mask * notch * 0.42;
		float bolt_ink = clamp(bolt_out - bolt_in, 0.0, 1.0);
		float pulse = 0.88 + 0.12 * sin(TIME * 4.2 + dist_u * 2.0);
		vec3 bolt_col = mix(arc_color.rgb, secondary_color.rgb, 0.45 * pulse);
		vec3 base_col = mix(arc_color.rgb * 0.72, ink_col, rim_ink);
		col = mix(base_col, ink_col, bolt_ink);
		col = mix(col, bolt_col, bolt_in);
		ink_mask = max(rim_ink * (1.0 - bolt_in), bolt_ink);
		shape_alpha = max(backing, bolt_out);
		accent_boost = bolt_in * 0.10;
	} else if (pattern_mode == 3) {
		// Clean spaced dashes for next-turn intention preview
		float dash_phase = fract(dist_u * 1.60 - t * 0.55);
		float dash_in = smoothstep(0.15, 0.21, dash_phase) * smoothstep(0.67, 0.61, dash_phase);
		float dash_out = smoothstep(0.08, 0.14, dash_phase) * smoothstep(0.74, 0.68, dash_phase);
		float body_w = 1.0 - smoothstep(0.82, 0.94, d);
		float side_ink = smoothstep(0.64, 0.74, d);
		float cap_ink = clamp(dash_out - dash_in, 0.0, 1.0);
		float d_ink = clamp(max(side_ink, cap_ink), 0.0, 1.0);
		vec3 fill = mix(arc_color.rgb, secondary_color.rgb, 0.18);
		col = mix(fill, ink_col, d_ink);
		ink_mask = d_ink;
		shape_alpha = dash_out * body_w;
	} else if (pattern_mode == 4) {
		// Soft drifting bio-dots for epidemic / contagion
		float sway = 0.08 * sin(dist_u * 2.0 - t * 0.85);
		float d_sway = abs(v - (0.5 + sway)) * 2.0;
		float band = 1.0 - smoothstep(0.84, 0.96, d_sway);
		float band_ink = smoothstep(0.70, 0.80, d_sway);
		vec2 cell_uv = vec2(dist_u * 2.1 - t * 0.65, (v - 0.5) * 2.0 + 0.5);
		vec2 cid = floor(cell_uv);
		vec2 cf = fract(cell_uv) - 0.5;
		vec2 jitter = vec2(hash21(cid) - 0.5, hash21(cid + 19.7) - 0.5) * 0.34;
		float dot_r = length(cf - jitter);
		float bio_dot = (1.0 - smoothstep(0.14, 0.24, dot_r)) * (1.0 - band_ink);
		vec3 fill = mix(arc_color.rgb * 0.88, secondary_color.rgb, clamp(bio_dot * 0.80, 0.0, 0.85));
		col = mix(fill, ink_col, band_ink);
		ink_mask = band_ink;
		shape_alpha = band * (0.68 + bio_dot * 0.32);
		accent_boost = bio_dot * 0.06;
	} else {
		// Pattern 5: Subtle intertwined double strand (cultural symbiosis / walled union)
		float phase = dist_u * 2.2 - t * 0.85;
		float y1 = 0.5 + 0.23 * sin(phase);
		float y2 = 0.5 - 0.23 * sin(phase);
		float d1 = abs(v - y1) * 2.0;
		float d2 = abs(v - y2) * 2.0;
		float s1_in = 1.0 - smoothstep(0.14, 0.21, d1);
		float s1_out = 1.0 - smoothstep(0.26, 0.33, d1);
		float s2_in = 1.0 - smoothstep(0.14, 0.21, d2);
		float s2_out = 1.0 - smoothstep(0.26, 0.33, d2);
		float s1_front = step(0.0, cos(phase));

		vec3 backing_col = mix(arc_color.rgb, secondary_color.rgb, 0.5) * 0.72;
		vec3 c_out = mix(backing_col, ink_col, rim_ink);
		if (s1_front > 0.5) {
			c_out = mix(c_out, ink_col, s2_out);
			c_out = mix(c_out, secondary_color.rgb, s2_in);
			c_out = mix(c_out, ink_col, s1_out);
			c_out = mix(c_out, arc_color.rgb, s1_in);
		} else {
			c_out = mix(c_out, ink_col, s1_out);
			c_out = mix(c_out, arc_color.rgb, s1_in);
			c_out = mix(c_out, ink_col, s2_out);
			c_out = mix(c_out, secondary_color.rgb, s2_in);
		}
		float strand_in = max(s1_in, s2_in);
		float strand_out = max(s1_out, s2_out);
		col = c_out;
		ink_mask = max(rim_ink * (1.0 - strand_out), clamp(strand_out - strand_in, 0.0, 1.0));
		shape_alpha = max(edge_mask * 0.40, strand_out);
		accent_boost = strand_in * 0.06;
	}

	col = mix(col, secondary_color.rgb, clamp(lead_accent * 0.45, 0.0, 0.45));

	// Gentle opacity: 0.68..0.78 active beat, settling to 0.42 in ambient rest, ~0.18 when dimmed
	float spot_t = clamp((dim_factor - 1.0) / 0.4, 0.0, 1.0);
	float target_alpha = mix(0.18, clamp(opacity_scale, 0.18, 0.82), smoothstep(0.18, 0.95, dim_factor));
	target_alpha = mix(target_alpha, min(0.84, max(opacity_scale, 0.74) + 0.08), spot_t);
	float alpha = clamp(shape_alpha * target_alpha * end_fade * reveal_mask, 0.0, 0.86);

	// Strictly tamed non-HDR emission: 0.22..0.48 normal, <= 0.78 spotlight (ZERO white bloom!)
	float base_e = clamp(emission_energy + accent_boost, 0.22, 0.48);
	float dim_e_scale = mix(0.42, 1.0, clamp(dim_factor, 0.0, 1.0));
	float final_e = mix(base_e * dim_e_scale, min(0.78, base_e + 0.28), spot_t);
	final_e = min(final_e + lead_accent * 0.14, 0.78) * (1.0 - ink_mask * 0.85);

	ALBEDO = col * 0.78;
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	EMISSION = col * final_e;
	ALPHA = alpha;
}
