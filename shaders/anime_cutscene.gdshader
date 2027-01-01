shader_type canvas_item;

uniform float time_sec : hint_range(0.0, 1000.0) = 0.0;
uniform float warp_amp : hint_range(0.0, 0.02) = 0.0022;
uniform float chroma_shift : hint_range(0.0, 0.03) = 0.0;
uniform float impact_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_tint : source_color = vec4(1.0, 0.94, 0.78, 1.0);
uniform float vignette : hint_range(0.0, 1.0) = 0.36;
uniform float glow_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_tint : source_color = vec4(0.76, 0.45, 1.0, 1.0);

void fragment() {
	vec2 uv = UV;
	// Subtle living anime atmosphere warp (cape heatwave / cavern mist motion)
	float w1 = sin(uv.y * 14.0 + time_sec * 2.6) * warp_amp;
	float w2 = cos(uv.x * 11.0 - time_sec * 1.9) * warp_amp * 0.7;
	vec2 wuv = clamp(uv + vec2(w1, w2), vec2(0.002), vec2(0.998));

	// Chromatic impact aberration on anime sword strikes & violet lightning!
	vec4 col;
	if (chroma_shift > 0.0005) {
		float r = texture(TEXTURE, clamp(wuv + vec2(chroma_shift, 0.0), vec2(0.0), vec2(1.0))).r;
		float g = texture(TEXTURE, wuv).g;
		float b = texture(TEXTURE, clamp(wuv - vec2(chroma_shift, 0.0), vec2(0.0), vec2(1.0))).b;
		col = vec4(r, g, b, 1.0);
	} else {
		col = texture(TEXTURE, wuv);
	}

	// Highlight-weighted cel bloom pulse (makes fire, lightning, amethyst, lantern breathe!)
	float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	float hi = smoothstep(0.52, 0.95, luma);
	col.rgb += glow_tint.rgb * hi * glow_pulse * 0.42;

	// Dramatic anime impact frame flash
	col.rgb = mix(col.rgb, flash_tint.rgb, impact_flash * 0.82);

	// Soft cinematic edge vignette
	vec2 c = uv - vec2(0.5);
	float vig = smoothstep(0.32, 0.88, length(c) * 1.18);
	col.rgb *= (1.0 - vig * vignette);

	COLOR = col;
}
