shader_type canvas_item;
// Subtle Balatro-inspired CRT scanlines + warm phosphor vignette overlay.
// Drawn gently so pixel art & minesweeper numbers stay razor-crisp.

uniform float scanline_strength : hint_range(0.0, 0.35) = 0.10;
uniform float vignette_strength : hint_range(0.0, 0.65) = 0.28;
uniform float enabled = 1.0;

void fragment() {
	if (enabled < 0.5) {
		COLOR = vec4(0.0);
	} else {
		// Subtle 3-pixel scanline cadence
		float scan = step(0.5, fract(FRAGCOORD.y / 3.0)) * scanline_strength;
		// Gentle tube vignette at the outer corners
		vec2 d = UV - vec2(0.5);
		float dist = dot(d, d) * 2.3;
		float vig = clamp(dist * vignette_strength, 0.0, 0.55);
		float alpha = clamp(scan + vig, 0.0, 0.65);
		COLOR = vec4(0.02, 0.01, 0.04, alpha);
	}
}
