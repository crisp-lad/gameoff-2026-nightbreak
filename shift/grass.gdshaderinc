// Helpers shared by the grass background shaders (ShiftBackground). Positions
// are in pixels of the 1920x1080 base viewport.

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

// Coverage (0 to 1, antialiased over one pixel) of a blade that grows from
// `root` along the unit vector `dir` for `len` pixels, `width` wide at the
// root and pointed at the tip. `t` returns how far along the blade p is.
float blade(vec2 p, vec2 root, vec2 dir, float len, float width, out float t) {
	vec2 pa = p - root;
	t = clamp(dot(pa, dir) / len, 0.0, 1.0);
	float d = length(pa - dir * len * t);
	float half_width = 0.5 * width * (1.0 - t);
	return clamp(half_width - d + 0.5, 0.0, 1.0);
}
