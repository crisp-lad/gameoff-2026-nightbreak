// How a card moves (CardMotion): turns the hovered card in 3D, with
// perspective, adds the light it catches, draws it larger the higher it is
// off the table, and behind where it is while it flies there. The card and
// every one of its children except attached cards use it
// (use_parent_material), so the points are worked out in the card's own space
// (card_origin/card_x/card_y, its global transform), not in each item's local
// space: a label's VERTEX is in the label's space and a hand card is rotated
// and scaled.
shader_type canvas_item;

// The card's global transform: its origin and the global vectors of its x and
// y axes. Set by CardMotion every frame it uses the shader, as the card may move.
uniform vec2 card_origin = vec2(0.0);
uniform vec2 card_x = vec2(1.0, 0.0);
uniform vec2 card_y = vec2(0.0, 1.0);
uniform vec2 card_size = vec2(160.0, 224.0);
// Where the mouse is on the card, from -1 (left or top edge) to 1. That point
// is pressed away from the viewer and the opposite edge lifts towards them.
uniform vec2 tilt = vec2(0.0);
// How high the card is off the table: 0 resting, 1 picked up, below 0 pressed
// in. A picked-up card is drawn lift_growth larger (0.1 is 10%).
uniform float lift = 0.0;
uniform float lift_growth = 0.08;
// How far from where it is the card is drawn, in global pixels: a card
// flying to its place is drawn behind it.
uniform vec2 offset = vec2(0.0);
// Radians the card turns by at full tilt (the mouse on an edge, or a fast
// drag), set by CardMotion.
uniform float max_angle = 0.14;
// How far the viewer is from the card, in card pixels: smaller is a stronger
// perspective.
uniform float view_distance = 700.0;
// Brightness of the light band and glare at full tilt, and how much lighter
// (or darker) the edge closest to (or furthest from) the viewer gets.
uniform float shine_strength = 0.35;
uniform float shade_strength = 0.12;
// How much of the light band and glare to show, from 0 (none: a common or
// dragged card) to 1 (a legendary card), set by CardMotion. The shading of
// the edges stays.
uniform float shine = 1.0;

// Where the point is on the card, 0 to 1 inside it (the shadow and the glow
// lie outside), and how far it moved towards the viewer, -1 to 1.
varying vec2 card_uv;
varying float depth;

void vertex() {
	vec2 world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	mat2 basis = mat2(card_x, card_y);
	vec2 half_size = card_size * 0.5;
	vec2 p = inverse(basis) * (world - card_origin) - half_size;
	card_uv = (p + half_size) / card_size;

	// Turning around the vertical axis by angle.x moves the left and right
	// edges in depth, around the horizontal axis by angle.y the top and bottom.
	vec2 angle = tilt * max_angle;
	float z = -p.x * sin(angle.x) - p.y * sin(angle.y);
	vec2 turned = p * cos(angle);
	vec2 projected = turned * view_distance / (view_distance - z) * (1.0 + lift * lift_growth);
	depth = z / max(dot(half_size, abs(sin(angle))), 1.0);

	vec2 moved = basis * (projected + half_size) + card_origin + offset;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(moved, 0.0, 1.0)).xy;
}

void fragment() {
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
}
