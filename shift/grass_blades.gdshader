// Grass background, prototype A: a dense lawn of single blades seen from
// above, each swaying in a wind that rolls across the field. Colored from the
// drawn color (COLOR), which ShiftBackground fades with the shift.
shader_type canvas_item;

#include "res://shift/grass.gdshaderinc"

// Pixels per cell; each cell grows BLADES_PER_CELL blades.
uniform float cell_size = 18.0;
uniform float blade_length = 17.0;
uniform float blade_width = 3.5;
// Radians the wind bends a blade.
uniform float sway = 0.35;
// How much lighter or darker blades are than the ground, 0 to 1.
uniform float contrast = 0.25;

const int BLADES_PER_CELL = 3;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec3 base = COLOR.rgb;
	vec3 col = base * (0.72 + 0.12 * fbm(pos * 0.006));
	vec2 cell = floor(pos / cell_size);
	// Rows top to bottom, so blades rooted lower overlap those above.
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			for (int k = 0; k < BLADES_PER_CELL; k++) {
				vec2 seed = c + float(k) * 31.7;
				vec2 h = hash22(seed);
				vec2 root = (c + h) * cell_size;
				float wind = sin(TIME * 1.4 - root.x * 0.008 + root.y * 0.003)
						* (0.5 + 0.5 * value_noise(root * 0.004 + TIME * 0.2));
				float angle = (hash12(seed + 5.3) - 0.5) * 0.9 + wind * sway;
				vec2 dir = vec2(sin(angle), -cos(angle));
				float len = blade_length * (0.65 + 0.35 * h.y);
				float t;
				float cover = blade(pos, root, dir, len, blade_width, t);
				float shade = 0.85 + contrast * (t * 1.2 + (hash12(seed + 9.1) - 0.5));
				col = mix(col, base * shade, cover);
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
