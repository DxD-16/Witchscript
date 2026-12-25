shader_type canvas_item;

uniform sampler2D noise_tex : repeat_enable, filter_nearest;
uniform sampler2D gradient_tex : source_color, repeat_disable, filter_linear;
uniform float scroll_speed : hint_range(0.0, 5.0, 0.01) = 0.35;
uniform vec2 noise_scale = vec2(1.0, 1.0);
uniform float mix_amount : hint_range(0.0, 1.0, 0.01) = 0.75;
uniform int blend_mode : hint_range(0, 2) = 0;

uniform vec2 wave_origin = vec2(0.5, 0.5);
uniform vec2 wave_rect_size = vec2(1.0, 1.0);
uniform float wave_progress : hint_range(0.0, 1.0) = 1.0;
uniform float wave_opacity : hint_range(0.0, 1.0) = 0.0;
uniform float wave_width : hint_range(1.0, 100.0) = 8.0;

void fragment() {
	vec4 base_col = texture(TEXTURE, UV);
	vec2 scrolled_uv = vec2(UV.x * noise_scale.x, (UV.y + TIME * scroll_speed) * noise_scale.y);
	float noise_val = clamp(texture(noise_tex, scrolled_uv).r, 0.0, 1.0);
	vec3 grad_col = texture(gradient_tex, vec2(noise_val, 0.5)).rgb;

	vec3 combined_rgb;
	if (blend_mode == 1) {
		combined_rgb = base_col.rgb + grad_col * mix_amount;
	} else if (blend_mode == 2) {
		combined_rgb = base_col.rgb * mix(vec3(1.0), grad_col, mix_amount);
	} else {
		combined_rgb = mix(base_col.rgb, grad_col, mix_amount);
	}

	vec2 pixel_delta = (UV - wave_origin) * wave_rect_size;
	float distance_from_origin = length(pixel_delta);
	float max_radius = length(max(wave_origin, vec2(1.0) - wave_origin) * wave_rect_size);
	float radius = wave_progress * max_radius;
	float wave_alpha = smoothstep(radius - wave_width, radius, distance_from_origin)
		* (1.0 - smoothstep(radius, radius + wave_width, distance_from_origin));
	COLOR = vec4(grad_col, wave_alpha * wave_opacity);
}
