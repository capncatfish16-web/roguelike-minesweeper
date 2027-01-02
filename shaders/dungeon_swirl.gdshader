shader_type canvas_item;
// Balatro-inspired hypnotic dungeon swirl backdrop that REACTS dynamically to
// gameplay events: radial shockwave ripples, color flashes, and swirl surges!

uniform vec4 color_1 : source_color = vec4(0.16, 0.11, 0.25, 1.0);
uniform vec4 color_2 : source_color = vec4(0.28, 0.15, 0.36, 1.0);
uniform vec4 color_3 : source_color = vec4(0.07, 0.05, 0.11, 1.0);
uniform float spin_speed = 0.22;
uniform float swirl_amount = 1.65;
uniform float contrast = 2.6;
uniform float pixel_filter = 360.0;

// Reactive impact uniforms driven by gameplay ("BANG!" moments)
uniform vec4 pulse_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float pulse_strength : hint_range(0.0, 1.0) = 0.0;
uniform float shock_radius : hint_range(0.0, 1.5) = 0.0;
uniform float shock_strength : hint_range(0.0, 1.0) = 0.0;
uniform float swirl_phase = 0.0;
// Thermal Eco Mode: 1.0 switches to low-ALU animated torchlit vignette (skips swirl loop)
uniform float eco_mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (eco_mode > 0.5) {
		vec2 d = UV - vec2(0.5);
		float dist = length(d);
		float flicker = 0.5 + 0.5 * sin(TIME * 1.4 + swirl_phase * 0.5);
		float radial = smoothstep(0.92, 0.05, dist * 1.15);
		vec3 col = mix(color_3.rgb, mix(color_1.rgb, color_2.rgb, 0.35 + 0.20 * flicker), radial);
		col = mix(col, pulse_color.rgb, clamp(pulse_strength * 0.36, 0.0, 0.45));
		float ring = smoothstep(0.10, 0.0, abs(dist - shock_radius * 0.72));
		col += pulse_color.rgb * ring * shock_strength * 0.40;
		col *= mix(0.62, 1.10 + pulse_strength * 0.20, radial);
		COLOR = vec4(col, 1.0);
	} else {
		vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
		float pixel_size = max(1.0, length(res) / pixel_filter);
		vec2 uv = (floor(FRAGCOORD.xy / pixel_size) * pixel_size - 0.5 * res) / length(res);
		float uv_len = length(uv);

		// Expanding shockwave ring warps the swirling fluid outward!
		float ring_band = smoothstep(0.11, 0.0, abs(uv_len - shock_radius));
		float warp = ring_band * shock_strength * 0.06;
		vec2 warped_uv = uv * (1.0 + warp);
		float w_len = length(warped_uv);

		float t = TIME * spin_speed + swirl_phase;
		float angle = atan(warped_uv.y, warped_uv.x) + t - 0.45 * swirl_amount * w_len;
		vec2 mid = vec2(cos(angle), sin(angle)) * w_len;

		vec2 p = mid * 14.0;
		vec2 p2 = vec2(p.x + p.y);
		for (int i = 0; i < 4; i++) {
			p2 += sin(max(p.x, p.y)) + p;
			p += 0.5 * vec2(cos(5.112 + 0.35 * p2.y + t * 0.45), sin(p2.x - t * 0.45));
			p -= cos(p.x + p.y) - sin(p.x * 0.71 - p.y);
		}

		float c_res = min(2.0, max(0.0, length(p) * 0.032 * contrast));
		float c1p = max(0.0, 1.0 - contrast * abs(1.0 - c_res));
		float c2p = max(0.0, 1.0 - contrast * abs(c_res));
		float c3p = 1.0 - min(1.0, c1p + c2p);

		vec3 col = color_1.rgb * c1p + color_2.rgb * c2p + color_3.rgb * c3p;
		// Blend reactive event pulse + bright shockwave crest!
		col = mix(col, pulse_color.rgb, clamp(pulse_strength * 0.42, 0.0, 0.55));
		col += pulse_color.rgb * ring_band * shock_strength * 0.55;

		float vig = smoothstep(0.95, 0.15, uv_len * 1.15);
		col *= mix(0.60, 1.12 + pulse_strength * 0.25, vig);
		COLOR = vec4(col, 1.0);
	}
}
