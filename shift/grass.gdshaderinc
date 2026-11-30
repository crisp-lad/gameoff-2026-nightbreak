// Helpers shared by the grass background shaders (ShiftBackground): placing
// the blades, pushed aside by the cards and the cursor (find_pushers(),
// GrassPush), and the god rays they all draw over the grass (add_light()).
// Positions are in pixels of the 1920x1080 base viewport.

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

// The cards and the cursor push the grass aside, set by GrassPush. Each
// pusher is a rounded rect, push_rects[i] = (centre x, centre y, half width,
// half height), its corners rounded by PUSH_ROUNDING of its smaller half, and
// pushes with push_strengths[i], 0 to 1. Blades rooted inside it or within
// push_falloff pixels of its edge turn to point away from it, at full strength
// push_bend of the way. Only the first push_count are used. The arrays hold
// GrassPush.MAX_PUSHERS.
uniform vec4 push_rects[32];
uniform float push_strengths[32];
uniform int push_count = 0;
uniform float push_falloff = 40.0;
uniform float push_bend : hint_range(0.0, 1.0) = 0.8;
const float PUSH_ROUNDING = 0.5;
// Most pushers a pixel's blades react to (find_pushers()).
const int NEAR_PUSHERS = 4;

// Pixels from p to the edge of the pusher `rect` (negative inside), and in
// `away` the unit direction away from it: from its nearest edge, inside.
float pusher_distance(vec2 p, vec4 rect, out vec2 away) {
	float radius = min(rect.z, rect.w) * PUSH_ROUNDING;
	vec2 q = p - rect.xy;
	vec2 inner = rect.zw - radius;
	vec2 outside = q - clamp(q, -inner, inner);
	float out_length = length(outside);
	if (out_length > 0.001) {
		away = outside / out_length;
		return out_length - radius;
	}
	vec2 edge = inner - abs(q);
	away = edge.x < edge.y ? vec2(sign(q.x), 0.0) : vec2(0.0, sign(q.y));
	return -radius - min(edge.x, edge.y);
}

// The pushers that can reach a blade rooted within `reach` pixels of p, up to
// NEAR_PUSHERS (GrassPush lists the most important first): their rects in
// the columns of `rects`, their strengths in `strengths` (0 in unused
// slots). Found once per pixel, so each blade only checks these.
void find_pushers(vec2 p, float reach, out mat4 rects, out vec4 strengths) {
	rects = mat4(0.0);
	strengths = vec4(0.0);
	int found = 0;
	for (int i = 0; i < push_count && found < NEAR_PUSHERS; i++) {
		vec2 gap = abs(p - push_rects[i].xy) - push_rects[i].zw;
		if (max(gap.x, gap.y) > reach + push_falloff) {
			continue;
		}
		rects[found] = push_rects[i];
		strengths[found] = push_strengths[i];
		found++;
	}
}

// `dir`, of a blade rooted at `root`, turned away from the pushers found by
// find_pushers().
vec2 push_blade(vec2 root, vec2 dir, mat4 rects, vec4 strengths) {
	vec2 push = vec2(0.0);
	for (int i = 0; i < NEAR_PUSHERS; i++) {
		if (strengths[i] <= 0.0) {
			continue;
		}
		vec2 away;
		float d = pusher_distance(root, rects[i], away);
		push += away * strengths[i] * (1.0 - smoothstep(0.0, push_falloff, d));
	}
	float amount = min(length(push), 1.0) * push_bend;
	if (amount <= 0.0) {
		return dir;
	}
	vec2 to = normalize(push);
	float angle = atan(dir.x * to.y - dir.y * to.x, dot(dir, to)) * amount;
	float c = cos(angle);
	float s = sin(angle);
	return vec2(dir.x * c - dir.y * s, dir.x * s + dir.y * c);
}

// Places blade `k` of cell `c` (cells are `cell_size` pixels): its hash
// `seed` (for further per-blade randomness), `root`, unit direction `dir`
// (bent by the wind at `time`, then pushed aside by the pushers
// `push_rects_near` and `push_strengths_near` from find_pushers()) and length
// `len`, between `blade_length` and `blade_length * (1 - height_variation)`.
// Returns false when the cell grows no grass, so the blade isn't drawn.
// Pushing only turns a blade, never lengthens it, so it stays within reach of
// the cells the shaders search.
// `clumping`, 0 to 1, bunches the grass into tufts at random places: it pulls
// the cell's blades towards one clump centre anywhere in the cell (0 scatters
// them evenly, 1 grows them from one spot), and leaves a random share of
// cells bare (up to MAX_BARE_CELLS at 1), so some tufts touch and others
// have wide gaps. Clumps can't take blades from further away: a blade must
// stay within its own cell, the only cells the shaders search.
const float MAX_BARE_CELLS = 0.5;

bool place_blade(vec2 c, int k, float cell_size, float blade_length, float height_variation,
		float sway, float clumping, float time, mat4 push_rects_near, vec4 push_strengths_near,
		out vec2 seed, out vec2 root, out vec2 dir, out float len) {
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
	dir = push_blade(root, vec2(sin(angle), -cos(angle)), push_rects_near, push_strengths_near);
	len =blade_length * (1.0 - height_variation * hash12(seed + 2.9));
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
