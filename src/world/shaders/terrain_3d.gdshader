shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Per-hex dynamic lookup texture (width = hex_count, height = 3, RGBAF linear):
//   Row 0 (v = 1/6): top_albedo.rgb (linear), lens_blend (a: 0 = natural biome, 1 = map lens)
//   Row 1 (v = 3/6): rim_glow.rgb (linear), rim_strength (a: 0..1; >0.75 adds subtle HDR glow)
//   Row 2 (v = 5/6): r = k_ratio (0..1), g = land_use (0 wild, 0.5 crops, 1 pasture), b = ruins (0/1), a = unused (1.0)
uniform sampler2D hex_data_tex : filter_nearest, repeat_disable;
uniform float water_level_y = 0.0;
uniform float snow_line_y = 0.64;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec2 v_local_xz;
varying vec2 v_hex_meta;
varying vec4 v_geom_attr;

const mat2 OCTAVE_ROT = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.54;
	for (int i = 0; i < 3; i++) {
		v += amp * smooth_noise(p);
		p = OCTAVE_ROT * p * 2.07 + vec2(13.7, -9.2);
		amp *= 0.48;
	}
	return v;
}

// sin()-stripe remapped to 0..1 that fades to its mean once its period nears pixel size (kills moire).
float aa_stripe(float phase, float freq, float px) {
	return mix(0.5, sin(phase) * 0.5 + 0.5, 1.0 - smoothstep(0.8, 2.5, freq * px));
}

vec3 cliff_base_for_biome(int biome_idx) {
	if (biome_idx == 0) {
		return vec3(0.145, 0.088, 0.048); // tropical_forest: mossy warm umber
	} else if (biome_idx == 1) {
		return vec3(0.245, 0.125, 0.052); // savanna: warm ochre earth
	} else if (biome_idx == 2) {
		return vec3(0.355, 0.122, 0.054); // arid_steppe: terracotta sandstone
	} else if (biome_idx == 3) {
		return vec3(0.115, 0.148, 0.195); // tundra: cold frost-slate
	} else if (biome_idx == 4) {
		return vec3(0.095, 0.102, 0.122); // high_mountain: darker alpine granite for snow contrast
	} else if (biome_idx == 5) {
		return vec3(0.410, 0.305, 0.155); // coastal_shallows: sandy limestone
	}
	return vec3(0.052, 0.105, 0.145); // ocean seabed rock
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_local_xz = UV;
	v_hex_meta = UV2;
	v_geom_attr = COLOR;
}

