shader_type canvas_item;
render_mode unshaded;

uniform vec2 planet_position = vec2(480.0, 270.0);
uniform float radius : hint_range(2, 360, 1) = 90.0;
uniform float parallax_depth : hint_range(0, 0.3, 0.001) = 0.04;
uniform vec2 view_offset = vec2(0.0);
uniform int moon_count : hint_range(0, 4, 1) = 0;

group_uniforms Surface;
uniform int planet_type : hint_enum("Banded", "Rocky", "Gas Giant", "Ocean", "Ice", "Volcanic") = 0;
uniform vec4 surface_color : source_color = vec4(0.41, 0.44, 0.60, 1.0);
uniform float tilt : hint_range(-180, 180, 1) = -18.0;
uniform float axis_pitch : hint_range(-90, 90, 1) = 14.5;
uniform float degrees_per_second : hint_range(0, 30, 0.1) = 2.0;
uniform int direction : hint_enum("Right", "Left") = 0;
uniform float rotation_offset : hint_range(0, 360, 1) = 0.0;
uniform float band_frequency : hint_range(1, 80, 1) = 24.0;
uniform float band_strength : hint_range(0, 1, 0.01) = 0.18;

group_uniforms Rocky;
uniform int terrain_seed : hint_range(0, 999, 1) = 17;
uniform float terrain_scale : hint_range(1, 16, 0.1) = 3.5;
uniform float relief_strength : hint_range(0, 2, 0.01) = 0.85;
uniform int crater_count : hint_range(0, 96, 1) = 36;
// Chord radii on the unit sphere, independent of screen resolution.
uniform float crater_min_radius : hint_range(0.01, 0.45, 0.01) = 0.06;
uniform float crater_max_radius : hint_range(0.01, 0.45, 0.01) = 0.21;
uniform float crater_depth : hint_range(0, 2, 0.01) = 1.0;

group_uniforms GasBands;
uniform int gas_seed : hint_range(0, 999, 1) = 37;
uniform int belt_count : hint_range(1, 24, 1) = 7;
uniform float belt_contrast : hint_range(0, 1, 0.01) = 0.76;
uniform float belt_variation : hint_range(0, 1, 0.01) = 0.55;
uniform float belt_softness : hint_range(0.01, 1, 0.01) = 0.48;
uniform vec4 belt_color : source_color = vec4(0.24, 0.19, 0.43, 1.0);
uniform vec4 zone_color : source_color = vec4(0.98, 0.77, 0.68, 1.0);

group_uniforms GasFlow;
uniform float wind_speed : hint_range(-15, 15, 0.1) = 1.8;
uniform float turbulence_scale : hint_range(1, 15, 0.1) = 4.0;
uniform float turbulence_strength : hint_range(0, 1, 0.01) = 0.42;
uniform float cloud_detail : hint_range(0, 1, 0.01) = 0.38;

group_uniforms GasStorms;
uniform int storm_count : hint_range(0, 12, 1) = 4;
uniform vec4 storm_color : source_color = vec4(0.94, 0.39, 0.31, 1.0);
uniform float storm_radius : hint_range(0.03, 0.45, 0.01) = 0.23;
uniform float storm_ratio : hint_range(0.2, 1, 0.01) = 0.57;
uniform float storm_latitude : hint_range(-75, 75, 1) = -18.0;
uniform float storm_longitude : hint_range(-180, 180, 1) = -20.0;
uniform float storm_spin : hint_range(-90, 90, 1) = 12.0;
uniform float storm_twist : hint_range(0, 8, 0.1) = 3.5;
uniform float storm_eye : hint_range(0, 0.6, 0.01) = 0.18;

group_uniforms Continents;
uniform int land_seed : hint_range(0, 999, 1) = 31;
uniform float land_scale : hint_range(0.5, 8, 0.05) = 1.65;
uniform float coastline_detail : hint_range(0, 1, 0.01) = 0.62;
uniform vec4 coast_color : source_color = vec4(0.95, 0.77, 0.54, 1.0);
uniform float coast_width : hint_range(0, 0.12, 0.001) = 0.018;
uniform vec4 lowland_color : source_color = vec4(0.29, 0.56, 0.41, 1.0);
uniform vec4 highland_color : source_color = vec4(0.72, 0.63, 0.57, 1.0);
uniform float highland_level : hint_range(0.01, 0.5, 0.01) = 0.17;

group_uniforms Ocean;
uniform float sea_level : hint_range(0, 1, 0.01) = 0.53;
uniform vec4 deep_water : source_color = vec4(0.09, 0.19, 0.46, 1.0);
uniform vec4 shallow_water : source_color = vec4(0.24, 0.75, 0.8, 1.0);
uniform float shelf_width : hint_range(0.001, 0.35, 0.001) = 0.095;
uniform float glint_strength : hint_range(0, 2, 0.01) = 0.5;
uniform float glint_sharpness : hint_range(4, 200, 1) = 54.0;

group_uniforms PolarCaps;
uniform bool ice_enabled = true;
uniform vec4 ice_color : source_color = vec4(0.85, 0.95, 1.0, 1.0);
uniform float north_cap : hint_range(0, 1, 0.01) = 0.14;
uniform float south_cap : hint_range(0, 1, 0.01) = 0.19;
uniform float ice_irregularity : hint_range(0, 0.4, 0.01) = 0.13;
uniform float ice_softness : hint_range(0.001, 0.1, 0.001) = 0.015;

