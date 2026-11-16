// How a card is turned, lifted and moved (CardMotion), shared by the shaders
// that draw a card: card_motion.gdshader (the card and its face) and
// card_highlight.gdshader (its highlight, CardHighlight), so both move as one.
// CardMotion sets tilt, lift, offset and max_angle on both; each shader's owner
// sets card_size.

uniform vec2 card_size = vec2(160.0, 224.0);
// Where the mouse is on the card, from -1 (left or top edge) to 1. That point
// is pressed away from the viewer and the opposite edge lifts towards them.
uniform vec2 tilt = vec2(0.0);
// How high the card is off the table: 0 resting, 1 picked up, below 0 pressed
// in. A picked-up card is drawn lift_growth larger (0.1 is 10%).
uniform float lift = 0.0;
uniform float lift_growth = 0.08;
// How far from where it is the card is drawn, in global pixels: a card
// flying to its place is drawn behind it.
uniform vec2 offset = vec2(0.0);
// Radians the card turns by at full tilt (the mouse on an edge, or a fast
// drag), set by CardMotion.
uniform float max_angle = 0.14;
// How far the viewer is from the card, in card pixels: smaller is a stronger
// perspective.
uniform float view_distance = 700.0;

// Where the card draws `p`, a point relative to its centre in card pixels:
// turned by the tilt, in perspective, and grown by the lift. `z` is how far
// the point moved towards the viewer, in card pixels. Turning around the
// vertical axis by angle.x moves the left and right edges in depth, around
// the horizontal axis by angle.y the top and bottom.
vec2 project_card_point(vec2 p, out float z) {
	vec2 angle = tilt * max_angle;
	z = -p.x * sin(angle.x) - p.y * sin(angle.y);
	vec2 turned = p * cos(angle);
	return turned * view_distance / (view_distance - z) * (1.0 + lift * lift_growth);
}
