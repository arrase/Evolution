shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform vec4 shallow_color : source_color = vec4(0.145, 0.785, 0.760, 1.0); // luminous coastal turquoise
uniform vec4 mid_color : source_color = vec4(0.052, 0.375, 0.575, 1.0);     // rich cerulean
uniform vec4 deep_color : source_color = vec4(0.022, 0.130, 0.275, 1.0);    // deep sapphire ocean
uniform vec4 foam_color : source_color = vec4(0.960, 0.990, 1.000, 1.0);
uniform vec4 sky_reflect_color : source_color = vec4(0.58, 0.79, 0.92, 1.0);

uniform float wave_speed : hint_range(0.1, 3.0) = 0.85;
uniform float wave_height : hint_range(0.0, 0.10) = 0.024;
uniform float foam_depth_max : hint_range(0.1, 1.2) = 0.42;
uniform float caustic_strength : hint_range(0.0, 1.0) = 0.36;
uniform float water_level_y = 0.0;

varying vec3 v_world_pos;

const mat2 ROT_OCT = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));

// Smooth C2 gradient noise (zero rectangular/grid tiling artifacts)
vec2 grad2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	float a = fract((p3.x + p3.y) * p3.z) * 6.2831853;
	return vec2(cos(a), sin(a));
}

float perlin2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float n00 = dot(grad2(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
	float n10 = dot(grad2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float n01 = dot(grad2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float n11 = dot(grad2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(n00, n10, u.x), mix(n01, n11, u.x), u.y) * 0.5 + 0.5;
}

float water_fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	for (int i = 0; i < 4; i++) {
		v += amp * perlin2(p);
		p = ROT_OCT * p * 2.03 + vec2(17.1, -11.4);
		amp *= 0.48;
	}
	return v;
}

// Smooth organic underwater sunlit caustic web
float caustic_pattern(vec2 p, float t) {
	vec2 p1 = ROT_OCT * p * 1.45 + vec2(t * 0.28, -t * 0.19);
	vec2 p2 = p * 1.85 + vec2(-t * 0.22, t * 0.31);
	float c1 = abs(perlin2(p1) * 2.0 - 1.0);
	float c2 = abs(perlin2(p2) * 2.0 - 1.0);
	float web = 1.0 - min(c1, c2);
	return pow(clamp(web, 0.0, 1.0), 4.5);
}

// 4 non-orthogonal analytical Gerstner-like wave octaves (continuous in world XZ)
float sample_wave_height(vec2 xz, float t) {
	float h = 0.0;
	h += sin(dot(xz, vec2(0.84, 0.54)) * 0.72 + t * 1.35) * 0.42;
	h += sin(dot(xz, vec2(-0.41, 0.91)) * 1.13 - t * 1.05 + 1.4) * 0.28;
	h += sin(dot(xz, vec2(0.95, -0.31)) * 1.79 + t * 1.65 + 2.9) * 0.18;
	h += sin(dot(xz, vec2(-0.70, -0.71)) * 2.57 - t * 1.92 + 0.7) * 0.12;
	return h * wave_height;
}

void vertex() {
	vec3 world_base = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	float h = sample_wave_height(world_base.xz, t);
	VERTEX.y += h;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 wp = v_world_pos.xz;

	// 1. Reconstruct exact world-space seabed position behind this water pixel (Godot 4 Forward+ Vulkan NDC)
	float depth_raw = texture(depth_texture, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
	vec4 view_seabed = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_seabed.xyz /= view_seabed.w;
	vec4 world_seabed = INV_VIEW_MATRIX * vec4(view_seabed.xyz, 1.0);

	float ray_depth = max(0.0, (-view_seabed.z) - (-VERTEX.z));
	float vertical_depth = max(0.0, v_world_pos.y - world_seabed.y);
	// Blend vertical depth with a touch of ray depth so steep submerged cliffs also catch crisp shoreline foam
	float water_depth = min(vertical_depth, ray_depth * 0.85);
	float depth_eff = mix(vertical_depth, water_depth, 0.35);

	// 2. Smooth multi-octave world-space wave ripple normals (ZERO tiling)
	float eps = 0.08;
	vec2 uv_a = wp * 0.62 + vec2(t * 0.18, -t * 0.13);
	vec2 uv_b = (ROT_OCT * wp) * 1.15 + vec2(-t * 0.15, t * 0.21);
	float h_c = water_fbm(uv_a) * 0.62 + water_fbm(uv_b) * 0.38;
	float h_x = water_fbm(uv_a + vec2(eps, 0.0)) * 0.62 + water_fbm(uv_b + vec2(eps, 0.0)) * 0.38;
	float h_z = water_fbm(uv_a + vec2(0.0, eps)) * 0.62 + water_fbm(uv_b + vec2(0.0, eps)) * 0.38;

	// Analytical vertex swell slope combined with fine surface ripple slope
	float sw_x = (sample_wave_height(wp + vec2(0.18, 0.0), t) - sample_wave_height(wp - vec2(0.18, 0.0), t)) / 0.36;
	float sw_z = (sample_wave_height(wp + vec2(0.0, 0.18), t) - sample_wave_height(wp - vec2(0.0, 0.18), t)) / 0.36;
	float rip_x = (h_x - h_c) / eps * 0.14;
	float rip_z = (h_z - h_c) / eps * 0.14;
	vec3 world_norm = normalize(vec3(-(sw_x + rip_x), 1.0, -(sw_z + rip_z)));
	vec3 view_norm = normalize((VIEW_MATRIX * vec4(world_norm, 0.0)).xyz);

	// 3. Safe shore-clamped screen refraction (never refracts land pixels above the water)
	float shallow_vis = exp(-depth_eff * 2.4);
	vec2 refr_offset = world_norm.xz * (0.011 * clamp(depth_eff * 1.8, 0.0, 1.0) * shallow_vis);
	vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));
	float refr_depth_raw = texture(depth_texture, refr_uv).r;
	vec4 refr_view = INV_PROJECTION_MATRIX * vec4(refr_uv * 2.0 - 1.0, refr_depth_raw, 1.0);
	refr_view.xyz /= refr_view.w;
	vec4 refr_world = INV_VIEW_MATRIX * vec4(refr_view.xyz, 1.0);
	if (refr_world.y > v_world_pos.y - 0.01) {
		refr_uv = SCREEN_UV;
	}
	vec3 seabed_col = texture(screen_texture, refr_uv).rgb;

	// 4. Underwater sunlit caustics on shallow coastal shelves
	float caustic_mask = exp(-depth_eff * 1.95) * smoothstep(0.015, 0.10, depth_eff);
	float caustics = caustic_pattern(world_seabed.xz, t) * caustic_mask * caustic_strength;

	// 5. Beer-Lambert shallow turquoise -> cerulean -> deep sapphire absorption
	float t_shallow = 1.0 - exp(-depth_eff * 2.15);
	float t_deep = 1.0 - exp(-depth_eff * 1.25);
	vec3 water_body = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.06, 0.68, t_shallow));
	water_body = mix(water_body, deep_color.rgb, smoothstep(0.26, 0.92, t_deep));

	// Subtle sunlit open-ocean swell modulation (organic, non-repeating)
	float swell_sheen = smoothstep(0.40, 0.78, h_c);
	water_body = mix(water_body, water_body * 1.22 + vec3(0.008, 0.022, 0.036), swell_sheen * 0.30);

	// 6. Dynamic shoreline contact foam + crisp lapping animated surf rings
	float foam_noise = water_fbm(wp * 2.8 + vec2(t * 0.22, -t * 0.17));
	float foam_fine = perlin2(wp * 8.2 - vec2(t * 0.35, t * 0.25));
	// Crisp contact rim hugging every coastline hex
	float contact_edge = 1.0 - smoothstep(0.012, 0.085 + foam_noise * 0.065, depth_eff);
	// Animated lapping wave bands inside depth < foam_depth_max (0.42)
	float shore_zone = 1.0 - smoothstep(0.05, foam_depth_max, depth_eff);
	float lap_wave = sin(depth_eff * 28.0 - t * 2.6 + foam_noise * 5.4);
	float lap_foam = smoothstep(0.46, 0.82, lap_wave) * shore_zone * smoothstep(0.32, 0.68, foam_noise * 0.68 + foam_fine * 0.32);
	float foam_mask = clamp(max(contact_edge * 0.94, lap_foam * 0.84), 0.0, 1.0);

	// 7. Fresnel sky reflection + energy-conserving seabed transmission (no double-lighting)
	float fresnel = pow(1.0 - clamp(dot(view_norm, VIEW), 0.0, 1.0), 4.2);
	float seabed_transmit = exp(-depth_eff * 2.65) * 0.62 * (1.0 - foam_mask) * (1.0 - fresnel * 0.55);
	vec3 transmitted_seabed = (seabed_col * mix(vec3(1.0), shallow_color.rgb * 1.22, 0.45) + vec3(0.45, 0.90, 0.94) * caustics) * seabed_transmit;

	vec3 surface_albedo = mix(water_body, sky_reflect_color.rgb, fresnel * 0.30);
	surface_albedo *= (1.0 - seabed_transmit * 0.85);
	surface_albedo = mix(surface_albedo, foam_color.rgb, foam_mask);

	// Soft feathering right on the sub-millimeter waterline contact to eliminate jagged intersection lines
	float shore_alpha = clamp(smoothstep(0.0, 0.04, depth_eff) + foam_mask * 0.95, 0.0, 1.0);

	NORMAL = view_norm;
	ALBEDO = surface_albedo;
	EMISSION = transmitted_seabed;
	ROUGHNESS = mix(0.055, 0.62, foam_mask);
	SPECULAR = mix(0.82, 0.14, foam_mask);
	METALLIC = 0.02 * (1.0 - foam_mask);
	ALPHA = shore_alpha;
}