group_uniforms OceanClouds;
uniform bool clouds_enabled = true;
uniform int cloud_seed : hint_range(0, 999, 1) = 71;
uniform vec4 cloud_color : source_color = vec4(1.0, 0.95, 0.96, 0.83);
uniform float cloud_coverage : hint_range(0, 1, 0.01) = 0.42;
uniform float cloud_scale : hint_range(0.5, 12, 0.1) = 3.5;
uniform float cloud_speed : hint_range(-30, 30, 0.1) = 3.0;
uniform float cloud_rotation_offset : hint_range(0, 360, 1) = 0.0;
uniform float cloud_warp : hint_range(0, 2, 0.01) = 0.65;
uniform float cloud_softness : hint_range(0.001, 0.2, 0.001) = 0.075;

group_uniforms Ice;
uniform int frost_seed : hint_range(0, 999, 1) = 58;
uniform vec3 glacier_color : source_color = vec3(0.46, 0.70, 0.89);
uniform vec3 snow_color : source_color = vec3(0.94, 0.98, 1.0);
uniform float snow_coverage : hint_range(0, 1, 0.01) = 0.52;
uniform float ice_plate_frequency : hint_range(1, 14, 0.1) = 3.8;
uniform float ice_warp : hint_range(0, 1, 0.01) = 0.16;
uniform float crack_width : hint_range(0, 0.2, 0.001) = 0.046;
uniform vec3 crack_color : source_color = vec3(0.04, 0.14, 0.32);
uniform vec3 crack_glow_color : source_color = vec3(0.19, 0.86, 1.0);
uniform float crack_glow : hint_range(0, 3, 0.01) = 0.49;
uniform float crack_pulse_speed : hint_range(0, 5, 0.05) = 0.65;
uniform float crack_pulse_strength : hint_range(0, 1, 0.01) = 0.32;

group_uniforms Volcanic;
uniform int volcano_seed : hint_range(0, 999, 1) = 92;
uniform vec3 basalt_color : source_color = vec3(0.16, 0.10, 0.16);
uniform vec3 ash_color : source_color = vec3(0.47, 0.27, 0.28);
uniform float crust_frequency : hint_range(1, 16, 0.1) = 5.0;
uniform float crust_warp : hint_range(0, 1, 0.01) = 0.32;
uniform float fissure_width : hint_range(0, 0.2, 0.001) = 0.042;
uniform float fissure_coverage : hint_range(0, 1, 0.01) = 0.52;
uniform vec3 fissure_color : source_color = vec3(1.0, 0.16, 0.035);
uniform float fissure_glow : hint_range(0, 3, 0.01) = 0.95;

group_uniforms Lava;
uniform vec3 lava_color : source_color = vec3(1.0, 0.36, 0.04);
uniform vec3 lava_core_color : source_color = vec3(1.0, 0.89, 0.45);
uniform float river_frequency : hint_range(0.5, 10, 0.1) = 2.3;
uniform float river_width : hint_range(0, 0.15, 0.001) = 0.036;
uniform float river_warp : hint_range(0, 2, 0.01) = 0.58;
uniform float lava_glow : hint_range(0, 3, 0.01) = 1.15;
uniform float lava_speed : hint_range(-5, 5, 0.05) = 0.55;
uniform float lava_variation : hint_range(0, 1, 0.01) = 0.55;

group_uniforms Lighting;
// Fraction of the projected disc in daylight. Angle is clockwise from screen right.
uniform float phase : hint_range(0, 1, 0.01) = 0.66;
uniform float light_angle : hint_range(-180, 180, 1) = -150.0;
uniform vec4 light_color : source_color = vec4(1.0);
uniform float light_intensity : hint_range(0, 3, 0.01) = 1.0;
uniform vec4 shadow_color : source_color = vec4(0.035, 0.04, 0.10, 1.0);
uniform float ambient : hint_range(0, 1, 0.01) = 0.1;
uniform float terminator_softness : hint_range(0.001, 0.5, 0.001) = 0.08;
uniform int shade_steps : hint_range(0, 32, 1) = 8;

group_uniforms Atmosphere;
uniform bool atmosphere_enabled = true;
uniform vec4 atmosphere_color : source_color = vec4(0.55, 0.72, 1.0, 1.0);
uniform float atmosphere_thickness : hint_range(0.01, 0.5, 0.01) = 0.12;
uniform float atmosphere_intensity : hint_range(0, 2, 0.01) = 0.55;
uniform float rim_power : hint_range(0.5, 8, 0.1) = 2.5;

group_uniforms Rings;
uniform bool rings = false;
uniform vec4 ring_color : source_color = vec4(0.62, 0.58, 0.8, 0.88);
uniform float ring_inner : hint_range(1, 3, 0.01) = 1.22;
uniform float ring_outer : hint_range(1, 4, 0.01) = 1.88;
uniform float ring_ratio : hint_range(0.01, 1, 0.01) = 0.25;

uniform float ring_tilt_offset : hint_range(-180, 180, 1) = 0.0;
uniform float ring_density : hint_range(0, 1, 0.01) = 0.9;
uniform int ring_bands : hint_range(1, 32, 1) = 6;
uniform float ring_contrast : hint_range(0, 1, 0.01) = 0.64;
uniform float ring_gap_center : hint_range(0, 1, 0.01) = 0.63;
uniform float ring_gap_width : hint_range(0, 0.9, 0.01) = 0.13;
uniform int ring_seed : hint_range(0, 999, 1) = 12;
uniform bool use_ring_gradient = false;
uniform sampler2D ring_gradient : source_color, filter_linear, repeat_disable;

