// canvas_totem_water — Jetang Jetong, TOTEM (Peti Kemas).
// Purpose: the sea the cargo ships float on, from the waterline to the
// bottom of the stage. A rolling surface with a soft edge; under it the
// water shows the screen behind (the submerged hull, faintly) and a wavy
// mirror of what stands above it (hulls, containers, the backdrop), fading
// to deep water; foam where each hull meets the water, thicker at the bow;
// shimmering glints near the surface.
// Target: Mobile renderer (also Compatibility), Android phones. Budget: two
// screen reads, a small hull loop, on one rect about 1280 x 210.
// Driven by TotemWorld (src/minigames/totem/ui/totem_world.gd), which sets
// size_px, surface_px, clock and the hulls every frame.
shader_type canvas_item;
render_mode unshaded;

const int MAX_HULLS = 8;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
// The rect's size in stage px, and where the calm surface lies below its top.
uniform vec2 size_px = vec2(1280.0, 208.0);
uniform float surface_px = 8.0;
// Game seconds (stops with the round).
uniform float clock = 0.0;
// Per hull, in the rect's px: x of the stern, x of the bow, scale, unused.
uniform vec4 hulls[MAX_HULLS];
uniform int hull_count = 0;

group_uniforms waves;
uniform float wave_amp = 1.5;
uniform float wave_amp_small = 0.8;
uniform float wave_speed = 1.0;
group_uniforms colour;
uniform vec4 shallow_color : source_color = vec4(0.2, 0.5, 0.62, 1.0);
uniform vec4 deep_color : source_color = vec4(0.03, 0.11, 0.2, 1.0);
// Depth (px) at which the water reaches deep_color.
uniform float deep_px = 150.0;
// How much water colour covers what lies under the surface, at the surface
// and per px of depth.
uniform float murk = 0.5;
uniform float murk_per_px = 0.022;
group_uniforms reflection;
// The mirror's strength just under the surface and far down.
uniform float reflect_near : hint_range(0.0, 1.0) = 0.62;
uniform float reflect_far : hint_range(0.0, 1.0) = 0.16;
uniform float reflect_fade_px = 110.0;
// Sideways sway of the mirror (px) and how fast it grows with depth.
uniform float ripple_px = 1.6;
uniform float ripple_grow = 0.035;
group_uniforms foam;
uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform float foam_px = 3.0;
uniform float bow_foam_px = 5.0;
uniform float crest_alpha : hint_range(0.0, 1.0) = 0.35;
group_uniforms glints;
uniform float glint_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float glint_fade_px = 70.0;
group_uniforms;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// The surface's height (px from the rect's top) at x.
float surface(float x, float t) {
	return surface_px
			+ sin(t * 1.9 + x * 0.031) * wave_amp * 0.6
			+ sin(t * 1.2 - x * 0.013) * wave_amp * 0.4
			+ sin(t * 3.1 + x * 0.083) * wave_amp_small;
}

void fragment() {
	float t = clock * wave_speed;
	vec2 p = UV * size_px;
	// Screen UV per stage px, from the derivatives (the stage may be scaled).
	vec2 suv_per_px = vec2(dFdx(SCREEN_UV.x) / dFdx(p.x), dFdy(SCREEN_UV.y) / dFdy(p.y));
	float s = surface(p.x, t);
	float d = p.y - s;
	float aa = max(fwidth(p.y), 0.5);
	float mask = smoothstep(-aa, aa, d);
	float dd = max(d, 0.0);

	// What lies under the surface, swaying a little, clouded by the water.
	float wob = sin(p.y * 0.35 - t * 2.4 + p.x * 0.02) * 1.1 * clamp(dd / 8.0, 0.0, 1.0);
	vec3 below = texture(screen_tex, SCREEN_UV + vec2(wob, 0.0) * suv_per_px).rgb;
	vec3 water = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.0, 1.0, dd / deep_px));
	vec3 col = mix(below, water, clamp(murk + dd * murk_per_px, 0.0, 1.0));

	// The mirror of what stands above, across the local surface, rippled.
	float sway = ripple_px + dd * ripple_grow;
	float rx = sin(p.y * 0.21 + t * 1.7) * sway + sin(p.y * 0.57 - t * 2.9 + p.x * 0.01) * sway * 0.45;
	float ry = s - dd + sin(p.x * 0.045 + t * 2.0 + p.y * 0.25) * min(dd * 0.05, 2.5);
	vec2 ruv = SCREEN_UV + vec2(rx, ry - p.y) * suv_per_px;
	ruv = clamp(ruv, vec2(0.001), vec2(0.999));
	vec3 refl = texture(screen_tex, ruv).rgb * mix(vec3(1.0), shallow_color.rgb * 1.6, 0.3);
	float fres = mix(reflect_near, reflect_far, smoothstep(0.0, reflect_fade_px, dd));
	col = mix(col, refl, fres);

	// Hulls: a shadow just under each, and foam where it cuts the water.
	float foam = 0.0;
	float shade = 0.0;
	for (int i = 0; i < MAX_HULLS; i++) {
		if (i >= hull_count) {
			break;
		}
		vec4 h = hulls[i];
		float k = h.z;
		float span = smoothstep(h.x - 3.0 * k, h.x + 4.0 * k, p.x) * (1.0 - smoothstep(h.y - 4.0 * k, h.y + 2.0 * k, p.x));
		shade = max(shade, span * (1.0 - smoothstep(0.0, 22.0 * k, dd)));
		// The foam spills past the bow and trails off behind the stern.
		float reach = smoothstep(h.x - 14.0 * k, h.x + 2.0 * k, p.x) * (1.0 - smoothstep(h.y, h.y + 12.0 * k, p.x));
		float bow = smoothstep(h.x + (h.y - h.x) * 0.6, h.y + 2.0 * k, p.x) * (1.0 - smoothstep(h.y + 2.0 * k, h.y + 12.0 * k, p.x));
		float band = (foam_px + bow_foam_px * bow) * k;
		float n = noise(vec2(p.x * 0.16 / k - t * 1.6, dd * 0.7 / k + t * 0.9));
		n = n * 0.65 + noise(vec2(p.x * 0.45 / k + t * 2.3, dd * 1.4 / k)) * 0.35;
		float edge = 1.0 - smoothstep(0.0, band, dd);
		foam = max(foam, reach * smoothstep(0.5, 0.78, n * edge + edge * 0.22));
	}
	col *= 1.0 - shade * 0.3;

	// A thin bright line along the crest.
	float crest = (1.0 - smoothstep(0.0, 1.8, dd)) * crest_alpha;
	col = mix(col, foam_color.rgb, crest);

	// Glints: short streaks that twinkle, drifting, thicker near the surface.
	float row = floor(p.y / 3.0);
	float drift = t * (6.0 + 6.0 * hash(vec2(row, 3.0)));
	vec2 g = vec2((p.x + drift) / 26.0, row);
	vec2 cell = floor(g);
	float hv = hash(cell);
	float fx = fract(g.x);
	float fy = fract(p.y / 3.0);
	float streak = smoothstep(0.15, 0.35, fx) * (1.0 - smoothstep(0.55, 0.8, fx)) * (1.0 - abs(fy - 0.5) * 2.0);
	float twinkle = smoothstep(0.4, 1.0, sin(t * 3.0 + hv * 40.0));
	float glint = step(0.84, hv) * streak * twinkle * (1.0 - smoothstep(0.0, glint_fade_px, dd)) * glint_alpha;
	col = mix(col, foam_color.rgb, glint);

	col = mix(col, foam_color.rgb, foam * foam_color.a);
	COLOR = vec4(col, mask);
}