void fragment() {
	float px = length(fwidth(v_world_pos)); // world units per pixel, uniform control flow
	float hex_u = v_hex_meta.x;
	float surf_type = v_hex_meta.y; // 0.0 = top plateau, 0.5 = bevel rim, 1.0 = cliff skirt
	float sand_mask = v_geom_attr.r;
	float is_seabed = v_geom_attr.g;
	int biome_idx = int(round(v_geom_attr.b * 8.0));
	float cliff_attr = v_geom_attr.a;

	vec4 row_albedo = texture(hex_data_tex, vec2(hex_u, 0.1667));
	vec4 row_rim = texture(hex_data_tex, vec2(hex_u, 0.5000));
	vec4 row_meta = texture(hex_data_tex, vec2(hex_u, 0.8333));

	vec3 base_col = row_albedo.rgb;
	float lens_blend = row_albedo.a;
	float k_ratio = row_meta.r;
	float land_use = row_meta.g;
	float ruins_flag = row_meta.b;

	vec2 wp = v_world_pos.xz;
	float n_macro = fbm3(wp * 0.22);
	float n_mid = fbm3(wp * 1.35 + vec2(7.3, -4.1));
	float n_fine = smooth_noise(wp * 6.8 + vec2(-11.2, 5.9));
	float hex_radial = length(v_local_xz);

	vec3 w_norm = normalize(v_world_normal);
	float cliff_mask = clamp(max(cliff_attr, 1.0 - smoothstep(0.42, 0.78, w_norm.y)), 0.0, 1.0);
	float bevel_mask = smoothstep(0.18, 0.48, surf_type) * (1.0 - smoothstep(0.65, 0.92, surf_type));

	// 1. Painterly macro sunlight/meadow variation + micro surface grain
	vec3 macro_tint = mix(vec3(0.90, 0.93, 0.99), vec3(1.09, 1.05, 0.96), n_macro);
	vec3 top_col = base_col * mix(macro_tint, vec3(1.0), lens_blend * 0.60);
	float roughness = 0.86;
	float specular = 0.28;

	// 2. Biome-specific procedural world-space micro-textures (zero tiles, zero seams)
	float biome_tex_weight = (1.0 - lens_blend * 0.72) * (1.0 - cliff_mask);
	if (is_seabed > 0.5) {
		float shelf_t = smoothstep(-0.82, -0.06, v_world_pos.y);
		vec3 sand_bed = vec3(0.36, 0.31, 0.19);
		vec3 deep_bed = vec3(0.008, 0.036, 0.088);
		top_col = mix(deep_bed, sand_bed, shelf_t);
		float seabed_ripples = aa_stripe(wp.x * 5.2 + wp.y * 3.1 + n_mid * 4.2, 6.1, px);
		top_col *= mix(0.92, 1.10, seabed_ripples * 0.65 + n_fine * 0.35);
		roughness = 0.92;
	} else if (biome_tex_weight > 0.001) {
		if (biome_idx == 0) {
			// tropical_forest: rich dappled emerald canopy floor & mossy speckles
			float moss = smoothstep(0.32, 0.78, n_mid * 0.62 + n_fine * 0.38);
			top_col = mix(top_col * vec3(0.86, 0.93, 0.88), top_col * vec3(1.08, 1.09, 0.96), moss * biome_tex_weight);
			roughness = 0.88;
		} else if (biome_idx == 1) {
			// savanna: warm wind-swept golden-olive grass tufts
			float grass_wave = fbm3(vec2(wp.x * 2.2, wp.y * 1.1) + vec2(n_macro * 1.4, 0.0));
			top_col = mix(top_col * vec3(0.88, 0.87, 0.80), top_col * vec3(1.10, 1.07, 0.92), smoothstep(0.30, 0.74, grass_wave) * biome_tex_weight);
			roughness = 0.86;
		} else if (biome_idx == 2) {
			// arid_steppe: sculpted wind-blown desert sand ripples
			float dune_phase = dot(wp, vec2(0.84, 0.54)) * 13.5 + n_mid * 4.4;
			float ripple = aa_stripe(dune_phase, 13.5, px);
			vec3 ripple_tint = mix(vec3(0.86, 0.78, 0.69), vec3(1.10, 1.04, 0.92), ripple);
			top_col = mix(top_col, top_col * ripple_tint, 0.78 * biome_tex_weight);
			top_col *= mix(0.94, 1.06, n_fine);
			roughness = 0.82;
		} else if (biome_idx == 3) {
			// tundra: windswept frost-slate with crystalline snow drifts
			float frost_drift = smoothstep(0.44, 0.76, fbm3(vec2(wp.x * 1.4, wp.y * 2.4)));
			vec3 snow_lin = vec3(0.56, 0.63, 0.70);
			top_col = mix(top_col, snow_lin, frost_drift * 0.45 * biome_tex_weight);
			roughness = mix(0.84, 0.46, frost_drift * biome_tex_weight);
		} else if (biome_idx == 4) {
			// high_mountain: craggy dark-mid alpine granite + crisp snow caps on elevated upward faces
			float granite = mix(0.78, 1.16, n_fine * 0.55 + n_mid * 0.45);
			top_col *= mix(1.0, granite, biome_tex_weight);
			float elev_snow = smoothstep(snow_line_y + 0.06, snow_line_y + 0.36, v_world_pos.y + (n_mid - 0.5) * 0.32);
			float snow_mask = elev_snow * smoothstep(0.72, 0.94, w_norm.y) * (1.0 - lens_blend * 0.72);
			top_col = mix(top_col, vec3(0.66, 0.72, 0.79), snow_mask * 0.68);
			roughness = mix(0.88, 0.48, snow_mask);
		} else if (biome_idx == 5) {
			// coastal_shallows: turquoise-emerald marsh/shoal patches + sandy tidal bars
			float sandbar = smoothstep(0.45, 0.76, n_mid);
			vec3 warm_sand = vec3(0.46, 0.38, 0.22);
			top_col = mix(top_col, warm_sand, sandbar * 0.36 * biome_tex_weight);
			roughness = mix(0.55, 0.85, sandbar);
		}
	}

	// 3. Ecological drying when carrying capacity degrades (K / K_max < 0.65)
	if (is_seabed < 0.5 && lens_blend < 0.5) {
		float dry_t = clamp((0.65 - k_ratio) / 0.50, 0.0, 1.0);
		vec3 parched_col = vec3(0.32, 0.20, 0.10);
		float crack = smoothstep(0.55, 0.82, n_fine);
		top_col = mix(top_col, parched_col * mix(0.85, 1.10, crack), dry_t * 0.32 * (1.0 - cliff_mask));
		roughness = mix(roughness, 0.95, dry_t * 0.35);
	}

	// 4. Rural land use: carved crop row furrows & lush trimmed pastures
	if (is_seabed < 0.5 && cliff_mask < 0.5) {
		float interior = 1.0 - smoothstep(0.64, 0.80, hex_radial);
		if (land_use > 0.25 && land_use < 0.75) {
			// Crops: deterministic per-hex furrow angle + carved sunlit soil/wheat rows
			float angle = hash21(vec2(hex_u * 97.3, 4.17)) * 3.14159;
			vec2 f_dir = vec2(cos(angle), sin(angle));
			float ridge = aa_stripe(dot(v_local_xz, f_dir) * 34.0 + n_fine * 0.6, 34.0, px);
			vec3 soil_col = vec3(0.11, 0.062, 0.026);
			vec3 wheat_col = vec3(0.48, 0.36, 0.14);
			vec3 crop_col = mix(soil_col, wheat_col, smoothstep(0.18, 0.82, ridge));
			float crop_w = interior * (1.0 - lens_blend * 0.72);
			top_col = mix(top_col, crop_col, crop_w * 0.68);
			top_col *= mix(1.0, mix(0.88, 1.08, ridge), interior * lens_blend * 0.45);
		} else if (land_use >= 0.75) {
			// Pasture: lush manicured meadow with gentle clover speckles
			vec3 meadow_col = vec3(0.18, 0.33, 0.17) * mix(0.92, 1.10, n_fine);
			top_col = mix(top_col, meadow_col, interior * 0.46 * (1.0 - lens_blend * 0.72));
		}
	}

	// 5. Ruins scorched char patch
	if (ruins_flag > 0.5 && is_seabed < 0.5) {
		float char_mask = (1.0 - smoothstep(0.18, 0.72, hex_radial + (n_mid - 0.5) * 0.28)) * (1.0 - cliff_mask);
		vec3 char_col = vec3(0.055, 0.042, 0.035);
		top_col = mix(top_col, char_col, char_mask * mix(0.58, 0.25, lens_blend));
		roughness = mix(roughness, 0.96, char_mask);
	}

	// 6. Coastal warm beach sand on water-bordering land rims
	if (is_seabed < 0.5 && sand_mask > 0.01) {
		vec3 beach_sand = vec3(0.52, 0.43, 0.27) * mix(0.94, 1.06, n_fine);
		float shore_sand = clamp(sand_mask * (0.55 + 0.45 * bevel_mask), 0.0, 1.0) * (1.0 - lens_blend * 0.65);
		top_col = mix(top_col, beach_sand, shore_sand * 0.76);
	}

	// 7. Stratified geological cliff skirts (branch-gated to skip 2x fbm3 on flat top plateaus)
	vec3 final_col = top_col;
	if (cliff_mask > 0.001) {
		vec3 cliff_base = cliff_base_for_biome(biome_idx);
		float y_warped = v_world_pos.y + (n_mid - 0.5) * 0.24 + (n_macro - 0.5) * 0.14;
		float strata_noise = fbm3(vec2(y_warped * 4.8, (wp.x - wp.y) * 0.55));
		float strata_ledges = smoothstep(0.28, 0.72, aa_stripe(y_warped * 13.5 + strata_noise * 3.2, 13.5, px));
		float strata_fine = smoothstep(0.35, 0.75, aa_stripe(y_warped * 31.0 + n_fine * 2.2, 31.0, px));
		float crack_noise = fbm3(vec2((wp.x + wp.y) * 4.4, v_world_pos.y * 1.8));
		vec3 strata_dark = cliff_base * 0.52;
		vec3 strata_light = cliff_base * 1.32 + vec3(0.030, 0.024, 0.018);
		vec3 cliff_col = mix(strata_dark, strata_light, strata_noise * 0.45 + strata_ledges * 0.35 + strata_fine * 0.20);
		cliff_col *= mix(0.80, 1.12, crack_noise);
		if (sand_mask > 0.05 && v_world_pos.y < water_level_y + 0.28) {
			float low_sand = smoothstep(water_level_y + 0.28, water_level_y - 0.08, v_world_pos.y) * sand_mask;
			cliff_col = mix(cliff_col, vec3(0.44, 0.35, 0.20), low_sand * 0.56);
		}
		cliff_col = mix(cliff_col, base_col * 0.55, lens_blend * 0.16);
		final_col = mix(top_col, cliff_col, cliff_mask);
	}

	// 8. Tactile ceramic/wood diorama bevel highlight & groove AO
	float groove_ao = 1.0 - smoothstep(0.86, 1.00, hex_radial) * 0.21 * (1.0 - cliff_mask);
	float bevel_catch = bevel_mask * (1.0 - cliff_mask) * 0.05;
	final_col = final_col * groove_ao + vec3(bevel_catch) * final_col;

	// 9. Wet shoreline darkening & sheen right around water_level_y
	float wet_band = (1.0 - smoothstep(water_level_y - 0.05, water_level_y + 0.13, v_world_pos.y))
		* smoothstep(water_level_y - 0.45, water_level_y - 0.04, v_world_pos.y);
	if (is_seabed < 0.5) {
		final_col *= mix(1.0, 0.72, wet_band);
		roughness = mix(roughness, 0.34, wet_band);
	}

	// 10. Faction territory rim glow & highlighted lineage gold rim
	vec3 emissive = vec3(0.0);
	if (row_rim.a > 0.01 && is_seabed < 0.5 && cliff_mask < 0.55) {
		float rim_band = smoothstep(0.72, 0.86, hex_radial) * (1.0 - smoothstep(0.95, 1.01, hex_radial));
		float rim_w = rim_band * row_rim.a;
		final_col = mix(final_col, row_rim.rgb, clamp(rim_w * 0.85, 0.0, 0.92));
		float glow_boost = smoothstep(0.65, 1.0, row_rim.a) * 0.14 + 0.05;
		emissive = row_rim.rgb * rim_w * glow_boost;
	}

	ALBEDO = clamp(final_col, vec3(0.0), vec3(1.0));
	EMISSION = emissive;
	ROUGHNESS = mix(roughness, 0.92, cliff_mask);
	SPECULAR = mix(specular, 0.16, cliff_mask);
	METALLIC = 0.0;
}