group_uniforms RingDebris;
uniform float debris_density : hint_range(0, 1, 0.01) = 0.14;
uniform float debris_size : hint_range(0.5, 6, 0.1) = 1.2;
uniform float debris_speed : hint_range(-30, 30, 0.1) = 2.4;
uniform vec4 debris_color : source_color = vec4(0.94, 0.84, 0.73, 0.9);

group_uniforms Shadows;
uniform float ring_shadow : hint_range(0, 1, 0.01) = 0.52;
uniform float planet_shadow : hint_range(0, 1, 0.01) = 0.8;
uniform float moon_shadow : hint_range(0, 1, 0.01) = 0.68;
uniform float shadow_softness : hint_range(0.01, 0.5, 0.01) = 0.12;

group_uniforms Moon1;
uniform int moon_1_surface : hint_enum("Smooth", "Rocky", "Ice", "Volcanic") = 1;
uniform int moon_1_seed : hint_range(0, 999, 1) = 37;
uniform float moon_1_detail : hint_range(0, 1, 0.01) = 0.74;
uniform float moon_1_spin : hint_range(-60, 60, 0.1) = 4.0;
uniform float moon_1_glow : hint_range(0, 2, 0.01) = 0.38;
uniform vec3 moon_1_glow_color : source_color = vec3(1.0);
uniform float moon_1_rim : hint_range(0, 1, 0.01) = 0.12;
uniform float moon_1_radius : hint_range(1, 96, 1) = 16.0;
uniform vec4 moon_1_color : source_color = vec4(0.8745098, 0.8784314, 0.9098039, 1.0);
uniform float moon_1_orbit_radius : hint_range(1, 1200, 1) = 204.0;
uniform float moon_1_tilt : hint_range(-90, 90, 1) = -18.0;
uniform float moon_1_axis_ratio : hint_range(0.0, 1.0, 0.01) = 0.25;
uniform float moon_1_degrees_per_second : hint_range(-30, 30, 0.1) = 3.0;
uniform float moon_1_phase : hint_range(0, 360, 1) = 165.0;

group_uniforms Moon2;
uniform int moon_2_surface : hint_enum("Smooth", "Rocky", "Ice", "Volcanic") = 0;
uniform int moon_2_seed : hint_range(0, 999, 1) = 74;
uniform float moon_2_detail : hint_range(0, 1, 0.01) = 0.74;
uniform float moon_2_spin : hint_range(-60, 60, 0.1) = 4.0;
uniform float moon_2_glow : hint_range(0, 2, 0.01) = 0.38;
uniform vec3 moon_2_glow_color : source_color = vec3(1.0);
uniform float moon_2_rim : hint_range(0, 1, 0.01) = 0.12;
uniform float moon_2_radius : hint_range(1, 96, 1) = 6.0;
uniform vec4 moon_2_color : source_color = vec4(1.0000000, 0.7607843, 0.6313725, 1.0);
uniform float moon_2_orbit_radius : hint_range(1, 1200, 1) = 246.0;
uniform float moon_2_tilt : hint_range(-90, 90, 1) = 24.0;
uniform float moon_2_axis_ratio : hint_range(0.0, 1.0, 0.01) = 0.42;
uniform float moon_2_degrees_per_second : hint_range(-30, 30, 0.1) = -2.0;
uniform float moon_2_phase : hint_range(0, 360, 1) = 60.0;

group_uniforms Moon3;
uniform int moon_3_surface : hint_enum("Smooth", "Rocky", "Ice", "Volcanic") = 0;
uniform int moon_3_seed : hint_range(0, 999, 1) = 111;
uniform float moon_3_detail : hint_range(0, 1, 0.01) = 0.74;
uniform float moon_3_spin : hint_range(-60, 60, 0.1) = 4.0;
uniform float moon_3_glow : hint_range(0, 2, 0.01) = 0.38;
uniform vec3 moon_3_glow_color : source_color = vec3(1.0);
uniform float moon_3_rim : hint_range(0, 1, 0.01) = 0.12;
uniform float moon_3_radius : hint_range(1, 96, 1) = 12.0;
uniform vec4 moon_3_color : source_color = vec4(0.8745098, 0.8784314, 0.9098039, 1.0);
uniform float moon_3_orbit_radius : hint_range(1, 1200, 1) = 288.0;
uniform float moon_3_tilt : hint_range(-90, 90, 1) = -32.0;
uniform float moon_3_axis_ratio : hint_range(0.0, 1.0, 0.01) = 0.3;
uniform float moon_3_degrees_per_second : hint_range(-30, 30, 0.1) = 1.5;
uniform float moon_3_phase : hint_range(0, 360, 1) = 225.0;

group_uniforms Moon4;
uniform int moon_4_surface : hint_enum("Smooth", "Rocky", "Ice", "Volcanic") = 0;
uniform int moon_4_seed : hint_range(0, 999, 1) = 148;
uniform float moon_4_detail : hint_range(0, 1, 0.01) = 0.74;
uniform float moon_4_spin : hint_range(-60, 60, 0.1) = 4.0;
uniform float moon_4_glow : hint_range(0, 2, 0.01) = 0.38;
uniform vec3 moon_4_glow_color : source_color = vec3(1.0);
uniform float moon_4_rim : hint_range(0, 1, 0.01) = 0.12;
uniform float moon_4_radius : hint_range(1, 96, 1) = 8.0;
uniform vec4 moon_4_color : source_color = vec4(1.0000000, 0.7607843, 0.6313725, 1.0);
uniform float moon_4_orbit_radius : hint_range(1, 1200, 1) = 330.0;
uniform float moon_4_tilt : hint_range(-90, 90, 1) = 5.0;
uniform float moon_4_axis_ratio : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float moon_4_degrees_per_second : hint_range(-30, 30, 0.1) = 1.0;
uniform float moon_4_phase : hint_range(0, 360, 1) = 310.0;

