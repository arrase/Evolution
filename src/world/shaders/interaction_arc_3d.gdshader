shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled;

uniform vec4 arc_color : source_color = vec4(0.94, 0.27, 0.27, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform float flow_speed = 1.6;
uniform int pattern_mode = 0; // 0=chevrons, 1=twin-strand, 2=lightning, 3=dotted preview, 4=spore mist, 5=helix
uniform float dim_factor = 1.0;
uniform float progress_reveal = 1.0;
uniform float emission_energy = 1.75;
uniform float arc_length = 4.0;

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

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float d = abs(v - 0.5) * 2.0;
	float dist_u = u * max(arc_length, 1.0);
	float t = TIME * flow_speed;

	float end_fade = smoothstep(0.0, 0.055, u) * smoothstep(1.0, 0.945, u);
	float reveal_mask = 1.0;
	float head_spark = 0.0;
	if (progress_reveal < 0.995) {
		reveal_mask = smoothstep(progress_reveal + 0.025, progress_reveal - 0.07, u);
		float head_d = abs(u - progress_reveal);
		head_spark = exp(-head_d * head_d * 260.0) * exp(-d * d * 4.5) * step(0.01, progress_reveal);
	}

	vec3 col = arc_color.rgb;
	float alpha = 0.0;
	float energy_boost = 1.0;

	if (pattern_mode == 0) {
		// Solid flowing directional chevrons with deep saturated body + glowing chevron crests
		float body = pow(max(0.0, 1.0 - d), 1.35) * 0.56;
		float spine = exp(-d * d * 8.5) * 0.35;
		float chev_phase = fract(dist_u * 1.45 - t + d * 0.68);
		float chev = smoothstep(0.36, 0.50, chev_phase) * smoothstep(0.76, 0.54, chev_phase);
		chev *= (1.0 - smoothstep(0.74, 0.98, d));
		float pulse = 0.90 + 0.10 * sin(dist_u * 2.2 - t * 2.6);
		col = mix(arc_color.rgb * 0.85, secondary_color.rgb, clamp(chev * 0.48, 0.0, 1.0));
		alpha = (body + spine + chev * 0.62) * pulse;
		energy_boost = 0.62 + chev * 0.72 + spine * 0.25;
	} else if (pattern_mode == 1) {
		// Smooth twin-strand diplomatic light ribbon
		float wave = 0.25 * sin(dist_u * 2.0 - t * 1.30);
		float s1 = exp(-pow((v - (0.5 + wave)) * 10.5, 2.0));
		float s2 = exp(-pow((v - (0.5 - wave)) * 10.5, 2.0));
		float veil = pow(max(0.0, 1.0 - d), 2.2) * 0.24;
		float shimmer = 0.88 + 0.12 * sin(dist_u * 3.0 - t * 2.2);
		float strand_mix = s2 / max(0.001, s1 + s2);
		col = mix(arc_color.rgb, secondary_color.rgb, clamp(strand_mix * 0.85, 0.0, 1.0));
		alpha = (s1 * 0.92 + s2 * 0.88 + veil) * shimmer;
		energy_boost = 0.72 + (s1 + s2) * 0.45;
	} else if (pattern_mode == 2) {
		// Jagged crackling lightning (vibrant crimson-magenta aura + thin hot core)
		float snap_t = floor(TIME * 10.0);
		float seg = dist_u * 4.2;
		float idx = floor(seg);
		float frac_s = fract(seg);
		float j0 = (hash11(idx + snap_t * 17.3) - 0.5) * 0.62;
		float j1 = (hash11(idx + 1.0 + snap_t * 17.3) - 0.5) * 0.62;
		float bolt_y = 0.5 + mix(j0, j1, frac_s) + 0.06 * sin(dist_u * 9.0 - TIME * 16.0);
		float bolt = exp(-abs(v - bolt_y) * 24.0);
		float fork_y = 0.5 - mix(j0, j1, frac_s) * 0.65 + 0.08 * cos(dist_u * 6.5 + TIME * 13.0);
		float fork = exp(-abs(v - fork_y) * 26.0) * 0.62;
		float aura = exp(-abs(v - bolt_y) * 5.2) * 0.62;
		float crackle = 0.82 + 0.18 * hash11(snap_t * 3.7 + floor(u * 12.0));
		vec3 base_c = mix(arc_color.rgb, secondary_color.rgb, clamp(fork * 0.85 + aura * 0.42, 0.0, 1.0));
		col = mix(base_c, vec3(1.0, 0.82, 0.92), clamp(bolt * 0.55, 0.0, 1.0));
		alpha = (bolt + fork + aura) * crackle;
		energy_boost = 0.82 + bolt * 0.85 + fork * 0.35;
	} else if (pattern_mode == 3) {
		// Pulsing dotted preview (next-turn intentions)
		float dash_phase = fract(dist_u * 1.9 - t * 0.72);
		float dash = smoothstep(0.08, 0.18, dash_phase) * smoothstep(0.58, 0.46, dash_phase);
		float cross_mask = smoothstep(0.86, 0.22, d);
		float breathe = 0.78 + 0.22 * sin(TIME * 3.2 + u * 5.0);
		col = mix(arc_color.rgb, secondary_color.rgb, cross_mask * 0.22);
		alpha = dash * cross_mask * 0.78 * breathe;
		energy_boost = 0.68 + dash * 0.34;
	} else if (pattern_mode == 4) {
		// Undulating organic toxic spore mist (epidemics / contagion)
		float sway = 0.16 * sin(dist_u * 2.2 - t * 1.1);
		float d_sway = abs(v - (0.5 + sway)) * 2.0;
		float n1 = vnoise(vec2(dist_u * 2.1 - t * 0.85, v * 4.5 + sin(TIME * 0.7) * 0.4));
		float n2 = vnoise(vec2(dist_u * 4.8 - t * 1.4, v * 9.0 - TIME * 0.5));
		float mist = pow(max(0.0, 1.0 - d_sway), 1.35) * (0.52 + 0.55 * n1);
		float spores = smoothstep(0.70, 0.92, n2) * smoothstep(0.90, 0.15, d_sway);
		col = mix(arc_color.rgb * 0.82, secondary_color.rgb, clamp(spores * 0.80 + n1 * 0.20, 0.0, 1.0));
		alpha = mist * 0.80 + spores * 0.82;
		energy_boost = 0.66 + spores * 0.78;
	} else {
		// Pattern 5: Spiraling double helix (cultural symbiosis / walled unions)
		float phase = dist_u * 2.8 - t * 1.45;
		float y1 = 0.5 + 0.30 * sin(phase);
		float y2 = 0.5 - 0.30 * sin(phase);
		float z1 = 0.74 + 0.26 * cos(phase);
		float z2 = 0.74 - 0.26 * cos(phase);
		float s1 = exp(-pow((v - y1) * 11.5, 2.0)) * z1;
		float s2 = exp(-pow((v - y2) * 11.5, 2.0)) * z2;
		float lo = min(y1, y2);
		float hi = max(y1, y2);
		float between = step(lo, v) * step(v, hi);
		float rung_p = fract(dist_u * 2.2 - t * 0.8);
		float rung = between * smoothstep(0.36, 0.48, rung_p) * smoothstep(0.64, 0.52, rung_p) * 0.58;
		float aura = pow(max(0.0, 1.0 - d), 2.5) * 0.16;
		float blend_t = s2 / max(0.001, s1 + s2);
		col = mix(arc_color.rgb, secondary_color.rgb, clamp(blend_t * 0.92 + rung * 0.40, 0.0, 1.0));
		alpha = s1 * 0.95 + s2 * 0.92 + rung + aura;
		energy_boost = 0.74 + (s1 + s2) * 0.45 + rung * 0.30;
	}

	col = mix(col, vec3(1.0, 0.96, 0.88), clamp(head_spark * 0.75, 0.0, 0.75));
	alpha = clamp((alpha + head_spark * 0.85) * end_fade * reveal_mask * clamp(dim_factor, 0.0, 1.15), 0.0, 0.96);

	float dim_energy_scale = mix(0.24, 1.28, clamp(dim_factor, 0.0, 1.4) / 1.4);
	ALBEDO = col * 0.42;
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	EMISSION = col * (emission_energy * energy_boost * dim_energy_scale + head_spark * 1.2);
	ALPHA = alpha;
}
