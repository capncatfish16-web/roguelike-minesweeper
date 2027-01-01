shader_type canvas_item;
// Diagonal gilded/arcane foil shimmer for relic and shop cards (Balatro style).

uniform vec4 sheen_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform float hover_boost : hint_range(0.0, 1.0) = 0.0;
uniform float phase_offset = 0.0;

void fragment() {
	float t = TIME * 0.65 + phase_offset;
	float diag = UV.x * 0.85 + UV.y * 0.55;
	float band = smoothstep(0.14, 0.0, abs(fract(diag - t * 0.35) - 0.5));
	float secondary = smoothstep(0.22, 0.0, abs(fract(diag * 1.7 + t * 0.18) - 0.5)) * 0.35;
	float strength = (0.07 + hover_boost * 0.22) * (band + secondary);
	// Subtle corner highlight
	float rim = smoothstep(0.45, 0.72, length(UV - vec2(0.5))) * (0.04 + hover_boost * 0.10);
	COLOR = vec4(sheen_color.rgb, clamp(strength + rim, 0.0, 0.42));
}