group_uniforms;

vec3 sun_direction() {
	float z = 2.0 * phase - 1.0;
	float a = radians(light_angle);
	return vec3(vec2(cos(a), sin(a)) * sqrt(max(0.0, 1.0-z*z)), z);
}

// Straight alpha for transparent pixels outside the silhouette.
vec4 over(vec4 back, vec4 front) {
	float a = front.a + back.a * (1.0 - front.a);
	return vec4(mix(back.rgb * back.a, front.rgb, front.a) / max(a, 0.00001), a);
}

vec3 illuminate(vec3 albedo, vec3 n) {
	float incidence = dot(n, sun_direction());
	float day = smoothstep(-terminator_softness, terminator_softness, incidence);
	float diffuse = day * (0.24 + 0.76 * max(incidence, 0.0));
	if (shade_steps > 1) {
		float steps = float(shade_steps - 1);
		diffuse = round(diffuse * steps) / steps;
	}
	return mix(mix(shadow_color.rgb, albedo, ambient), albedo * light_color.rgb * light_intensity, diffuse);
}

vec3 rock_hash(vec3 point) {
	vec3 h = fract(point * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.xxy + h.yzz) * h.zyx);
}

// Trilinear value noise with analytic slope (xyz) and height (w).
vec4 rock_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 f = fract(point);
	vec3 t = f * f * (3.0 - 2.0 * f);
	vec4 field = vec4(0.0);
	for (int i = 0; i < 8; i++) {
		vec3 corner = vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		vec3 w = mix(1.0 - t, t, corner);
		vec3 slope = (2.0 * corner - 1.0) * w.yzx * w.zxy;
		field += rock_hash(cell + corner).x * vec4(slope, w.x * w.y * w.z);
	}
	field.xyz *= 6.0 * f * (1.0 - f);
	return field;
}

vec3 rocky_surface(vec3 point, mat3 to_view) {
	vec3 seed_offset = rock_hash(vec3(float(terrain_seed), 13.0, 7.0)) * 80.0;
	vec3 uvw = point * terrain_scale + seed_offset;
	vec4 coarse = rock_noise(uvw);
	vec4 fine = rock_noise(uvw * 2.7);
	vec3 slope = coarse.xyz * 0.24 + fine.xyz * 0.15;
	float tone = 0.65 + coarse.w * 0.45 + fine.w * 0.22;
	for (int i = 0; i < crater_count; i++) {
		vec3 rng = rock_hash(vec3(float(i + 1), float(terrain_seed), 41.0));
		float y = rng.x * 2.0 - 1.0;
		float angle = rng.y * 6.283185;
		vec2 equator = vec2(cos(angle), sin(angle)) * sqrt(max(0.0, 1.0 - y*y));
		vec3 delta = point - vec3(equator.x, y, equator.y);
		float size = mix(min(crater_min_radius, crater_max_radius),
			max(crater_min_radius, crater_max_radius), rng.z * rng.z);
		float d = length(delta) / size;
		if (d < 1.4) {
			float wall = smoothstep(0.25, 0.85, d) * (1.0 - smoothstep(0.85, 1.0, d));
			float lip = smoothstep(1.0, 1.08, d) * (1.0 - smoothstep(1.08, 1.4, d));
			slope += delta / max(d * size, 0.0001) * (wall - 0.65 * lip) * crater_depth;
			tone += 0.2 * (lip - 1.0 + smoothstep(0.6, 1.0, d));
		}
	}
	// Only the slope tangent to the sphere changes the surface normal.
	slope -= point * dot(point, slope);
	vec3 n = to_view * normalize(point - relief_strength * slope);
	vec3 lit = illuminate(surface_color.rgb * clamp(tone, 0.45, 1.25), n);
	float horizon = dot(to_view * point, sun_direction());
	return mix(mix(shadow_color.rgb, surface_color.rgb, ambient), lit,
		smoothstep(-terminator_softness, 0.0, horizon));
}

vec2 rotate_pair(vec2 v, float a) {
	return v * cos(a) + vec2(-v.y, v.x) * sin(a);
}

