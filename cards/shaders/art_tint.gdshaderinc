// Tints a card's art in its type's colour (CardFace), for card_motion.gdshader
// (and the main menu's background, menu_background.gdshader):
// only the art's own copy of that shader sets tint_color; the card's material,
// which its text and icons draw with, leaves it transparent, and they are
// drawn unchanged.
//
// Tints only the light parts of the art and leaves the dark parts as they
// are. With `invert` on, it first swaps the art's light and dark parts, so
// black lines become light and tinted and a white background dark and
// untinted.
//
// Works in OKLab, where L is lightness as the eye sees it and a, b the
// colour. How much a pixel takes of the tint rises with its L, from none at
// tint_start to all of it at tint_full. The tint moves the pixel's colour and
// keeps its lightness, so the art keeps its contrast. Only the tint's colour
// counts, not its lightness, so a dark tint (the card type colours) tints as
// much as a light one of the same hue and saturation. Pure white can't hold
// any colour at its lightness, so the lightest pixels may darken by up to
// max_dimming to show the tint; 0 keeps every pixel's lightness exactly, and
// white then stays white. What still doesn't fit on screen is pulled back
// towards the pixel's own colour, never clamped per RGB channel, as that
// would change the lightness.
//
// The swap flips each pixel's L (to 1 - L) and keeps its colour, unlike
// inverting RGB, which would also turn each colour into its opposite (orange
// to blue). A strong colour may not fit on screen at its new lightness
// (bright yellow can't be near-black), so it loses what saturation doesn't
// fit.

// The art's tint, treated as sRGB like COLOR (2D in GL Compatibility draws in
// sRGB space). Transparent for none.
uniform vec4 tint_color : source_color = vec4(0.0);
// Swap light and dark before tinting.
uniform bool invert = false;
// 0 leaves the art as it is; 1 adds the tint's whole colour to the lightest
// pixels.
uniform float tint_strength : hint_range(0.0, 1.0) = 0.8;
// OKLab lightness where the tint starts (darker pixels are left alone) and
// where it reaches full strength.
uniform float tint_start : hint_range(0.0, 1.0) = 0.25;
uniform float tint_full : hint_range(0.0, 1.0) = 0.8;
// How much lightness the lightest pixels may lose to fit the tint.
uniform float max_dimming : hint_range(0.0, 0.5) = 0.0;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 linear_to_srgb(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// Björn Ottosson's OKLab, from and to linear sRGB.
vec3 linear_to_oklab(vec3 c) {
	vec3 lms = vec3(
			dot(c, vec3(0.4122214708, 0.5363325363, 0.0514459929)),
			dot(c, vec3(0.2119034982, 0.6806995451, 0.1073969566)),
			dot(c, vec3(0.0883024619, 0.2817188376, 0.6299787005)));
	// GLSL ES has no cbrt, and pow() is undefined below 0.
	lms = sign(lms) * pow(abs(lms), vec3(1.0 / 3.0));
	return vec3(
			dot(lms, vec3(0.2104542553, 0.7936177850, -0.0040720468)),
			dot(lms, vec3(1.9779984951, -2.4285922050, 0.4505937099)),
			dot(lms, vec3(0.0259040371, 0.7827717662, -0.8086757660)));
}

vec3 oklab_to_linear(vec3 lab) {
	vec3 lms = vec3(
			dot(lab, vec3(1.0, 0.3963377774, 0.2158037573)),
			dot(lab, vec3(1.0, -0.1055613458, -0.0638541728)),
			dot(lab, vec3(1.0, -0.0894841775, -1.2914855480)));
	lms = lms * lms * lms;
	return vec3(
			dot(lms, vec3(4.0767416621, -3.3077115913, 0.2309699292)),
			dot(lms, vec3(-1.2684380046, 2.6097574011, -0.3413193965)),
			dot(lms, vec3(-0.0041960863, -0.7034186147, 1.7076147010)));
}

// Whether a linear sRGB colour can be shown on screen.
bool in_gamut(vec3 c) {
	return all(greaterThanEqual(c, vec3(-0.0001))) && all(lessThanEqual(c, vec3(1.0001)));
}

// How far (0 to 1) a colour at lightness `l` can move from `from_ab` towards
// `to_ab` and stay on screen. `from_ab` must be on screen at `l`.
float fit_chroma(float l, vec2 from_ab, vec2 to_ab) {
	float inside = 0.0;
	float outside = 1.0;
	for (int i = 0; i < 6; i++) {
		float mid = (inside + outside) * 0.5;
		if (in_gamut(oklab_to_linear(vec3(l, mix(from_ab, to_ab, mid))))) {
			inside = mid;
		} else {
			outside = mid;
		}
	}
	return inside;
}

// The colour (OKLab a, b) the tint adds to the lightest pixels, at
// tint_strength. The same for every pixel, so the shader works it out per
// vertex rather than per pixel.
vec2 art_tint_ab() {
	return linear_to_oklab(srgb_to_linear(tint_color.rgb)).yz * tint_strength;
}

// `lab` with `tint_ab` added to its colour where it is light, in linear sRGB.
// `lab` must be on screen.
vec3 apply_highlight_tint(vec3 lab, vec2 tint_ab) {
	float weight = smoothstep(tint_start, tint_full, lab.x);
	if (weight <= 0.0) {
		return oklab_to_linear(lab);
	}
	vec2 target = lab.yz + tint_ab * weight;
	// The lightest lightness, down to max_dimming darker, at which the
	// target colour fits on screen. Room for colour grows as a light colour
	// darkens.
	float lightest = lab.x;
	if (max_dimming > 0.0 && !in_gamut(oklab_to_linear(vec3(lightest, target)))) {
		float fits = lab.x - max_dimming * weight;
		float too_light = lab.x;
		for (int i = 0; i < 6; i++) {
			float mid = (fits + too_light) * 0.5;
			if (in_gamut(oklab_to_linear(vec3(mid, target)))) {
				fits = mid;
			} else {
				too_light = mid;
			}
		}
		lightest = fits;
	}
	vec3 tinted = oklab_to_linear(vec3(lightest, target));
	if (in_gamut(tinted)) {
		return tinted;
	}
	// Still too strong even dimmed: as much colour as fits at that lightness.
	// The pixel's own colour may not fit there either once dimmed, so
	// start from grey.
	vec2 from_ab = lightest < lab.x ? vec2(0.0) : lab.yz;
	return oklab_to_linear(vec3(lightest, mix(from_ab, target, fit_chroma(lightest, from_ab, target))));
}

// `srgb` (an art pixel) swapped if `invert` and tinted by `tint_ab`
// (art_tint_ab()), in sRGB.
vec3 apply_art_tint(vec3 srgb, vec2 tint_ab) {
	vec3 lab = linear_to_oklab(srgb_to_linear(srgb));
	if (invert) {
		lab.x = 1.0 - lab.x;
		// Grey always fits on screen, so fit the colour starting from there.
		lab.yz *= fit_chroma(lab.x, vec2(0.0), lab.yz);
	}
	return linear_to_srgb(apply_highlight_tint(lab, tint_ab));
}
