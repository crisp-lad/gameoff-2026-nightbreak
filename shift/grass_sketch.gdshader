// Grass background, pencil sketch variant of grass_highlighter.gdshader: the
// same swaying lawn drawn as pencil outlines on paper instead of marker
// strokes. Each blade is outlined twice, the second pass a little off like a
// sketcher going over the line again, in grainy graphite whose pressure varies
// along the line. Shaded patches of the ground are hatched. The lines wobble
// anew every frame ("line boil") and the animation steps at `frame_rate`, so
// it reads as hand-drawn frames. Each blade fades in from its root and has its
// own slight tint. Colored from the drawn color (COLOR), which ShiftBackground
// fades with the shift, and lit by its god rays (add_light()).
shader_type canvas_item;

#include "res://shift/grass.gdshaderinc"

// Pixels per cell; each cell grows BLADES_PER_CELL blades. Keep
// blade_length + blade_width / 2 under cell_size, or blades get cut off at
// the edge of the cells searched.
uniform float cell_size = 30.0;
uniform float blade_length = 23.0;
// How much blade heights differ: 0 all reach blade_length, 1 some are
// barely there.
uniform float height_variation : hint_range(0.0, 1.0) = 0.35;
uniform float blade_width = 8.0;
// How much a blade narrows towards its tip, 0 (blunt) to 1 (pointed).
uniform float taper = 0.85;
// Radians the wind bends a blade.
uniform float sway = 0.3;
// How much each cell's blades bunch together into a tuft, 0 (even) to 1.
uniform float clumping : hint_range(0.0, 1.0) = 0.0;
// Pencil line width in pixels.
uniform float line_width = 1.3;
// How opaque the pencil lines are, 0 to 1.
uniform float pencil = 0.9;
// Brightness of the pencil lines as a share of the ground under them, so
// they are always darker than the background, 0 (black) to 1.
uniform float line_darkness = 0.3;
// Pixels the second pass of each outline is drawn off the first.
uniform float retrace = 1.5;
// Share of a blade's length, from the root, over which it fades into the
// ground, so its base is the ground's color.
uniform float root_fade_length = 0.35;
// Most each blade's hue is turned (radians) and its saturation scaled.
uniform float hue_variation = 0.15;
uniform float saturation_variation = 0.3;
// How dark the hatching in the ground's shaded patches is, 0 to 1.
uniform float hatching = 0.15;
// Pixels between hatching lines.
uniform float hatch_spacing = 6.0;
// Pixels the lines wobble in and out.
uniform float wobble = 0.6;
// Brightness of the ground, as a share of the drawn color.
uniform float paper = 0.95;
// Animation frames per second; 0 animates smoothly (and the lines don't boil).
uniform float frame_rate = 8.0;

const int BLADES_PER_CELL = 2;
const vec2 HATCH_DIR = vec2(0.7071, 0.7071);

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

// Coverage, 0 to 1, of a pencil line of `width` pixels along the outline of a
// shape at signed distance `d`.
float outline(float d, float width) {
	return coverage(0.5 * width - abs(d));
}

void fragment() {
	vec3 base = COLOR.rgb;
	float frame = floor(TIME * frame_rate);
	float time = stepped_time(TIME, frame_rate);
	// Paper, with a fine grain.
	vec3 col = base * paper * (0.94 + 0.08 * fbm(pos * 0.004)) * (0.97 + 0.03 * hash12(floor(pos)));
	// Graphite: the ground, darker and greyer.
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 pencil_color = mix(vec3(luma), col, 0.6) * line_darkness;
	// Diagonal hatching over the ground's shaded patches, broken up like a
	// quick hand would leave it.
	float shade = smoothstep(0.5, 0.7, fbm(pos * 0.003 + 5.0));
	float across_hatch = dot(pos, HATCH_DIR) / hatch_spacing;
	float hatch_d = abs(fract(across_hatch + 0.5) - 0.5) * hatch_spacing;
	float hatch_gaps = step(0.35, value_noise(vec2(floor(across_hatch) * 3.1, dot(pos, vec2(-HATCH_DIR.y, HATCH_DIR.x)) * 0.05)));
	col = mix(col, pencil_color, hatching * shade * hatch_gaps * outline(hatch_d, line_width));
	vec2 cell = floor(pos / cell_size);
	// Blades rooted up to two cells away can reach this pixel.
	mat4 pushers;
	vec4 push;
	find_pushers(pos, 2.0 * cell_size, pushers, push);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			for (int k = 0; k < BLADES_PER_CELL; k++) {
				vec2 seed, root, dir;
				float len;
				if (!place_blade(c, k, cell_size, blade_length, height_variation, sway, clumping, time, pushers, push, seed, root, dir, len)) {
					continue;
				}
				float jitter = wobble * (value_noise(pos * 0.25 + seed * 7.3 + frame * 3.1) * 2.0 - 1.0);
				float t;
				float d = blade_distance(pos, root, dir, len, blade_width, taper, t) + jitter;
				// The second pass, a little off the first.
				vec2 off = (hash22(seed + frame * 0.37) - 0.5) * 2.0 * retrace;
				float t2;
				float d2 = blade_distance(pos, root + off, dir, len, blade_width, taper, t2) + jitter;
				float line = max(outline(d, line_width), 0.5 * outline(d2, line_width));
				if (line <= 0.0) {
					continue;
				}
				float pressure = 0.6 + 0.4 * value_noise(vec2(t * 4.0, hash12(seed) * 50.0));
				float grain = 0.85 + 0.15 * hash12(floor(pos) + seed);
				float amount = pencil * line * pressure * grain * root_fade(t, root_fade_length);
				vec3 blade_pencil = vary_color(pencil_color, seed, hue_variation, saturation_variation);
				col = mix(col, blade_pencil, amount);
			}
		}
	}
	col = add_light(col, pos, time);
	COLOR = vec4(col, 1.0);
}