vec3 gas_surface(vec3 point) {
	vec3 shift = rock_hash(vec3(float(gas_seed), 31.0, 11.0)) * 37.0;
	vec3 flow = point;
	float storm_mask = 0.0;
	vec3 storm_paint = storm_color.rgb;
	// Work in each storm's tangent plane to avoid seams at the longitude wrap.
	for (int i = 0; i < storm_count; i++) {
		vec3 rng = rock_hash(vec3(float(gas_seed), float(i + 1), 73.0));
		float lat = i == 0 ? radians(storm_latitude) : (rng.x - 0.5) * 2.0;
		float lon = i == 0 ? radians(storm_longitude) : rng.y * 6.283185;
		float width = storm_radius * (i == 0 ? 1.0 : 0.3 + rng.z * 0.48);
		vec3 center = vec3(sin(lon)*cos(lat), -sin(lat), cos(lon)*cos(lat));
		if (dot(point, center) < 0.7) {
			continue;
		}
		vec3 east = vec3(cos(lon), 0.0, -sin(lon));
		vec3 south = cross(center, east);
		vec2 axes = width * vec2(1.0, storm_ratio);
		vec2 uv = vec2(dot(point, east), dot(point, south)) / axes;
		float d = length(uv);
		if (d >= 1.5) {
			continue;
		}
		float spin_sign = lat < 0.0 ? -1.0 : 1.0;
		float twist = spin_sign * storm_twist * (1.0 - smoothstep(0.0, 1.5, d));
		vec2 warped = rotate_pair(uv, twist);
		vec2 bend = (warped - uv) * axes;
		flow = normalize(flow + east * bend.x + south * bend.y);
		vec2 swirl = rotate_pair(warped, -spin_sign * radians(storm_spin) * TIME);
		float streak = rock_noise(vec3(swirl * 2.8, d * 3.0) + shift).w;
		float edge = d + (streak - 0.5) * 0.24;
		float mask = 1.0 - smoothstep(0.83, 1.14, edge);
		if (mask > storm_mask) {
			float eye = storm_eye > 0.0 ? 1.0 - smoothstep(storm_eye, storm_eye + 0.09, d) : 0.0;
			float rim = smoothstep(0.55, 0.93, edge);
			storm_paint = mix(storm_color.rgb, zone_color.rgb, rim * 0.85);
			storm_paint *= 0.76 + 0.48 * streak - 0.38 * eye;
			storm_mask = mask;
		}
	}
	// Counter-rotating cloud layers keep the texture from stretching over time.
	float drift = radians(wind_speed) * TIME;
	vec2 slow = rotate_pair(flow.xz, drift);
	vec2 fast = rotate_pair(flow.xz, -drift * 1.37);
	vec3 field = vec3(slow.x, flow.y * 1.8, slow.y) * turbulence_scale + shift;
	float eddy = rock_noise(field).w - 0.5;
	vec3 fine = vec3(fast.x, flow.y * 3.0, fast.y) * turbulence_scale * 2.1;
	float detail = rock_noise(fine + shift + eddy * 2.5).w - 0.5;
	float belt = (flow.y + turbulence_strength * (eddy + detail * 0.28) * 0.24)
		* float(belt_count) * 3.141593;
	belt += belt_variation * (sin(flow.y * 9.0 + shift.x) + sin(belt * 0.53 + shift.y));
	float zone = smoothstep(-belt_softness, belt_softness, sin(belt));
	vec3 gas = mix(surface_color.rgb, mix(belt_color.rgb, zone_color.rgb, zone), belt_contrast);
	gas *= 1.0 + cloud_detail * (detail + 0.45 * eddy);
	return mix(gas, storm_paint, storm_mask * storm_color.a);
}

// Sample continuous 3D fields on the sphere, including across the poles.
vec3 ocean_surface(vec3 point, vec3 n, vec3 cloud_point) {
	vec3 shift = rock_hash(vec3(float(land_seed), 19.0, 67.0)) * 53.0;
	vec3 field = point * land_scale + shift;
	float height = rock_noise(field).w;
	float detail = rock_noise(field * 2.3).w - 0.5;
	detail += 0.5 * (rock_noise(field * 5.1).w - 0.5);
	detail += 0.25 * (rock_noise(field * 10.3).w - 0.5);
	float elevation = clamp(height + coastline_detail * detail * 0.55, 0.001, 0.999) - sea_level;
	vec3 water = mix(shallow_water.rgb, deep_water.rgb, smoothstep(0.0, shelf_width, -elevation));
	vec3 land = mix(lowland_color.rgb, highland_color.rgb,
		smoothstep(highland_level * 0.45, highland_level, elevation));
	if (coast_width > 0.0) {
		land = mix(coast_color.rgb, land, smoothstep(0.0, coast_width, elevation));
	}
	float dry = step(0.0, elevation);
	float ice = 0.0;
	float cap = point.y < 0.0 ? north_cap : south_cap;
	if (ice_enabled && cap > 0.0) {
		float edge = abs(point.y) + cap - 1.0 + detail * ice_irregularity;
		ice = smoothstep(-ice_softness, ice_softness, edge) * ice_color.a;
	}
	vec3 albedo = mix(mix(water, land, dry), ice_color.rgb, ice);
	float cloud = 0.0;
	if (clouds_enabled && cloud_coverage > 0.0) {
		vec3 uvw = cloud_point * vec3(1.0, 1.65, 1.0) * cloud_scale
			+ rock_hash(vec3(5.0, float(cloud_seed), 11.0)) * 47.0;
		vec4 flow = rock_noise(uvw * 0.6);
		uvw += vec3(flow.y, -flow.x, flow.z) * cloud_warp;
		float vapor = 0.72 * rock_noise(uvw).w + 0.28 * rock_noise(uvw * 2.8).w;
		float threshold = mix(1.2, -0.2, cloud_coverage);
		cloud = smoothstep(threshold - cloud_softness, threshold + cloud_softness, vapor) * cloud_color.a;
	}
	vec3 lit = illuminate(mix(albedo, cloud_color.rgb, cloud), n);
	vec3 sun = sun_direction();
	float reflection = max(0.0, reflect(-sun, n).z);
	float glint = pow(reflection, glint_sharpness) * smoothstep(0.0, 0.18, dot(n, sun));
	return lit + light_color.rgb * light_intensity * glint * glint_strength
		* (1.0 - dry) * (1.0 - ice) * (1.0 - cloud);
}

// The gap between the two closest 3D Voronoi sites vanishes at a plate boundary.
float plate_gap(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	vec2 closest = vec2(10.0);
	for (int i = 0; i < 27; i++) {
		vec3 neighbor = vec3(float(i % 3), float((i / 3) % 3), float(i / 9)) - 1.0;
		vec3 delta = neighbor + 0.15 + 0.7 * rock_hash(cell + neighbor) - f;
		float d = dot(delta, delta);
		closest = vec2(min(closest.x, d), min(closest.y, max(closest.x, d)));
	}
	return sqrt(closest.y) - sqrt(closest.x);
}

