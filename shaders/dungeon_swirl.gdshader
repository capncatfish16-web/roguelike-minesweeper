shader_type canvas_item;
// Balatro-inspired hypnotic dungeon swirl backdrop.
// Smoothly shifts color palette per floor and in the warm Merchant Camp.

uniform vec4 color_1 : source_color = vec4(0.16, 0.11, 0.25, 1.0);
uniform vec4 color_2 : source_color = vec4(0.28, 0.15, 0.36, 1.0);
uniform vec4 color_3 : source_color = vec4(0.07, 0.05, 0.11, 1.0);
uniform float spin_speed = 0.22;
uniform float swirl_amount = 1.65;
uniform float contrast = 2.6;
uniform float pixel_filter = 360.0;

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float pixel_size = max(1.0, length(res) / pixel_filter);
	vec2 uv = (floor(FRAGCOORD.xy / pixel_size) * pixel_size - 0.5 * res) / length(res);
	float uv_len = length(uv);

	float t = TIME * spin_speed;
	float angle = atan(uv.y, uv.x) + t - 0.45 * swirl_amount * uv_len;
	vec2 mid = vec2(cos(angle), sin(angle)) * uv_len;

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
	// Soft dungeon torchlight vignette
	float vig = smoothstep(0.95, 0.15, uv_len * 1.15);
	col *= mix(0.62, 1.08, vig);
	COLOR = vec4(col, 1.0);
}
