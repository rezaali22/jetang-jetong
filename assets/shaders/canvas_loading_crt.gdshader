// canvas_loading_crt — Jetang Jetong loading screen.
// Purpose: the prototype's .ld-crt overlay: dark scanlines (2 of every 4
// design px), a vignette from 58% out to the corners, and a faint flicker.
// Target: Mobile renderer (also Compatibility), Android phones. Budget: no
// texture reads, no branches, on a single full-screen rect.
shader_type canvas_item;

// Design px per scanline period (2 dark + 2 clear).
const float LINE_PERIOD = 4.0;
const float LINE_DARK = 2.0;

group_uniforms scanlines;
// Screen px per design px; LoadingScreen sets it when the window resizes.
uniform float design_scale : hint_range(0.1, 8.0) = 1.0;
uniform float line_alpha : hint_range(0.0, 1.0) = 0.2;
group_uniforms vignette;
// Where the darkening starts, as a fraction of centre-to-corner.
uniform float vignette_start : hint_range(0.0, 1.0) = 0.58;
uniform float vignette_alpha : hint_range(0.0, 1.0) = 0.55;
group_uniforms flicker;
uniform float flicker_seconds : hint_range(0.5, 20.0) = 4.0;
group_uniforms;

void fragment() {
	mediump float y = mod(FRAGCOORD.y / design_scale, LINE_PERIOD);
	mediump float line = line_alpha * (1.0 - step(LINE_DARK, y));
	// CSS "ellipse at center": distance 1.0 reaches the corners.
	mediump float d = length((UV - 0.5) * 2.0) / sqrt(2.0);
	mediump float vig = clamp((d - vignette_start) / (1.0 - vignette_start), 0.0, 1.0) * vignette_alpha;
	// The two CSS backgrounds stack: a = 1 - (1 - a1)(1 - a2).
	mediump float a = 1.0 - (1.0 - line) * (1.0 - vig);
	// ldflick keyframes: 97% -> 0.8, 98% -> 1, 99% -> 0.85 (steps(1)).
	mediump float p = mod(TIME, flicker_seconds) / flicker_seconds;
	mediump float dip1 = step(0.97, p) * (1.0 - step(0.98, p)) * 0.2;
	mediump float dip2 = step(0.99, p) * 0.15;
	COLOR = vec4(0.0, 0.0, 0.0, a * (1.0 - dip1 - dip2));
}
