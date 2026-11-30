// Helpers shared by the grass background shaders (ShiftBackground), and the
// god rays they all draw over the grass (add_light()). Positions are in pixels
// of the 1920x1080 base viewport.

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Smooth value noise, 0 to 1.
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Four octaves of value noise, 0 to 1.
float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * value_noise(p);
		p = p * 2.03 + vec2(17.1, 9.4);
		amp *= 0.5;
	}
	return sum / 0.9375;
}

// Places blade `k` of cell `c` (cells are `cell_size` pixels): its hash
// `seed` (for further per-blade randomness), `root`, unit direction `dir`
// (bent by the wind at `time`) and length `len`, between `blade_length` and
// `blade_length * (1 - height_variation)`. Returns false when the cell
// grows no grass, so the blade isn't drawn.
// `clumping`, 0 to 1, bunches the grass into tufts at random places: it pulls
// the cell's blades towards one clump centre anywhere in the cell (0 scatters
// them evenly, 1 grows them from one spot), and leaves a random share of
// cells bare (up to MAX_BARE_CELLS at 1), so some tufts touch and others
// have wide gaps. Clumps can't take blades from further away: a blade must
// stay within its own cell, the only cells the shaders search.
const float MAX_BARE_CELLS = 0.5;

bool place_blade(vec2 c, int k, float cell_size, float blade_length, float height_variation,
		float sway, float clumping, float time, out vec2 seed, out vec2 root, out vec2 dir, out float len) {
	if (hash12(c + 57.1) < clumping * MAX_BARE_CELLS) {
		return false;
	}
	seed = c + float(k) * 31.7;
	vec2 h = hash22(seed);
	vec2 clump = hash22(c + 41.9);
	vec2 in_cell = clamp(mix(h, clump + (h - 0.5) * 0.15, clumping), 0.0, 0.999);
	root = (c + in_cell) * cell_size;
	float wind = sin(time * 1.4 - root.x * 0.008 + root.y * 0.003)
			* (0.5 + 0.5 * value_noise(root * 0.004 + time * 0.2));
	float angle = (hash12(seed + 5.3) - 0.5) * 0.9 + wind * sway;
	dir = vec2(sin(angle), -cos(angle));
	len = blade_length * (1.0 - height_variation * hash12(seed + 2.9));
	return true;
}

// Signed distance in pixels from p to the edge of a blade (positive inside)
// that grows from `root` along the unit vector `dir` for `len` pixels, with
// round ends. It is `width` wide at the root and narrows to
// `width * (1 - taper)` at the tip, so taper 1 makes it pointed. `t` returns
// how far along the blade p is, 0 to 1.
float blade_distance(vec2 p, vec2 root, vec2 dir, float len, float width, float taper, out float t) {
	vec2 pa = p - root;
	t = clamp(dot(pa, dir) / len, 0.0, 1.0);
	float d = length(pa - dir * len * t);
	return 0.5 * width * (1.0 - taper * t) - d;
}

// Coverage, 0 to 1, of a shape at signed distance `d` (positive inside),
// antialiased over one pixel.
float coverage(float d) {
	return clamp(d + 0.5, 0.0, 1.0);
}

// Animation time stepped to `fps` frames a second, so motion reads as
// hand-drawn frames; fps 0 leaves it smooth.
float stepped_time(float time, float fps) {
	return fps > 0.0 ? floor(time * fps) / fps : time;
}

// How much of a blade shows at `t` along it (0 at the root, 1 at the tip):
// it fades in over the first `fade` of its length, so its root takes the
// color of whatever is under it, as if it grew out of the ground.
float root_fade(float t, float fade) {
	return smoothstep(0.0, fade, t);
}

// `c` with the hue turned by up to `hue_amount` radians and the saturation
// scaled by up to 1 +/- `saturation_amount`, both picked from `seed`, so each
// blade gets its own slightly different color.
vec3 vary_color(vec3 c, vec2 seed, float hue_amount, float saturation_amount) {
	float angle = (hash12(seed + 13.7) * 2.0 - 1.0) * hue_amount;
	const vec3 axis = vec3(0.57735);
	float cos_a = cos(angle);
	c = c * cos_a + cross(axis, c) * sin(angle) + axis * dot(axis, c) * (1.0 - cos_a);
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	float saturation = 1.0 + (hash12(seed + 21.3) * 2.0 - 1.0) * saturation_amount;
	return max(mix(vec3(luma), c, saturation), vec3(0.0));
}

// The light falling across the field in god rays, set by ShiftBackground for
// the shift: where it shines from (pixels, off screen), its color, and how
// bright it is (0, no light, until the starting shift is announced).
uniform vec2 light_source = vec2(0.0, -600.0);
uniform vec3 light_color : source_color = vec3(1.0);
uniform float light_strength = 0.0;
// Shafts per radian around the light: more makes more, narrower shafts.
uniform float ray_frequency = 14.0;
// Share of the field the shafts light, 0 to 1.
uniform float ray_coverage : hint_range(0.0, 1.0) = 0.4;
// Radians per second the shafts drift around the light.
uniform float ray_drift = 0.03;
// Pixels from the light at which the rays have faded out.
uniform float ray_reach = 3600.0;

// How bright the god rays are at `p`, 0 to light_strength: soft shafts
// fanning out from light_source, drifting at `time` and fading with distance.
float god_rays(vec2 p, float time) {
	vec2 from_light = p - light_source;
	float angle = atan(from_light.y, from_light.x) * ray_frequency;
	float drift = time * ray_drift * ray_frequency;
	float n = 0.65 * value_noise(vec2(angle + drift, 1.3))
			+ 0.35 * value_noise(vec2(angle * 2.7 - drift * 1.6, 7.9));
	float threshold = 1.0 - ray_coverage;
	float shafts = smoothstep(threshold - 0.15, threshold + 0.15, n);
	float fade = 1.0 - smoothstep(0.0, ray_reach, length(from_light));
	return shafts * fade * light_strength;
}

// `col` lit by the god rays at `p`.
vec3 add_light(vec3 col, vec2 p, float time) {
	return col + light_color * god_rays(p, time);
}
