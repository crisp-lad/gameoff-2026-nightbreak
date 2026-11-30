// Grass background, highlighter variant of grass_blades.gdshader: the same
// swaying lawn drawn as thick, blunt strokes of see-through marker ink on a
// light ground. Ink multiplies what is under it, so crossing strokes come out
// darker, and it pools along each stroke's edges, like a real highlighter.
// Each stroke fades in from its root and has its own slight tint. The edges wobble a little and the animation
// steps at `frame_rate`, so it reads as hand-drawn frames. Colored from the
// drawn color (COLOR), which ShiftBackground fades with the shift,
// and lit by its god rays (add_light()).
shader_type canvas_item;

#include "res://shift/grass.gdshaderinc"

// Pixels per cell; each cell grows BLADES_PER_CELL strokes. Keep
// blade_length + blade_width / 2 under cell_size, or strokes get cut off at
// the edge of the cells searched.
uniform float cell_size = 30.0;
uniform float blade_length = 23.0;
// How much blade heights differ: 0 all reach blade_length, 1 some are
// barely there.
uniform float height_variation : hint_range(0.0, 1.0) = 0.35;
uniform float blade_width = 8.0;
// How much a stroke narrows towards its tip, 0 (blunt) to 1 (pointed).
uniform float taper = 0.45;
// Radians the wind bends a stroke.
uniform float sway = 0.3;
// How much each cell's blades bunch together into a tuft, 0 (even) to 1.
uniform float clumping : hint_range(0.0, 1.0) = 0.0;
// How much one stroke darkens what is under it, 0 to 1.
uniform float ink = 0.3;
// Extra ink along a stroke's edges, 0 to 1.
uniform float pooling = 0.6;
// Share of a stroke's length, from the root, over which it fades into the
// ground, so its base is the ground's color.
uniform float root_fade_length = 0.4;
// Most each stroke's hue is turned (radians) and its saturation scaled.
uniform float hue_variation = 0.15;
uniform float saturation_variation = 0.3;
// Pixels the stroke edges wobble in and out.
uniform float wobble = 0.8;
// Brightness of the ground, as a share of the drawn color.
uniform float paper = 0.95;
// Animation frames per second; 0 animates smoothly.
uniform float frame_rate = 8.0;

const int BLADES_PER_CELL = 3;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec3 base = COLOR.rgb;
	// The ink's hue: the drawn color at full brightness, so multiplying by it
	// deepens and saturates the ground instead of only darkening it.
	vec3 hue = base / max(max(base.r, base.g), max(base.b, 0.001));
	vec3 ink_color = hue * 0.8;
	float time = stepped_time(TIME, frame_rate);
	vec3 col = base * paper * (0.94 + 0.08 * fbm(pos * 0.004));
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
				float t;
				float d = blade_distance(pos, root, dir, len, blade_width, taper, t);
				d += wobble * (value_noise(pos * 0.18 + seed * 7.3) * 2.0 - 1.0);
				float cover = coverage(d) * root_fade(t, root_fade_length);
				if (cover <= 0.0) {
					continue;
				}
				// Felt-tip streaks run along the stroke.
				float across = dot(pos - root, vec2(-dir.y, dir.x));
				float streak = value_noise(vec2(across * 0.7, hash12(seed) * 50.0));
				float pool = 1.0 - smoothstep(0.0, 2.0, d);
				float density = ink * (1.0 + pooling * pool) * (0.85 + 0.3 * streak);
				vec3 stroke_ink = vary_color(ink_color, seed, hue_variation, saturation_variation);
				col *= mix(vec3(1.0), stroke_ink, clamp(density, 0.0, 1.0) * cover);
			}
		}
	}
	col = add_light(col, pos, time);
	COLOR = vec4(col, 1.0);
}
