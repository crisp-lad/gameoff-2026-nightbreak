## Compiles the game's shaders while the main menu shows, so the first fight
## doesn't stutter when each is first drawn. The GL Compatibility renderer
## compiles a shader the first time something draws with it, and in a browser
## (WebGL through ANGLE) that can stall a frame for a fraction of a second: the
## first card, its first tilt, its first glow and the grass background would
## each jitter once.
##
## So for WARMUP_FRAMES it draws a real card, revealed, with the card's shader
## (CardMotion.SHADER) on it and its children and a glow (CardHighlight), and
## a rect with the grass background's material (GRASS_MATERIAL). It has to be a
## real card because each way of drawing (the card's stylebox, its text, its
## art) builds its own variant of the shader. A hidden node is never drawn, so
## it never compiles anything: the menu puts this node first, under its opaque
## Background, which hides it (2D draws everything, covered or not). Nothing in
## it takes the mouse, so a click during those frames reaches the menu.
##
## Compiled shaders last as long as the game runs, so it only warms up once
## (warmed_up), not again when the credits return to the menu. A new shader
## the game draws is added here too.
class_name ShaderWarmup extends Control

## How many frames it draws before freeing itself.
const WARMUP_FRAMES := 3
## The grass background's material (ShiftBackground, shift_token.tscn).
const GRASS_MATERIAL : Material = preload("res://shift/grass_sketch_material.tres")

## True once a warm-up has started in this run of the game.
static var warmed_up := false

## Adds a warm-up under `menu`'s other children, unless one already ran.
static func add_to(menu: Control) -> void:
	if warmed_up:
		return
	warmed_up = true
	var warmup := ShaderWarmup.new()
	menu.add_child(warmup)
	menu.move_child(warmup, 0)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grass := ColorRect.new()
	grass.material = GRASS_MATERIAL
	grass.size = Vector2(64.0, 64.0)
	add_child(grass)
	var card := Card.create_for_display(_pick_creature())
	add_child(card)
	var card_material := ShaderMaterial.new()
	card_material.shader = CardMotion.SHADER
	card.material = card_material
	card.highlight_now = true
	_ignore_mouse(self)
	for i in WARMUP_FRAMES:
		await get_tree().process_frame
	queue_free()

# The first creature in the card pool, so its stats and their icons are
# drawn too. Loads the pool's files one by one, not the whole pool
# (ResourceFolder.load_all()), so the menu's first frame isn't delayed.
func _pick_creature() -> CardData:
	for path in ResourceFolder.list_paths(StartingDeck.CARD_DIR):
		var data := load(path) as CardData
		if data != null and data.type == CardData.Type.CREATURE:
			return data
	return null

func _ignore_mouse(node: Node) -> void:
	var control := node as Control
	if control != null:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)
