// canvas_loading_pixel — Jetang Jetong loading screen.
// Purpose: the prototype's mPix SVG filter. The scene is already drawn small
// (one texel per 4 design px, LoadingScreen's SubViewport) and shown with
// nearest filtering; this posterizes each channel to `levels` steps.
// Hard steps turn soft glows over the dark sky into rings, so a 4x4 ordered
// dither (per scene pixel, like old consoles) can spread each step;
// dither = 0 is the prototype's exact filter.
// Target: Mobile renderer (also Compatibility), Android phones. Budget: one
// texture read, no branches, on a single full-screen rect.
shader_type canvas_item;

// 4x4 Bayer matrix, values 0..15.
const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

group_uniforms look;
// Steps per colour channel; the prototype's feFuncR/G/B tables have 8.
uniform float levels : hint_range(2.0, 32.0, 1.0) = 8.0;
// 0 = hard steps (prototype), 1 = a full step of ordered dither.
uniform float dither : hint_range(0.0, 1.0) = 0.3;
group_uniforms;

void fragment() {
	mediump vec4 c = texture(TEXTURE, UV);
	mediump float top = levels - 1.0;
	// Which scene pixel this is, for the dither pattern.
	ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	mediump float b = (BAYER[(p.x & 3) + (p.y & 3) * 4] + 0.5) / 16.0 - 0.5;
	// feFunc "discrete": step k of n is used for k/n <= C < (k+1)/n,
	// and C = 1.0 stays in the last step.
	c.rgb = clamp(floor(c.rgb * levels + dither * b), vec3(0.0), vec3(top)) / top;
	COLOR = c;
}
