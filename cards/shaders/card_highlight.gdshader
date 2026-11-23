// A card's highlight (CardHighlight): a border border_width wide in each of
// highlight_borders' colors inside the card's edge, each further one inside
// the one before (one per shift, as in Shift.Type; transparent for none), and
// a glow outside the card, glow_width wide, fading outwards, while glow is 1.
// The glow's brightness pulses once every glow_period seconds. While flash is
// above 0 (CardHighlight.flash()), a glow flash_width wide in flash_color
// shows over that glow, and the card is washed in that color by flash_fill,
// both as bright as flash. Drawn on a
// quad covering the card and its glow, turned, lifted and moved with the card
// (card_projection.gdshaderinc). The quad's space is the card's own: its
// node sits on the card's top-left corner.
shader_type canvas_item;

#include "res://cards/shaders/card_projection.gdshaderinc"

const int BORDER_COUNT = 2;
uniform vec4 highlight_borders[BORDER_COUNT];
uniform float border_width = 4.0;
uniform float glow = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0);
uniform float glow_width = 12.0;
uniform float glow_period = 1.0;
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_width = 28.0;
uniform float flash_fill = 0.35;

// The point in card pixels from the card's top-left corner, divided by its
// distance from the viewer, with 1 over that distance in z: interpolated
// across a triangle this way, the point (xy / z) is right in perspective, so
// the borders don't bend where the quad's two triangles meet.
varying vec3 point_over_distance;

void vertex() {
	vec2 half_size = card_size * 0.5;
	float z;
	vec2 projected = project_card_point(VERTEX - half_size, z);
	point_over_distance = vec3(VERTEX, 1.0) / (view_distance - z);
	// offset is in global pixels; the quad's space is the card's.
	VERTEX = projected + half_size + inverse(mat2(MODEL_MATRIX[0].xy, MODEL_MATRIX[1].xy)) * offset;
}

// How far `p` (in card pixels from its top-left corner) is inside the card's
// nearest edge: negative outside it.
float edge_distance(vec2 p) {
	vec2 inside = min(p, card_size - p);
	return min(inside.x, inside.y);
}

// The highlight's color at `p`, `edge` (edge_distance()) from the card's edge,
// where a screen pixel is `pixel` card pixels wide. Each border and the glow
// cover each screen pixel only by as much of it as they overlap, so their
// edges are antialiased and don't step on a tilted card.
vec4 highlight(vec2 p, float edge, float pixel, float time) {
	vec2 outside = max(-p, p - card_size);
	float distance = length(max(outside, vec2(0.0)));
	float pulse = mix(0.3, 1.0, (sin(time * TAU / glow_period) + 1.0) / 2.0);
	float fade = clamp(1.0 - distance / glow_width, 0.0, 1.0);
	float outside_coverage = clamp(0.5 - edge / pixel, 0.0, 1.0);
	float glow_alpha = glow_color.a * glow * pulse * fade * outside_coverage;
	// The flash over the glow, as one glow: a wash inside the card, a glow
	// fading outwards outside it.
	float flash_fade = clamp(1.0 - distance / flash_width, 0.0, 1.0);
	float flash_alpha = flash_color.a * flash
			* mix(flash_fill, flash_fade, outside_coverage);
	vec3 glow_rgb = flash_color.rgb * flash_alpha
			+ glow_color.rgb * glow_alpha * (1.0 - flash_alpha);
	glow_alpha = flash_alpha + glow_alpha * (1.0 - flash_alpha);
	// The borders, premultiplied by their alpha, drawn over the glow.
	vec3 color = vec3(0.0);
	float alpha = 0.0;
	for (int i = 0; i < BORDER_COUNT; i++) {
		float from = float(i) * border_width;
		float to = from + border_width;
		float coverage = clamp((edge - from) / pixel + 0.5, 0.0, 1.0)
				* clamp((to - edge) / pixel + 0.5, 0.0, 1.0);
		float border_alpha = highlight_borders[i].a * coverage;
		color += highlight_borders[i].rgb * border_alpha;
		alpha += border_alpha;
	}
	color += glow_rgb * (1.0 - alpha);
	alpha += glow_alpha * (1.0 - alpha);
	return vec4(color / max(alpha, 0.0001), alpha);
}

void fragment() {
	vec2 p = point_over_distance.xy / point_over_distance.z;
	float edge = edge_distance(p);
	float pixel = max(fwidth(edge), 0.0001);
	COLOR = highlight(p, edge, pixel, TIME);
}
