shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
// Seamless 128x128 procedural tile: R = 0.5 + 0.5*dH/du, G = 0.5 + 0.5*dH/dv, B = H in [0, 1]
uniform sampler2D ripple_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

uniform vec4 shallow_color : source_color = vec4(0.175, 0.505, 0.520, 1.0); // calm coastal lagoon
uniform vec4 mid_color : source_color = vec4(0.068, 0.255, 0.405, 1.0);     // muted cerulean
uniform vec4 deep_color : source_color = vec4(0.028, 0.105, 0.215, 1.0);    // deep oceanic slate-blue
uniform vec4 foam_color : source_color = vec4(0.820, 0.895, 0.925, 1.0);
uniform vec4 sky_reflect_color : source_color = vec4(0.42, 0.60, 0.74, 1.0);

uniform float wave_speed : hint_range(0.1, 3.0) = 0.85;
uniform float wave_height : hint_range(0.0, 0.10) = 0.024;
uniform float foam_depth_max : hint_range(0.1, 1.2) = 0.30;
uniform float caustic_strength : hint_range(0.0, 1.0) = 0.24;

varying vec3 v_world_pos;
varying vec2 v_swell_slope;

const mat2 ROT_OCT = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
const mat2 ROT_OCT_T = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));

// sin()-stripe remapped to 0..1 that fades to its mean once its period nears pixel size (kills moire).
float aa_stripe(float phase, float freq, float px) {
	return mix(0.5, sin(phase) * 0.5 + 0.5, 1.0 - smoothstep(0.8, 2.5, freq * px));
}

