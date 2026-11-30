// How a card moves (CardMotion): turns the hovered card in 3D, with
// perspective, adds the light it catches, draws it larger the higher it is
// off the table, and behind where it is while it flies there
// (card_projection.gdshaderinc, shared with the highlight's shader). The
// card and every one of its children except attached cards and its highlight
// use it
// (use_parent_material), so the points are worked out in the card's own space
// (card_origin/card_x/card_y, its global transform), not in each item's local
// space: a label's VERTEX is in the label's space and a hand card is rotated
// and scaled. The card's art draws with its own copy of this shader, which
// also tints it (art_tint.gdshaderinc, CardFace), and moves with the card as
// CardMotion gives it the same parameters. A torn card draws only one of its
// pieces (card_tear.gdshaderinc).
shader_type canvas_item;

#include "res://cards/shaders/card_projection.gdshaderinc"
#include "res://cards/shaders/art_tint.gdshaderinc"
#include "res://cards/shaders/card_tear.gdshaderinc"

// The card's global transform: its origin and the global vectors of its x and
// y axes. Set by CardMotion every frame it uses the shader, as the card may move.
uniform vec2 card_origin = vec2(0.0);
uniform vec2 card_x = vec2(1.0, 0.0);
uniform vec2 card_y = vec2(0.0, 1.0);
// Brightness of the light band and glare at full tilt, and how much lighter
// (or darker) the edge closest to (or furthest from) the viewer gets.
uniform float shine_strength = 0.35;
uniform float shade_strength = 0.12;
// How much of the light band and glare to show, from 0 (none: a common or
// dragged card) to 1 (a legendary card), set by CardMotion. The shading of
// the edges stays.
uniform float shine = 1.0;

// How far the point moved towards the viewer, -1 to 1.
varying float depth;
// The point's card_uv (where it is on the card, 0 to 1 inside it; the
// shadow lies outside) in xy and its texture UV in zw, divided by its distance from
// the viewer, and 1 over that distance: interpolated across a triangle this
// way, dividing by it again in fragment() is right in perspective. Plain UV
// is interpolated linearly on screen, which bends a tilted image (the art)
// where its quad's two triangles meet. card_highlight.gdshader does the same.
varying vec4 uvs_over_distance;
varying float one_over_distance;
// The vertex color (modulate), as fragment() samples the texture again at
// the corrected UV.
varying vec4 vertex_color;
// The art's tint colour (art_tint_ab()), the same everywhere.
varying vec2 tint_ab;

void vertex() {
	vec2 world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	mat2 basis = mat2(card_x, card_y);
	vec2 half_size = card_size * 0.5;
	vec2 p = inverse(basis) * (world - card_origin) - half_size;
	vec2 card_uv = (p + half_size) / card_size;

	float z;
	vec2 projected = project_card_point(p, z);
	one_over_distance = 1.0 / (view_distance - z);
	uvs_over_distance = vec4(card_uv, UV) * one_over_distance;
	vertex_color = COLOR;
	tint_ab = art_tint_ab();
	depth = z / max(dot(half_size, abs(sin(tilt * max_angle))), 1.0);

	vec2 moved = basis * (projected + half_size) + card_origin + offset;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(moved, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 uvs = uvs_over_distance / one_over_distance;
	vec2 card_uv = uvs.xy;
	vec2 card_point = card_uv * card_size;
	float inside_piece = tear_inside(card_point);
	if (inside_piece < 0.0) {
		discard;
	}
	COLOR = texture(TEXTURE, uvs.zw) * vertex_color;
	// Before the light, which stays white.
	if (tint_color.a > 0.0) {
		COLOR.rgb = apply_art_tint(COLOR.rgb, tint_ab);
	}
	float tilted = clamp(length(tilt), 0.0, 1.0);
	// A light above the viewer: a diagonal band of reflected light that slides
	// against the tilt, and a soft glare on the lifted side.
	vec2 centred = card_uv - 0.5;
	float band_offset = (tilt.x + tilt.y) * 0.45;
	float band = 1.0 - smoothstep(0.0, 0.16, abs(dot(centred, vec2(0.7071)) + band_offset));
	float glare = 1.0 - smoothstep(0.0, 0.6, length(centred + tilt * 0.5));
	float inside = step(0.0, card_uv.x) * step(card_uv.x, 1.0)
			* step(0.0, card_uv.y) * step(card_uv.y, 1.0);
	float light = (band * 0.8 + glare * 0.4) * shine_strength * shine * tilted * inside;
	COLOR.rgb = COLOR.rgb * (1.0 + depth * shade_strength * inside) + vec3(light);
	if (tear_piece >= 0) {
		COLOR.rgb = apply_tear_edge(COLOR.rgb, card_point, inside_piece, inside);
	}
}
