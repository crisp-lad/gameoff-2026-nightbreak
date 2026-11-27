// Grass background, prototype C: flat cartoon lawn in a few color bands, with
// scattered three-blade tufts that bob in the wind. Colored from the drawn
// color (COLOR), which ShiftBackground fades with the shift.
shader_type canvas_item;

#include "res://shift/grass.gdshaderinc"

// Pixels per cell; a cell holds at most one tuft.
uniform float cell_size = 70.0;
// Share of cells that hold a tuft, 0 to 1.
uniform float tuft_density = 0.45;
uniform float tuft_size = 22.0;
// Brightness of each lawn band, darkest first.
uniform vec3 bands = vec3(0.8, 0.9, 1.0);

const float TUFT_ANGLES[3] = float[](-0.55, 0.0, 0.55);
const float TUFT_LENGTHS[3] = float[](0.7, 1.0, 0.7);

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float v = fbm(pos * 0.0025);
	float band = v < 0.42 ? bands.x : (v < 0.58 ? bands.y : bands.z);
	vec3 col = base * band;
	vec2 cell = floor(pos / cell_size);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			if (hash12(c + 3.7) > tuft_density) {
				continue;
			}
			vec2 root = (c + 0.2 + 0.6 * hash22(c)) * cell_size;
			float size = tuft_size * (0.75 + 0.5 * hash12(c + 8.2));
			float bob = sin(TIME * 2.0 + root.x * 0.02 + root.y * 0.01) * 0.12;
			for (int k = 0; k < 3; k++) {
				float angle = TUFT_ANGLES[k] + bob;
				vec2 dir = vec2(sin(angle), -cos(angle));
				float t;
				float cover = blade(pos, root, dir, size * TUFT_LENGTHS[k], size * 0.35, t);
				col = mix(col, base * (t > 0.55 ? 1.15 : 0.68), cover);
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