void vertex() {
	vec3 world_base = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 xz = world_base.xz;
	float t = TIME * wave_speed;

	// 4 non-orthogonal analytical Gerstner-like wave octaves + exact analytical gradient
	const vec2 k1 = vec2(0.84, 0.54) * 0.72;
	const vec2 k2 = vec2(-0.41, 0.91) * 1.13;
	const vec2 k3 = vec2(0.95, -0.31) * 1.79;
	const vec2 k4 = vec2(-0.70, -0.71) * 2.57;

	float p1 = dot(xz, k1) + t * 1.35;
	float p2 = dot(xz, k2) - t * 1.05 + 1.4;
	float p3 = dot(xz, k3) + t * 1.65 + 2.9;
	float p4 = dot(xz, k4) - t * 1.92 + 0.7;

	float h = (sin(p1) * 0.42 + sin(p2) * 0.28 + sin(p3) * 0.18 + sin(p4) * 0.12) * wave_height;
	vec2 slope = (
		k1 * (cos(p1) * 0.42) +
		k2 * (cos(p2) * 0.28) +
		k3 * (cos(p3) * 0.18) +
		k4 * (cos(p4) * 0.12)
	) * wave_height;

	VERTEX.y += h;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_swell_slope = slope;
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
	float water_depth = min(vertical_depth, ray_depth * 0.85);
	float depth_eff = mix(vertical_depth, water_depth, 0.35);
	float lap_px = fwidth(depth_eff); // before the foam branch (uniform control flow)

	// 2. Dual-scrolling seamless ripple normal lookups transformed accurately into world XZ
	vec2 uv_a = wp * 0.155 + vec2(t * 0.045, -t * 0.032);
	vec2 uv_b = (ROT_OCT * wp) * 0.285 + vec2(-t * 0.038, t * 0.052);
	vec3 samp_a = texture(ripple_normal_tex, uv_a).rgb;
	vec3 samp_b = texture(ripple_normal_tex, uv_b).rgb;
	vec2 grad_a = samp_a.rg * 2.0 - 1.0;
	vec2 grad_b = ROT_OCT_T * (samp_b.rg * 2.0 - 1.0);
	vec2 rip_slope = (grad_a * 0.62 + grad_b * (0.38 * 1.35)) * 0.26;
	float h_c = samp_a.b * 0.62 + samp_b.b * 0.38;

	vec3 world_norm = normalize(vec3(-(v_swell_slope.x + rip_slope.x), 1.0, -(v_swell_slope.y + rip_slope.y)));
	vec3 view_norm = normalize((VIEW_MATRIX * vec4(world_norm, 0.0)).xyz);

	// 3. Safe shore-clamped screen refraction (skipped in deep ocean where seabed is invisible)
	float shallow_vis = exp(-depth_eff * 2.4);
	vec3 seabed_col = deep_color.rgb;
	if (shallow_vis > 0.02) {
		vec2 refr_offset = world_norm.xz * (0.011 * clamp(depth_eff * 1.8, 0.0, 1.0) * shallow_vis);
		vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));
		float refr_depth_raw = texture(depth_texture, refr_uv).r;
		vec4 refr_view = INV_PROJECTION_MATRIX * vec4(refr_uv * 2.0 - 1.0, refr_depth_raw, 1.0);
		refr_view.xyz /= refr_view.w;
		vec4 refr_world = INV_VIEW_MATRIX * vec4(refr_view.xyz, 1.0);
		if (refr_world.y > v_world_pos.y - 0.01) {
			refr_uv = SCREEN_UV;
		}
		seabed_col = texture(screen_texture, refr_uv).rgb;
	}

	// 4. Underwater sunlit caustics on shallow coastal shelves (branch-gated)
	float caustics = 0.0;
	float caustic_mask = exp(-depth_eff * 1.95) * smoothstep(0.015, 0.10, depth_eff);
	if (caustic_mask > 0.01) {
		vec2 sp = world_seabed.xz;
		float c1 = abs(texture(ripple_normal_tex, (ROT_OCT * sp) * 0.36 + vec2(t * 0.070, -t * 0.048)).b * 2.0 - 1.0);
		float c2 = abs(texture(ripple_normal_tex, sp * 0.46 + vec2(-t * 0.055, t * 0.078)).b * 2.0 - 1.0);
		float web = 1.0 - min(c1, c2);
		caustics = pow(clamp(web, 0.0, 1.0), 4.5) * caustic_mask * caustic_strength;
	}

	// 5. Beer-Lambert shallow turquoise -> cerulean -> deep sapphire absorption
	float t_shallow = 1.0 - exp(-depth_eff * 2.15);
	float t_deep = 1.0 - exp(-depth_eff * 1.25);
	vec3 water_body = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.06, 0.68, t_shallow));
	water_body = mix(water_body, deep_color.rgb, smoothstep(0.26, 0.92, t_deep));

	// Subtle sunlit open-ocean swell modulation
	float swell_sheen = smoothstep(0.40, 0.78, h_c);
	water_body = mix(water_body, water_body * 1.22 + vec3(0.008, 0.022, 0.036), swell_sheen * 0.30);

	// 6. Dynamic shoreline contact foam + crisp lapping animated surf rings (branch-gated)
	float foam_mask = 0.0;
	if (depth_eff < foam_depth_max + 0.15) {
		float foam_noise = texture(ripple_normal_tex, wp * 0.55 + vec2(t * 0.045, -t * 0.035)).b;
		float foam_fine = texture(ripple_normal_tex, wp * 1.65 - vec2(t * 0.070, t * 0.050)).b;
		float contact_edge = 1.0 - smoothstep(0.012, 0.085 + foam_noise * 0.065, depth_eff);
		float shore_zone = 1.0 - smoothstep(0.05, foam_depth_max, depth_eff);
		float lap_wave = aa_stripe(depth_eff * 28.0 - t * 2.6 + foam_noise * 5.4, 28.0, lap_px) * 2.0 - 1.0;
		float lap_foam = smoothstep(0.46, 0.82, lap_wave) * shore_zone * smoothstep(0.32, 0.68, foam_noise * 0.68 + foam_fine * 0.32);
		foam_mask = clamp(max(contact_edge * 0.78, lap_foam * 0.58), 0.0, 1.0);
	}

	// 7. Fresnel sky reflection + energy-conserving seabed transmission
	float fresnel = pow(1.0 - clamp(dot(view_norm, VIEW), 0.0, 1.0), 4.2);
	float seabed_transmit = exp(-depth_eff * 2.65) * 0.48 * (1.0 - foam_mask) * (1.0 - fresnel * 0.55);
	vec3 transmitted_seabed = (seabed_col * mix(vec3(1.0), shallow_color.rgb * 1.22, 0.45) + vec3(0.35, 0.72, 0.76) * caustics) * seabed_transmit;

	vec3 surface_albedo = mix(water_body, sky_reflect_color.rgb, fresnel * 0.30);
	surface_albedo *= (1.0 - seabed_transmit * 0.85);
	surface_albedo = mix(surface_albedo, foam_color.rgb, foam_mask);

	float shore_alpha = clamp(smoothstep(0.0, 0.04, depth_eff) + foam_mask * 0.95, 0.0, 1.0);

	NORMAL = view_norm;
	ALBEDO = surface_albedo;
	EMISSION = transmitted_seabed;
	ROUGHNESS = mix(0.055, 0.62, foam_mask);
	SPECULAR = mix(0.82, 0.14, foam_mask);
	METALLIC = 0.02 * (1.0 - foam_mask);
	ALPHA = shore_alpha;
}
