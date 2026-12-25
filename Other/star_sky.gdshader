shader_type canvas_item;
render_mode unshaded;

uniform float sky_brightness : hint_range(0.0, 1.0, 0.01) = 1.0;


uniform vec4 sky_color : source_color = vec4(0.0784314, 0.0941176, 0.1803922, 1.0);
uniform sampler2D star_gradient : source_color, filter_linear, repeat_disable;
uniform int hidden_count = 0;
uniform vec4 hidden_stars[64];
uniform float sky_seed : hint_range(0, 999, 1) = 17.0;
uniform float density : hint_range(0, 2) = 1.0;
uniform float twinkle_speed : hint_range(0, 4) = 1.0;
uniform float twinkle_strength : hint_range(0, 1) = 0.55;
uniform float parallax : hint_range(0, 2) = 1.0;
uniform vec2 view_offset = vec2(0.0);

group_uniforms Nebula;
uniform int nebula_count : hint_range(0, 8, 1) = 3;
uniform float nebula_round_chance : hint_range(0, 1, 0.01) = 0.5;
uniform float nebula_motion_speed : hint_range(0.0, 5.0, 0.05) = 1.0;
uniform float nebula_motion_strength : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform bool nebula_random_position = true;
uniform int nebula_pixel_size : hint_range(1, 6, 1) = 2;
uniform vec2 nebula_center = vec2(298.0, 178.0);
uniform float nebula_star_chance : hint_range(0, 1, 0.01) = 0.42;
uniform float nebula_dust : hint_range(0, 1, 0.01) = 0.85;
uniform float nebula_dust_scale : hint_range(0.3, 3, 0.05) = 1.0;
uniform float nebula_core_strength : hint_range(0, 2, 0.01) = 0.9;
uniform float nebula_opacity : hint_range(0, 1, 0.01) = 0.72;
uniform float nebula_density : hint_range(0.0, 1.0, 0.01) = 0.45;
uniform float nebula_min_scale : hint_range(0.01, 2.0, 0.001) = 0.098;
uniform float nebula_max_scale : hint_range(0.01, 2.0, 0.001) = 0.173;
group_uniforms MilkyWay;
uniform bool galaxy_enabled = true;
uniform sampler2D galaxy_gradient : source_color, filter_linear, repeat_disable;
uniform vec2 galaxy_center = vec2(480.0, 190.0);
// Signed distance along the band from galaxy_center, in sky pixels.
uniform float galaxy_core_offset : hint_range(-1100, 1100, 1) = 0.0;
uniform float galaxy_falloff_radius : hint_range(50, 1800, 5) = 430.0;
uniform float galaxy_angle : hint_range(-180, 180, 1) = -28.0;
uniform float galaxy_width : hint_range(10, 800, 1) = 180.0;
uniform float galaxy_brightness : hint_range(0, 1, 0.01) = 0.45;
uniform float galaxy_dust : hint_range(0, 1, 0.01) = 0.65;
uniform float galaxy_star_density : hint_range(0, 1, 0.01) = 0.22;
group_uniforms;