float seam_mask(float gap, float width) {
	return width > 0.0 ? 1.0 - smoothstep(0.12, 1.0, gap / max(width, 0.0001)) : 0.0;
}

vec3 frozen_surface(vec3 point, vec3 n) {
	vec3 shift = rock_hash(vec3(17.0, float(frost_seed), 5.0)) * 53.0;
	vec3 field = point * ice_plate_frequency + shift;
	vec4 frost = rock_noise(field * 0.73);
	float grain = rock_noise(field * 3.2).w;
	float snow = smoothstep(0.8, 1.2, frost.w * 0.7 + grain * 0.3 + snow_coverage * 1.4 - 0.2);
	vec3 ice = mix(glacier_color, snow_color, snow);
	float gap = plate_gap(field + ice_warp * frost.xyz);
	float width = crack_width * (0.55 + grain);
	float crack = seam_mask(gap, width);
	float halo = seam_mask(gap, width * 2.6);
	vec3 lit = illuminate(mix(ice, crack_color, halo), n);
	float pulse = 1.0;
	if (crack_pulse_speed > 0.0) {
		pulse += crack_pulse_strength * sin(TIME * crack_pulse_speed + frost.w * 6.28);
	}
	return lit + crack_glow_color * crack_glow * pulse * (0.8 * crack + 0.2 * halo);
}

vec3 volcanic_surface(vec3 point, vec3 n) {
	vec3 shift = rock_hash(vec3(29.0, 7.0, float(volcano_seed))) * 53.0;
	vec3 field = point * crust_frequency + shift;
	vec4 crust = rock_noise(field * 0.7);
	float ash = rock_noise(field * 2.3).w;
	vec3 rock = mix(basalt_color, ash_color, smoothstep(0.32, 0.84, ash * 0.4 + crust.w * 0.6));
	float gap = plate_gap(field + crust_warp * crust.xyz);
	float active_rock = smoothstep(0.8, 1.2, crust.w + fissure_coverage * 1.4 - 0.2);
	float cracks = seam_mask(gap, fissure_width) + 0.21 * seam_mask(gap, fissure_width * 3.0);
	vec3 glow = fissure_color * fissure_glow * cracks * active_rock;

	// Keep the river bed fixed to the rotating crust. Only heat moves along it.
	vec3 river = point * river_frequency + shift;
	river += river_warp * rock_noise(river * 1.65).xyz;
	float bank = abs(rock_noise(river).w - 0.5);
	float width = river_width * (0.42 + ash);
	float channel = seam_mask(bank, width);
	float heat = 0.5 + 0.5 * sin(rock_noise(river * 1.8).w * 12.0 - TIME * lava_speed);
	float flow = mix(1.0, heat, lava_variation);
	vec3 molten = mix(lava_color, lava_core_color, seam_mask(bank, width * 0.55) * flow);
	glow += lava_glow * (molten * channel * flow + lava_color * 0.22 * seam_mask(bank, width * 2.8));
	return illuminate(rock, n) + glow;
}

vec4 draw_planet(vec2 offset) {
	vec2 p = offset / radius;
	float r = length(p);
	if (r > 1.0 + atmosphere_thickness) {
		return vec4(0.0);
	}
	float a = radians(tilt);
	vec2 axis = vec2(cos(a), sin(a));
	vec2 local = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	float z = sqrt(max(0.0, 1.0 - dot(p, p)));
	vec4 disc = vec4(0.0);
	if (r <= 1.0) {
		// Inverse orthographic projection followed by axial tilt and spin in 3D.
		float pitch = radians(axis_pitch);
		vec2 pole = vec2(cos(pitch), sin(pitch));
		float latitude = dot(vec2(local.y, z), pole);
		float depth = dot(vec2(local.y, z), vec2(-pole.y, pole.x));
		float spin = radians(rotation_offset + TIME * degrees_per_second * (direction == 0 ? 1.0 : -1.0));
		float x = local.x * cos(spin) - depth * sin(spin);
		vec3 point = vec3(x, latitude, local.x * sin(spin) + depth * cos(spin));
		if (planet_type == 1) {
			vec3 east = vec3(axis, 0.0);
			vec2 down = vec2(-axis.y, axis.x);
			vec3 north = vec3(down * pole.x, pole.y);
			vec3 front = vec3(-down * pole.y, pole.x);
			mat3 to_view = mat3(east * cos(spin) - front * sin(spin), north,
				east * sin(spin) + front * cos(spin));
			disc = vec4(rocky_surface(point, to_view), surface_color.a);
		} else if (planet_type == 2) {
			disc = vec4(illuminate(gas_surface(point), vec3(p, z)), surface_color.a);
		} else if (planet_type == 3) {
			vec2 clouds = rotate_pair(vec2(local.x, depth), radians(cloud_rotation_offset + TIME * cloud_speed));
			vec3 cloud_point = vec3(clouds.x, latitude, clouds.y);
			disc = vec4(ocean_surface(point, vec3(p, z), cloud_point), surface_color.a);
		} else if (planet_type == 4) {
			disc = vec4(frozen_surface(point, vec3(p, z)), surface_color.a);
		} else if (planet_type == 5) {
			disc = vec4(volcanic_surface(point, vec3(p, z)), surface_color.a);
		} else {
			float bands = sin(latitude * band_frequency + 0.6 * sin(x * 7.0));
			vec3 albedo = surface_color.rgb * (1.0 - band_strength * smoothstep(-0.3, 0.3, bands));
			disc = vec4(illuminate(albedo, vec3(p, z)), surface_color.a);
		}
	}
	if (atmosphere_enabled) {
		float facing = dot(p / max(r, 0.001), sun_direction().xy);
		float scatter = 0.15 + 0.85 * smoothstep(-0.6, 0.9, facing);
		float glow = clamp(scatter * atmosphere_intensity * atmosphere_color.a, 0.0, 1.0);
		if (r <= 1.0) {
			disc.rgb = mix(disc.rgb, atmosphere_color.rgb, glow * pow(1.0 - z, rim_power));
		} else {
			float falloff = 1.0 - smoothstep(1.0, 1.0 + atmosphere_thickness, r);
			disc = vec4(atmosphere_color.rgb, glow * falloff * falloff * surface_color.a);
		}
	}
	return disc;
}

