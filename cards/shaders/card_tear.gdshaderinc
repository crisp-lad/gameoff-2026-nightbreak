// Tears a card into pieces, for card_motion.gdshader: a torn card
// (CardMotion.tear(), MonsterDefeat) draws only one of its pieces, a cell of
// a grid of tear_columns by tear_rows cut along jagged lines (from top to
// bottom between the columns, from side to side between the rows), and the
// paper's white core shows along its torn edges. Each piece is a copy of the
// card drawing a different piece, so the copies can fly apart.
//
// The lines are worked out in card pixels from the point's card_uv, the same
// on every item of the card (its panel, art, labels and badges), so they cut
// all of them along one edge. Needs card_projection.gdshaderinc's card_size.

// Which piece the card draws, counted along each row from the top left
// (column + row * tear_columns), or -1 for the whole card.
uniform int tear_piece = -1;
// How many columns and rows of pieces the card is torn into.
uniform int tear_columns = 2;
uniform int tear_rows = 2;
// Shapes the lines: each copy of one card gets the same seed, so their
// pieces fit together.
uniform float tear_seed = 0.0;
// How wide, in card pixels, the white core along a torn edge is at most.
uniform float tear_edge = 5.0;

// The paper's core along a torn edge, the same off-white as the scraps
// (MonsterDefeat.PAPER_COLOR).
const vec3 TEAR_PAPER = vec3(0.94, 0.9, 0.8);

float tear_hash(float n) {
	return fract(sin(n) * 43758.5453);
}

// Where, in card pixels across the lines, line `line` (0 is the first) of
// `count` - 1 lines that split `across` pixels into `count` strips cuts the
// point `along` pixels along a line `length` pixels long: a slanted base line,
// bent by two slow waves and given jagged teeth every few pixels. `seed`
// tells the vertical lines from the horizontal ones.
float tear_line(int line, int count, float across, float along, float length, float seed) {
	seed += float(line) * 17.31;
	float strip = across / float(count);
	float u = along / length;
	float base = strip * (float(line) + 1.0);
	float slant = (tear_hash(seed) - 0.5) * 0.4 * strip * (u - 0.5) * 2.0;
	float waves = sin(u * 9.0 + seed) * 7.0 + sin(u * 23.0 + seed * 1.7) * 3.0;
	float tooth = along / 4.0;
	float teeth = mix(tear_hash(floor(tooth) + seed), tear_hash(floor(tooth) + 1.0 + seed),
			fract(tooth)) - 0.5;
	return base + slant + waves + teeth * 5.0;
}

// How far `position` lies inside strip `index` of `count` strips, from its
// nearest line, along one axis: `position` and `along` are the point's
// coordinates across and along the lines.
float tear_inside_strip(int index, int count, float position, float along, float across,
		float length, float seed) {
	float inside = 1e4;
	if (index > 0) {
		inside = min(inside, position - tear_line(index - 1, count, across, along, length, seed));
	}
	if (index < count - 1) {
		inside = min(inside, tear_line(index, count, across, along, length, seed) - position);
	}
	return inside;
}

// How far point `p` (card pixels) lies inside the drawn piece, from its
// nearest torn edge: negative outside it, and very large on an untorn card.
float tear_inside(vec2 p) {
	if (tear_piece < 0) {
		return 1e4;
	}
	int column = tear_piece % tear_columns;
	int row = tear_piece / tear_columns;
	float inside_column = tear_inside_strip(column, tear_columns, p.x, p.y, card_size.x,
			card_size.y, tear_seed);
	float inside_row = tear_inside_strip(row, tear_rows, p.y, p.x, card_size.y, card_size.x,
			tear_seed + 101.7);
	return min(inside_column, inside_row);
}

// `color` at point `p` (card pixels), whitened along a torn edge in fibres
// of uneven width. `on_card` is 0 outside the card (its shadow), which has no
// paper. The caller discards the point first if tear_inside() is negative.
vec3 apply_tear_edge(vec3 color, vec2 p, float inside, float on_card) {
	float fibre = tear_hash(floor((p.x + p.y) * 0.7) + tear_seed);
	float edge = 1.0 - smoothstep(0.0, tear_edge * (0.4 + 0.6 * fibre), inside);
	return mix(color, TEAR_PAPER, edge * on_card);
}
