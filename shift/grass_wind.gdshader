// Grass background, prototype B: a soft meadow texture of fine streaks, with
// broad gusts of wind rolling across it that lighten and bend the grass they
// pass over. Colored from the drawn color (COLOR), which ShiftBackground fades
// with the shift.
shader_type canvas_item;

#include "res://shift/grass.gdshaderinc"

// Direction and speed (pixels per second) the gusts travel.
uniform vec2 wind_velocity = vec2(60.0, 18.0);
// How much a gust lightens the grass, 0 to 1.
uniform float gust_strength = 0.22;
// How visible the fine streaks are, 0 to 1.
uniform float detail = 0.2;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec3 base = COLOR.rgb;
	vec2 moving = pos - wind_velocity * TIME;
	float gust = smoothstep(0.45, 0.8, fbm(moving * 0.0018));
	// The streaks lean with the gust: shear them sideways where it blows.
	vec2 streak_pos = pos + vec2(gust * 12.0, 0.0);
	float streaks = value_noise(vec2(streak_pos.x * 0.35, streak_pos.y * 0.04))
			* 0.6 + value_noise(streak_pos * vec2(0.9, 0.1)) * 0.4;
	float patches = fbm(pos * 0.003);
	float shade = 0.78 + 0.14 * patches + detail * (streaks - 0.5) + gust_strength * gust;
	COLOR = vec4(base * shade, 1.0);
}