// Project the orbit onto an ellipse. Z selects draw order.
vec3 moon_position(float orbit, float orbit_tilt, float ratio, float speed, float orbit_phase) {
	float angle = radians(orbit_phase + TIME * speed);
	vec2 axis = vec2(cos(radians(orbit_tilt)), sin(radians(orbit_tilt)));
	vec2 pos = axis * cos(angle) + vec2(-axis.y, axis.x) * (ratio * sin(angle));
	return vec3(round(pos * orbit), orbit * sqrt(max(0.0, 1.0 - ratio * ratio)) * sin(angle));
}


// Trace a ray toward the sun. Positions and radii are in sky pixels.
float eclipse(vec3 delta, float body_radius) {
	float along = dot(delta, sun_direction());
	if (along >= 0.0) {
		return 0.0;
	}
	float d = length(delta - along * sun_direction()) / body_radius;
	return 1.0 - smoothstep(1.0 - shadow_softness, 1.0 + shadow_softness, d);
}

vec4 ring_profile(float radial) {
	float u = (radial - ring_inner) / max(0.001, ring_outer - ring_inner);
	if (u < 0.0 || u > 1.0 || abs(u - ring_gap_center) < ring_gap_width * 0.5) {
		return vec4(0.0);
	}
	vec4 tint = ring_color;
	if (use_ring_gradient) {
		tint = textureLod(ring_gradient, vec2(u, 0.5), 0.0);
		tint.a *= ring_color.a;
	}
	float bands = u * float(ring_bands) * 6.283185 + float(ring_seed);
	float grain = 0.5 + 0.34 * cos(bands) + 0.16 * sin(bands * 2.37);
	float density = mix(1.0, grain, ring_contrast);
	return vec4(tint.rgb * (0.65 + 0.35 * density), tint.a * density * ring_density);
}

vec4 ring_layer(vec2 plane, vec3 location) {
	vec4 paint = ring_profile(length(plane));
	if (paint.a <= 0.0) {
		return paint;
	}
	if (debris_density > 0.0) {
		vec2 field = rotate_pair(plane * radius, -radians(TIME * debris_speed)) / (debris_size * 4.0);
		vec3 rng = rock_hash(vec3(floor(field), float(ring_seed)));
		if (rng.z < debris_density && length(fract(field) - 0.25 - rng.xy * 0.5) < 0.22) {
			paint = over(paint, vec4(debris_color.rgb, debris_color.a * ring_density));
		}
	}
	paint.rgb *= 1.0 - planet_shadow * eclipse(location, radius);
	return paint;
}

float ring_occlusion(vec3 pos, vec3 plane_normal) {
	float incidence = dot(plane_normal, sun_direction());
	if (abs(incidence) < 0.001 || ring_shadow == 0.0) {
		return 0.0;
	}
	float t = -dot(plane_normal, pos) / incidence;
	if (t <= 0.0) {
		return 0.0;
	}
	return ring_shadow * ring_profile(length(pos + t * sun_direction()) / radius).a;
}

vec4 moon_layer(vec3 n, vec3 pos, vec4 tint, int kind, int seed_value,
		float detail, float spin, vec3 glow, float rim) {
	vec3 albedo = tint.rgb;
	vec3 emission = vec3(0.0);
	if (kind != 0 && detail > 0.0) {
		vec2 xz = rotate_pair(n.xz, radians(TIME * spin));
		vec3 field = vec3(xz.x, n.y, xz.y) * 2.3 + rock_hash(vec3(float(seed_value), 23.0, 3.0)) * 32.0;
		vec4 mineral = rock_noise(field);
		float gap = plate_gap(field + mineral.xyz * 0.13);
		if (kind == 1) {
			float pit = 1.0 - smoothstep(0.34, 0.45, mineral.w);
			albedo *= 1.0 + detail * (0.38 * gap - 0.58 * pit - 0.1);
		} else {
			float seam = seam_mask(gap, 0.115);
			vec3 light_tint = kind == 2 ? crack_glow_color : lava_color;
			albedo *= 1.0 - detail * (0.55 * seam + 0.4 * mineral.w);
			emission = light_tint * glow * seam * detail;
		}
	}
	vec3 lit = illuminate(albedo, n) * (1.0 - planet_shadow * eclipse(pos, radius));
	lit += emission + tint.rgb * rim * pow(1.0 - n.z, 2.0);
	return vec4(lit, tint.a);
}

