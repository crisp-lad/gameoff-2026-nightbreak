// The main menu's background image (MainMenu), tinted like a card's art
// (art_tint.gdshaderinc): only its light parts take the tint, and every pixel
// keeps its lightness, so the image keeps its contrast. The tint and its
// settings are the material's uniforms, set in main_menu.tscn.
shader_type canvas_item;

#include "res://cards/shaders/art_tint.gdshaderinc"

// The tint colour (art_tint_ab()), the same everywhere.
varying vec2 tint_ab;

void vertex() {
	tint_ab = art_tint_ab();
}

void fragment() {
	COLOR.rgb = apply_art_tint(COLOR.rgb, tint_ab);
}