vec3 random_cell(vec2 cell, float layer) {
	vec3 p = fract(vec3(cell, sky_seed + layer) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

float cloud_noise(vec2 pos) {
	vec2 cell = floor(pos);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(pos));
	float a = random_cell(cell, 7.0).x;
	float b = random_cell(cell + vec2(1.0, 0.0), 7.0).x;
	float c = random_cell(cell + vec2(0.0, 1.0), 7.0).x;
	float d = random_cell(cell + vec2(1.0), 7.0).x;
	return mix(mix(a, b, t.x), mix(c, d, t.x), t.y);
}

float gas_noise(vec2 p) {
	float value = 0.0;
	float weight = 0.56;
	for (int i = 0; i < 4; i++) {
		value += weight * cloud_noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + vec2(13.7, 8.3);
		weight *= 0.5;
	}
	return value;
}

// Integer arithmetic shared with StarSky's click lookup.
float star_random(int key) {
	int h = key & 65535;
	h = ((h ^ (h >> 7)) * 25173) & 65535;
	h = ((h ^ (h >> 9)) * 13849) & 65535;
	return float(h ^ (h >> 8)) / 65536.0;
}

// Match the per-cloud roll in StarSky._cloud_transforms.
bool rounded_nebula(int index) {
	int key = int(sky_seed) * 101 + 173 + index * 7919;
	return star_random(key + 10) < nebula_round_chance;
}

// The same envelope controls the gas and the interactive cluster in star_sky.gd.
vec2 nebula_coords(vec2 world, int index) {
	int base = int(sky_seed) * 101 + 173;
	int key = base + index * 7919;
	vec2 center = nebula_center;
	// Visit each of eight regions once, keeping existing clouds stable as count changes.
	if (nebula_random_position || index > 0) {
		int slot = (int(star_random(base + 81) * 8.0) + index * 5) % 8;
		vec2 rng = vec2(star_random(key), star_random(key + 1));
		center = vec2(slot % 4, slot / 4) * vec2(240.0, 270.0)
			+ vec2(56.0, 55.0) + floor(rng * vec2(128.0, 160.0));
	}
	vec2 d = world - center;
	float angle = star_random(key + 2) * 6.283185;
	vec2 axis = vec2(cos(angle), sin(angle));
	float scale = mix(min(nebula_min_scale, nebula_max_scale),
		max(nebula_min_scale, nebula_max_scale), star_random(key + 3));
	vec2 extent = vec2(360.0, 155.0 + 115.0 * star_random(key + 4));
	if (rounded_nebula(index)) {
		extent = vec2(290.0, 255.0 + 35.0 * star_random(key + 4));
	}
	return vec2(dot(d, axis), dot(d, vec2(-axis.y, axis.x))) / (extent * scale);
}

vec3 orion(vec3 sky, vec2 p, int index) {
	float envelope = 1.0 - smoothstep(0.12, 1.2, length(p));
	if (envelope <= 0.0) {
		return sky;
	}
	int key = int(sky_seed) * 101 + 173 + index * 7919;
	vec2 seed_offset = vec2(star_random(key + 5), star_random(key + 6)) * 47.0;
	vec2 field = p * 3.1 + seed_offset;
	vec2 warp = vec2(cloud_noise(field), cloud_noise(field + 23.0)) - 0.5;
	vec2 q = p + warp * 0.24;
	vec2 dust_flow = vec2(0.0);
	if (nebula_motion_speed > 0.0 && nebula_motion_strength > 0.0) {
		// Bend the local gas and dust fields without moving the cluster or its core.
		float t = TIME * nebula_motion_speed * (0.045 + 0.025 * star_random(key + 9));
		float amplitude = nebula_motion_strength * smoothstep(0.0, 0.38, length(p));
		vec2 phase = field + warp * 1.8;
		q += amplitude * 0.12 * sin(phase.yx + vec2(t, -0.83 * t));
		dust_flow = amplitude * 0.15 * cos(phase + vec2(-0.61 * t, 0.72 * t));
	}
	float gas = gas_noise(q * 5.0 + seed_offset);
	float r = length(p);
	// Curving ionization front and two spreading wings.
	float arc = q.y - (0.2 + 0.75 * star_random(key + 7)) * abs(q.x) + 0.15 + 0.32 * (gas - 0.5);
	bool rounded_cloud = rounded_nebula(index);
	if (rounded_cloud) {
		arc = length(q) - (0.28 + 0.18 * star_random(key + 7)) + 0.35 * (gas - 0.5);
	}
	float rim = exp(-abs(arc) * 24.0);
	float wings = exp(-abs(arc) * (rounded_cloud ? 3.0 : 4.5));
	float core = exp(-r * r * 28.0);
	float amount = clamp((0.36 + wings + rim * 0.55) * gas + core * 0.65, 0.0, 1.0);
	float hue = star_random(key + 8) * 0.46;
	vec4 tint = textureLod(galaxy_gradient, vec2(hue + amount * 0.54, 0.5), 0.0);
	vec4 core_tint = textureLod(galaxy_gradient, vec2(hue + 0.54, 0.5), 0.0);
	float opacity = envelope * nebula_opacity * min(1.0, nebula_density * 2.0);
	vec3 emission = tint.rgb * tint.a * amount * (0.65 + nebula_density);
	emission += core_tint.rgb * core_tint.a * nebula_core_strength * core * (0.45 + gas);
	// Foreground dust absorbs both the emission and the distant star field.
	vec2 dust_pos = q + dust_flow;
	float dust = gas_noise((dust_pos + warp * 0.12) * vec2(3.4, 6.7) / nebula_dust_scale + seed_offset + 17.0);
	float lane = abs(dust_pos.y + 0.29*dust_pos.x + 0.18 + 0.42*(dust - 0.5));
	float obscured = smoothstep(0.48, 0.69, dust + 0.32 * exp(-lane * 9.0));
	float absorption = nebula_dust * obscured * (1.0 - 0.8 * core);
	return mix(sky + emission * opacity, sky_color.rgb * 0.35, absorption * min(1.0, opacity * 2.2));
}

vec3 milky_way(vec3 sky, vec2 pixel) {
	vec2 world = pixel + round(view_offset * parallax * 0.008);
	float angle = radians(galaxy_angle);
	vec2 axis = vec2(cos(angle), sin(angle));
	vec2 p = world - galaxy_center;
	float x = dot(p, axis);
	float distance_ratio = (x - galaxy_core_offset) / max(galaxy_falloff_radius, 1.0);
	float richness = exp2(-distance_ratio * distance_ratio);
	float width = galaxy_width * mix(0.28, 1.0, richness);
	float y = dot(p, vec2(-axis.y, axis.x)) * 2.0 / max(width, 1.0);
	if (abs(y) > 1.25) {
		return sky;
	}
	vec2 uv = vec2(x / 115.0, y * 2.0);
	float wisps = cloud_noise(uv + vec2(31.0, 5.0)) - 0.5;
	float detail = cloud_noise(uv * 4.0) - 0.5;
	float d = y + wisps * 0.35 + detail * 0.12;
	float band = 1.0 - smoothstep(0.0, 1.0, abs(d));
	float dust = 1.0 - smoothstep(0.02, 0.24, abs(d + detail * 0.32));
	float glow = band * (0.78 + 0.38 * wisps + 0.32 * detail) * (1.0 - galaxy_dust * dust);
	float level = clamp(glow * richness, 0.0, 1.0);
	vec4 tint = textureLod(galaxy_gradient, vec2(level, 0.5), 0.0);
	vec3 speck = random_cell(world, 19.0);
	float sparkle = step(1.0 - band * richness * galaxy_star_density * 0.08, speck.x);
	vec3 light = tint.rgb * tint.a * level + textureLod(star_gradient, vec2(speck.z, 0.5), 0.0).rgb * sparkle * richness * (0.35 + speck.y);
	return min(vec3(1.0), sky + light * galaxy_brightness);
}

vec4 stars(vec2 pixel, float layer, float spacing, float chance, float depth) {
	float radius = layer == 3.0 ? 1.0 : layer;
	vec2 pos = pixel + floor(view_offset * depth * parallax + 0.5);
	vec2 cell = floor(pos / spacing);
	int key = int(cell.x)*1973 + int(cell.y)*9277 + int(sky_seed)*101 + int(layer)*3163;
	vec3 rng = vec3(star_random(key), star_random(key+1), star_random(key+2));
	// Keep rays inside their cell so adjacent cells need no sampling.
	vec2 center = vec2(radius) + floor(rng.xy * (spacing - 2.0 * radius));
	vec2 d = abs(mod(pos, spacing) - center);
	float distance_px = d.x + d.y;
	float light = 0.0;
	float probability = chance * density;
	if (distance_px > radius || min(d.x, d.y) != 0.0) {
		return vec4(0.0);
	}
	if (layer == 3.0) {
		float r = 1.2;
		for (int i = 0; i < nebula_count; i++) {
			r = min(r, length(nebula_coords(cell * spacing + center, i)));
		}
		probability = chance * (1.0 - smoothstep(0.12, 1.2, r));
	}
	if (rng.z < probability) {
		float phase = rng.x * 6.283185;
		float wave = sin(TIME * twinkle_speed * (0.55 + rng.y * 1.4) + phase);
		float level = floor((wave + 1.0) * 1.9999) / 3.0;
		float brightness = mix(1.0, level, twinkle_strength);
		light = brightness * (1.0 - 0.65 * distance_px / max(radius, 1.0));
		for (int i = 0; i < min(hidden_count, 64); i++) {
			vec4 entry = hidden_stars[i];
			if (entry.xyz == vec3(cell, layer)) {
				light *= entry.w;
			}
		}
		return vec4(textureLod(star_gradient, vec2(star_random(key+3), 0.5), 0.0).rgb, light);
	}
	return vec4(0.0);
}

// Per-flight data supplied by StarSky. Path packs distance, range, tail length and falloff.
group_uniforms MeteorRuntime;
uniform float meteor_opacity = 0.0;
uniform vec2 meteor_origin;
uniform vec2 meteor_direction;
uniform vec4 meteor_path;
uniform vec4 meteor_tint : source_color;
group_uniforms;

float meteor_light(vec2 pixel) {
	vec2 delta_px = pixel - meteor_origin;
	float along = dot(delta_px, meteor_direction);
	float across = abs(dot(delta_px, vec2(-meteor_direction.y, meteor_direction.x)));
	float behind = meteor_path.x - along;
	float fade = smoothstep(0.0, 16.0, along)
		* (1.0 - smoothstep(meteor_path.y - 48.0, meteor_path.y, along));
	float tail = pow(clamp(1.0 - behind / meteor_path.z, 0.0, 1.0), meteor_path.w);
	float head = 1.0 - step(2.2, length(vec2(across, behind)));
	float line = step(0.0, behind) * (1.0 - step(1.0, across));
	return fade * max(head, line * tail);
}

// ForegroundStars shares this material, using a red vertex color to select the pass.
vec4 foreground_stars(vec2 pixel) {
	vec4 mid = stars(pixel, 1.0, 64.0, 0.25, 0.07);
	vec4 close_star = stars(pixel, 2.0, 112.0, 0.25, 0.15);
	vec3 rgb = mix(mid.rgb * mid.a, close_star.rgb, close_star.a);
	float alpha = mix(mid.a, 1.0, close_star.a);
	if (meteor_opacity > 0.0) {
		float amount = meteor_opacity * meteor_light(pixel);
		rgb = mix(rgb, meteor_tint.rgb, amount);
		alpha = mix(alpha, 1.0, amount);
	}
	return vec4(rgb / max(alpha, 0.00001), alpha);
}

vec4 background_sky(vec2 pixel) {
	vec4 far_light = stars(pixel, 0.0, 32.0, 0.33, 0.025);
	vec3 sky = sky_color.rgb;
	if (galaxy_enabled && galaxy_brightness > 0.0) {
		sky = milky_way(sky, pixel);
	}
	vec3 light = mix(sky, far_light.rgb, far_light.a * 0.65);
	if (nebula_count > 0 && nebula_density > 0.0 && nebula_opacity > 0.0) {
		float block_size = float(nebula_pixel_size);
		vec2 sample_pixel = floor(pixel / block_size) * block_size + 0.5 * block_size;
		vec2 world = sample_pixel + floor(view_offset * parallax * 0.012 + 0.5);
		for (int i = 0; i < nebula_count; i++) {
			light = orion(light, nebula_coords(world, i), i);
		}
		if (nebula_star_chance > 0.0) {
			vec4 cluster = stars(pixel, 3.0, 32.0, nebula_star_chance, 0.012);
			light = mix(light, cluster.rgb, cluster.a);
		}
	}
	return vec4(light, 1.0);
}

void fragment() {
	vec2 pixel = floor(UV * vec2(960.0, 540.0));
	vec4 layer;
	if (COLOR.r > COLOR.g) {
		layer = foreground_stars(pixel);
	} else {
		layer = background_sky(pixel);
	}
	COLOR = vec4(layer.rgb * sky_brightness, layer.a);
}