void fragment() {
	vec2 offset = floor(UV * vec2(960.0, 540.0)) - round(planet_position - view_offset * parallax_depth);
	vec4 disc = draw_planet(offset);
	vec3 pos = vec3(offset, sqrt(max(0.0, radius * radius - dot(offset, offset))));
	vec4 ring = vec4(0.0);
	float ring_z = 0.0;
	if (rings && ring_outer > ring_inner && length(offset) <= radius * ring_outer) {
		float a = radians(tilt + ring_tilt_offset);
		vec2 axis = vec2(cos(a), sin(a));
		vec2 down = vec2(-axis.y, axis.x);
		float rise = sqrt(max(0.0, 1.0 - ring_ratio * ring_ratio));
		vec2 plane = vec2(dot(offset, axis), dot(offset, down) / ring_ratio);
		ring_z = plane.y * rise;
		ring = ring_layer(plane / radius, vec3(offset, ring_z));
		if (disc.a > 0.0) {
			disc.rgb *= 1.0 - ring_occlusion(pos, vec3(-down * rise, ring_ratio));
		}
	}
	float nearest = -4096.0;
	vec4 satellite = vec4(0.0);
	float shade = 0.0;
	if (moon_count >= 1 && moon_1_color.a > 0.0) {
		vec3 center = moon_position(moon_1_orbit_radius, moon_1_tilt, moon_1_axis_ratio,
			moon_1_degrees_per_second, moon_1_phase);
		if (disc.a > 0.0 && moon_shadow > 0.0) {
			shade = max(shade, eclipse(pos - center, moon_1_radius) * moon_1_color.a);
		}
		vec2 p = (offset - center.xy) / moon_1_radius;
		if (dot(p, p) <= 1.0) {
			vec3 n = vec3(p, sqrt(max(0.0, 1.0 - dot(p, p))));
			vec3 hit = center + n * moon_1_radius;
			if (hit.z > nearest) {
				nearest = hit.z;
				satellite = moon_layer(n, hit, moon_1_color, moon_1_surface, moon_1_seed,
					moon_1_detail, moon_1_spin, moon_1_glow * moon_1_glow_color, moon_1_rim);
			}
		}
	}
	if (moon_count >= 2 && moon_2_color.a > 0.0) {
		vec3 center = moon_position(moon_2_orbit_radius, moon_2_tilt, moon_2_axis_ratio,
			moon_2_degrees_per_second, moon_2_phase);
		if (disc.a > 0.0 && moon_shadow > 0.0) {
			shade = max(shade, eclipse(pos - center, moon_2_radius) * moon_2_color.a);
		}
		vec2 p = (offset - center.xy) / moon_2_radius;
		if (dot(p, p) <= 1.0) {
			vec3 n = vec3(p, sqrt(max(0.0, 1.0 - dot(p, p))));
			vec3 hit = center + n * moon_2_radius;
			if (hit.z > nearest) {
				nearest = hit.z;
				satellite = moon_layer(n, hit, moon_2_color, moon_2_surface, moon_2_seed,
					moon_2_detail, moon_2_spin, moon_2_glow * moon_2_glow_color, moon_2_rim);
			}
		}
	}
	if (moon_count >= 3 && moon_3_color.a > 0.0) {
		vec3 center = moon_position(moon_3_orbit_radius, moon_3_tilt, moon_3_axis_ratio,
			moon_3_degrees_per_second, moon_3_phase);
		if (disc.a > 0.0 && moon_shadow > 0.0) {
			shade = max(shade, eclipse(pos - center, moon_3_radius) * moon_3_color.a);
		}
		vec2 p = (offset - center.xy) / moon_3_radius;
		if (dot(p, p) <= 1.0) {
			vec3 n = vec3(p, sqrt(max(0.0, 1.0 - dot(p, p))));
			vec3 hit = center + n * moon_3_radius;
			if (hit.z > nearest) {
				nearest = hit.z;
				satellite = moon_layer(n, hit, moon_3_color, moon_3_surface, moon_3_seed,
					moon_3_detail, moon_3_spin, moon_3_glow * moon_3_glow_color, moon_3_rim);
			}
		}
	}
	if (moon_count >= 4 && moon_4_color.a > 0.0) {
		vec3 center = moon_position(moon_4_orbit_radius, moon_4_tilt, moon_4_axis_ratio,
			moon_4_degrees_per_second, moon_4_phase);
		if (disc.a > 0.0 && moon_shadow > 0.0) {
			shade = max(shade, eclipse(pos - center, moon_4_radius) * moon_4_color.a);
		}
		vec2 p = (offset - center.xy) / moon_4_radius;
		if (dot(p, p) <= 1.0) {
			vec3 n = vec3(p, sqrt(max(0.0, 1.0 - dot(p, p))));
			vec3 hit = center + n * moon_4_radius;
			if (hit.z > nearest) {
				nearest = hit.z;
				satellite = moon_layer(n, hit, moon_4_color, moon_4_surface, moon_4_seed,
					moon_4_detail, moon_4_spin, moon_4_glow * moon_4_glow_color, moon_4_rim);
			}
		}
	}
	disc.rgb *= 1.0 - moon_shadow * shade;
	vec4 result;
	if (nearest < min(pos.z, ring_z)) {
		result = ring_z > pos.z ? over(over(satellite, disc), ring) : over(over(satellite, ring), disc);
	} else if (nearest > max(pos.z, ring_z)) {
		result = ring_z > pos.z ? over(over(disc, ring), satellite) : over(over(ring, disc), satellite);
	} else {
		result = ring_z > pos.z ? over(over(disc, satellite), ring) : over(over(ring, satellite), disc);
	}
	COLOR = result * COLOR;
}
