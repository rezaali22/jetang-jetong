// canvas_ui_minigame_art_card — Jetang Jetong, "Pilih minigame" art cards
// (minigame_art_card.gd, e.g. Cekih). Used only by bake_minigame_cards.gd,
// offline; the game draws the baked PNGs.
// Purpose: two effects the CSS prototype gets from filters and
// background-clip:text.
//   dim:      a card that is not picked, brightness(.32) then saturate(.55)
//             in sRGB (the same numbers as MinigameSelectView.Tile.dim()).
//   gradient: the logo's fill, linear-gradient(180deg, #fffbd0 0%,
//             #ffe14a 38%, #ffb000 50%, #ff6a00 51%, #e8201a 100%), laid on
//             the drawn text and keeping its alpha.
// Target: whatever renderer runs the baker (desktop). Budget: no extra
// texture reads (COLOR already holds the sampled texture), no branches.
shader_type canvas_item;

// CSS saturate() luminance weights (Rec. 709).
const vec3 LUMA = vec3(0.213, 0.715, 0.072);

// The logo gradient's stops, top to bottom.
const vec3 STOP_0 = vec3(1.0, 0.984, 0.816);
const vec3 STOP_1 = vec3(1.0, 0.882, 0.290);
const vec3 STOP_2 = vec3(1.0, 0.690, 0.0);
const vec3 STOP_3 = vec3(1.0, 0.416, 0.0);
const vec3 STOP_4 = vec3(0.910, 0.125, 0.102);
const float AT_1 = 0.38;
const float AT_2 = 0.50;
const float AT_3 = 0.51;

group_uniforms dim;
// 1 dims the drawing (card not picked), 0 leaves it as it is.
uniform float dim_amount : hint_range(0.0, 1.0) = 0.0;
uniform float brightness : hint_range(0.0, 1.0) = 0.32;
uniform float saturation : hint_range(0.0, 1.0) = 0.55;
group_uniforms gradient;
// 1 replaces the drawn colour with the logo gradient, 0 keeps it.
uniform float gradient_amount : hint_range(0.0, 1.0) = 0.0;
// The gradient's 0% and 100% lines, in the node's own y.
uniform float grad_top = 0.0;
uniform float grad_bottom = 1.0;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

// The gradient at t (0 top, 1 bottom): each segment mixes in once t passes
// its start, so no branch is needed.
vec3 logo_gradient(float t) {
	vec3 c = mix(STOP_0, STOP_1, clamp(t / AT_1, 0.0, 1.0));
	c = mix(c, STOP_2, clamp((t - AT_1) / (AT_2 - AT_1), 0.0, 1.0));
	c = mix(c, STOP_3, clamp((t - AT_2) / (AT_3 - AT_2), 0.0, 1.0));
	return mix(c, STOP_4, clamp((t - AT_3) / (1.0 - AT_3), 0.0, 1.0));
}

void fragment() {
	vec4 c = COLOR;
	float t = clamp((local_y - grad_top) / max(grad_bottom - grad_top, 0.001), 0.0, 1.0);
	c.rgb = mix(c.rgb, logo_gradient(t), gradient_amount);
	// saturate(s) = mix(grey, colour, s), grey = luminance; after brightness.
	vec3 b = c.rgb * brightness;
	vec3 dimmed = mix(vec3(dot(b, LUMA)), b, saturation);
	c.rgb = mix(c.rgb, dimmed, dim_amount);
	COLOR = c;
}
