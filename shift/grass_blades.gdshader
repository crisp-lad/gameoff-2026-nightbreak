// Grass background: a dense lawn of single blades seen from above, each
// swaying in a wind that rolls across the field and pushed aside by the cards
// and the held cursor (GrassPush). Colored from the drawn color
// (COLOR), which ShiftBackground fades with the shift,
// and lit by its god rays (add_light()).
// grass_highlighter.gdshader is a variant drawn as thick marker strokes.
shader_type canvas_item;

#include "res://shift/grass.gdshaderinc"

// Pixels per cell; each cell grows BLADES_PER_CELL blades.
uniform float cell_size = 18.0;
uniform float blade_length = 17.0;
// How much blade heights differ: 0 all reach blade_length, 1 some are
// barely there.
uniform float height_variation : hint_range(0.0, 1.0) = 0.35;
uniform float blade_width = 3.5;
// Radians the wind bends a blade.
uniform float sway = 0.35;
// How much each cell's blades bunch together into a tuft, 0 (even) to 1.
uniform float clumping : hint_range(0.0, 1.0) = 0.0;
// How much lighter or darker blades are than the ground, 0 to 1.
uniform float contrast = 0.25;
// Share of a blade's length, from the root, over which it fades into the
// ground, so its base is the ground's color.
uniform float root_fade_length = 0.5;
// Most each blade's hue is turned (radians) and its saturation scaled.
uniform float hue_variation = 0.15;
uniform float saturation_variation = 0.3;

const int BLADES_PER_CELL = 3;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec3 base = COLOR.rgb;
	vec3 col = base * (0.72 + 0.12 * fbm(pos * 0.006));
	vec2 cell = floor(pos / cell_size);
	// Blades rooted up to two cells away can reach this pixel.
	mat4 pushers;
	vec4 push;
	find_pushers(pos, 2.0 * cell_size, pushers, push);
	// Rows top to bottom, so blades rooted lower overlap those above.
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			for (int k = 0; k < BLADES_PER_CELL; k++) {
				vec2 seed, root, dir;
				float len;
				if (!place_blade(c, k, cell_size, blade_length, height_variation, sway, clumping, TIME, pushers, push, seed, root, dir, len)) {
					continue;
				}
				float t;
				float cover = coverage(blade_distance(pos, root, dir, len, blade_width, 1.0, t))
						* root_fade(t, root_fade_length);
				float shade = 0.85 + contrast * (t * 1.2 + (hash12(seed + 9.1) - 0.5));
				vec3 blade_col = vary_color(base * shade, seed, hue_variation, saturation_variation);
				col = mix(col, blade_col, cover);
			}
		}
	}
	col = add_light(col, pos, TIME);
	COLOR = vec4(col, 1.0);
}
