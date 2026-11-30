## The game's text sizes and the look of its windows, on desktop and on a
## phone (MobileUi).
##
## Text: every text outside the card face (whose text scales with the card,
## card.tscn) and the full-screen main menu and credits (MainMenu, Credits)
## takes one of three sizes (FontSize), each about a third larger on a phone
## (MOBILE_FONT_SIZES):
## - BODY: window and HUD text and buttons, the tutorial's text, the hand
##   count and the discard pile's drop line. The theme's default size, so a
##   Control that sets none gets it.
## - HEADING: window titles (the theme's) and the tutorial's, the run
##   counter, the pile counts and the forecast label.
## - NUMBER: the round number and the damage numbers.
## A label that isn't BODY sets its size from font_size(), not a theme type
## variation: the phone theme can't be removed once merged, so in the tests a
## variation would show phone sizes on desktop nodes built after a phone test.
##
## Windows: every AcceptDialog and ConfirmationDialog looks like the
## tutorial's window (TutorialPopup, which takes window_style() for its
## panel): night blue with a gold border and a gold title in its title bar,
## and buttons of BUTTON_SIZE. Inside, tab pages and their tabs are shades
## of the same blue (PANEL_COLOR, TAB_COLORS), and scrolling lists have no
## background of their own.
##
## apply() merges the theme (create()) into Godot's default theme, so every
## Control and embedded window gets it; on a phone it also merges the phone
## theme (PHONE_THEME_PATH: button padding, tabs and scroll bars large
## enough to tap). Each scene that can come first calls it on creation.
class_name UiTheme extends RefCounted

enum FontSize { BODY, HEADING, NUMBER }

const FONT_SIZES : Dictionary[FontSize, int] = {
	FontSize.BODY: 28,
	FontSize.HEADING: 36,
	FontSize.NUMBER: 48,
}
## About 4/3 of FONT_SIZES, each a multiple of 4.
const MOBILE_FONT_SIZES : Dictionary[FontSize, int] = {
	FontSize.BODY: 36,
	FontSize.HEADING: 48,
	FontSize.NUMBER: 64,
}
const PHONE_THEME_PATH := "res://ui/mobile_ui_theme.tres"
## The main menu's colors: a dark night blue for a window, and gold for its
## border and title (and the tutorial's ring, TutorialPopup).
const WINDOW_COLOR := Color(0.05, 0.06, 0.1, 0.96)
const GOLD := Color(0.95, 0.8, 0.5)
## A panel inside a window (a tab's page), and its tabs by state: the
## selected tab is the page's color, so it reads as joined to it.
const PANEL_COLOR := Color(0.1, 0.12, 0.19)
const TAB_COLORS : Dictionary[StringName, Color] = {
	&"tab_selected": PANEL_COLOR,
	&"tab_hovered": Color(0.14, 0.16, 0.25),
	&"tab_unselected": Color(0.07, 0.08, 0.13),
}
## A tab's padding off a phone; the phone theme's tabs are larger.
const TAB_PADDING := Vector2(16.0, 8.0)
const BORDER_WIDTH := 3
const CORNER_RADIUS := 12
## The space between a window's border and its content.
const PADDING := 28
## How far a window's frame reaches past its content rect on the sides and
## bottom (the rest of PADDING is inside, as the dialog panel's margin), so
## the rounded corners never cut into the content. At the top it reaches
## just over the title bar: Godot keeps a tall window's title bar on screen,
## but not anything above it.
const FRAME_MARGIN := CORNER_RADIUS
## The height of a window's title bar, above its content, on desktop and on
## a phone.
const TITLE_HEIGHT := 56
const MOBILE_TITLE_HEIGHT := 64
## A window's buttons' least size, on desktop and on a phone.
const BUTTON_SIZE := Vector2(240.0, 64.0)
const MOBILE_BUTTON_SIZE := Vector2(360.0, 100.0)
## The space between a window's buttons, and between its parts.
const SPACING := 20
## A highlighted text's glow (create_highlight()): a soft gold outline round
## its letters that pulses from HIGHLIGHT_GLOW_MIN to HIGHLIGHT_GLOW_MAX
## pixels and back every HIGHLIGHT_GLOW_PERIOD seconds (pulse()).
const HIGHLIGHT_GLOW_COLOR := Color(GOLD, 0.18)
const HIGHLIGHT_GLOW_MIN := 0
const HIGHLIGHT_GLOW_MAX := 8
const HIGHLIGHT_GLOW_PERIOD := 1.6
## The color each icon is tinted (icon_color()), by its file. The icons cut
## from the hand-drawn sheet (tools/slice_icons.gd) are white with a dark
## outline, so the game gives each its color here: the tint multiplies the
## white and leaves the outline dark. An icon with no entry shows its own
## colors (the skull and the eye are white on purpose; the arrow, modifier and
## instance icons are colored SVGs). Each status keeps its color on its
## on-hit icon, and damage and armor on their stat badges.
const ICON_COLORS : Dictionary[String, Color] = {
	"res://assets/icons/sun.png": Color("ffd700"),
	"res://assets/icons/sun_token.png": Color("ffd700"),
	"res://assets/icons/moon.png": Color("dfe6ff"),
	"res://assets/icons/moon_token.png": Color("dfe6ff"),
	"res://assets/icons/damage.png": Color("e78f4aff"),
	"res://assets/icons/damage_badge.png": Color("e78f4aff"),
	"res://assets/icons/armor.png": Color("7fb0e0"),
	"res://assets/icons/armor_badge.png": Color("7fb0e0"),
	"res://assets/icons/life.png": Color("e04050"),
	"res://assets/icons/thorns.png": Color("00b55bff"),
	"res://assets/icons/pierce.png": Color("63aaffff"),
	"res://assets/icons/poison.png": Color("7cff4aff"),
	"res://assets/icons/poison_hit.png": Color("7cff4aff"),
	"res://assets/icons/brittle.png": Color("eb4d4bff"),
	"res://assets/icons/brittle_hit.png": Color("eb4d4bff"),
	"res://assets/icons/frail.png": Color("a957ffff"),
	"res://assets/icons/frail_hit.png": Color("a957ffff"),
	"res://assets/icons/hold.png": Color("f88179ff"),
	"res://assets/icons/creature.png": Color("f4ecd8"),
}

static var _applied := false
static var _phone_applied := false

## The size of `step` here: on a phone (MobileUi) or not.
static func font_size(step: FontSize) -> int:
	return (MOBILE_FONT_SIZES if MobileUi.enabled else FONT_SIZES)[step]

## A window's buttons' least size here: on a phone (MobileUi) or not.
static func button_size() -> Vector2:
	return MOBILE_BUTTON_SIZE if MobileUi.enabled else BUTTON_SIZE

## A window's background: night blue with a gold border, `padding` inside it.
## A thinner `border_width` suits a smaller panel (e.g. CardViewer's
## explanations).
static func window_style(padding := float(PADDING), border_width := BORDER_WIDTH) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = WINDOW_COLOR
	style.border_color = GOLD
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(padding)
	return style

## A new label showing `text` as something the player just earned (an
## unlock, announced by GameOverDialog and MainMenu): centered, in gold,
## with a gold glow round its letters that pulses (pulse()) once the label
## is in the tree. Named "Text".
static func create_highlight(text: String) -> Label:
	var label := Label.new()
	label.name = "Text"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override(&"font_color", GOLD)
	label.add_theme_color_override(&"font_outline_color", HIGHLIGHT_GLOW_COLOR)
	label.add_theme_constant_override(&"outline_size", HIGHLIGHT_GLOW_MIN)
	label.ready.connect(func() -> void:
		pulse(label, func(glow: int) -> void: label.add_theme_constant_override(&"outline_size", glow),
				HIGHLIGHT_GLOW_MIN, HIGHLIGHT_GLOW_MAX, HIGHLIGHT_GLOW_PERIOD), CONNECT_ONE_SHOT)
	return label

## Pulses a glow: calls `set_glow` with sizes from `min_size` to `max_size`
## and back every `period` seconds, in a loop bound to `node`, so it stops
## when `node` is freed and pauses with the tree. Purely visual, so it
## doesn't run while animations are off (Animations). Shared by the unlock
## highlight (create_highlight()) and GameOverDialog's Fight Boss button.
static func pulse(node: Node, set_glow: Callable, min_size: int, max_size: int, period: float) -> void:
	if not Animations.enabled:
		return
	var tween := node.create_tween().set_loops()
	tween.tween_method(set_glow, min_size, max_size, period / 2.0).set_trans(Tween.TRANS_SINE)
	tween.tween_method(set_glow, max_size, min_size, period / 2.0).set_trans(Tween.TRANS_SINE)

## The color the icon at `path` is tinted (ICON_COLORS), white for one that
## keeps its own colors.
static func icon_color(path: String) -> Color:
	return ICON_COLORS.get(path, Color.WHITE) as Color

## Tints `item`, which shows `texture`, in that icon's color (icon_color()).
## Sets self_modulate, so its modulate stays free for fading it.
static func tint_icon(item: CanvasItem, texture: Texture2D) -> void:
	item.self_modulate = icon_color(texture.resource_path)

## Makes `node` and every Control under it ignore the mouse, for something
## only shown, never clicked or hovered (the main menu's ShaderWarmup and
## FallingCards), so clicks reach what is behind it.
static func ignore_mouse(node: Node) -> void:
	var control := node as Control
	if control != null:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		ignore_mouse(child)

## `window`'s rect on screen as drawn, with its frame and title bar: its
## position and size leave them out. The frame is the window's embedded
## border, grown past that rect by its expand margins.
static func frame_rect(window: Window) -> Rect2:
	var rect := Rect2(window.position, window.size)
	var border := window.get_theme_stylebox(&"embedded_border") as StyleBoxFlat
	if border != null:
		rect = rect.grow_individual(border.expand_margin_left, border.expand_margin_top,
				border.expand_margin_right, border.expand_margin_bottom)
	return rect

## Merges the theme into the default theme: the desktop one the first time,
## and the phone one the first time while MobileUi.enabled. It lasts until
## the game quits, so call it before the first UI node is set up.
static func apply() -> void:
	var theme := ThemeDB.get_default_theme()
	if not _applied:
		_applied = true
		theme.merge_with(create(false))
	if MobileUi.enabled and not _phone_applied:
		_phone_applied = true
		theme.merge_with(create(true))

## The theme for desktop, or for a phone if `mobile` (which adds the phone
## theme's styles). Tests read it rather than merging it.
static func create(mobile: bool) -> Theme:
	var theme := Theme.new()
	if mobile:
		theme.merge_with(load(PHONE_THEME_PATH) as Theme)
	var sizes := MOBILE_FONT_SIZES if mobile else FONT_SIZES
	var title_height := MOBILE_TITLE_HEIGHT if mobile else TITLE_HEIGHT
	var button := MOBILE_BUTTON_SIZE if mobile else BUTTON_SIZE
	theme.default_font_size = sizes[FontSize.BODY]
	theme.set_font_size(&"title_font_size", &"Window", sizes[FontSize.HEADING])
	theme.set_color(&"title_color", &"Window", GOLD)
	theme.set_constant(&"title_height", &"Window", title_height)
	# The close button centred in the title bar, PADDING from the right edge.
	theme.set_constant(&"close_h_offset", &"Window", PADDING)
	theme.set_constant(&"close_v_offset", &"Window", title_height / 2 + 8)
	var frame := window_style()
	frame.set_expand_margin_all(FRAME_MARGIN)
	frame.expand_margin_top = title_height
	for style_name : StringName in [&"embedded_border", &"embedded_unfocused_border"]:
		theme.set_stylebox(style_name, &"Window", frame)
	# Opaque: an embedded window's own background is the project's grey
	# clear color, which shouldn't show through.
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(WINDOW_COLOR, 1.0)
	panel.set_content_margin_all(PADDING - FRAME_MARGIN)
	theme.set_stylebox(&"panel", &"AcceptDialog", panel)
	theme.set_constant(&"buttons_min_width", &"AcceptDialog", int(button.x))
	theme.set_constant(&"buttons_min_height", &"AcceptDialog", int(button.y))
	theme.set_constant(&"buttons_separation", &"AcceptDialog", SPACING)
	# Scrolling lists (CardGrid) show the window's background, not a grey box.
	theme.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())
	var page := StyleBoxFlat.new()
	page.bg_color = PANEL_COLOR
	theme.set_stylebox(&"panel", &"TabContainer", page)
	for theme_type : StringName in [&"TabContainer", &"TabBar"]:
		for style_name in TAB_COLORS:
			theme.set_stylebox(style_name, theme_type, _tab_style(theme, style_name, theme_type))
	return theme

# The tab style `style_name` of `theme_type` in TAB_COLORS' color: a copy of
# the phone theme's (merged into `theme`), keeping its padding, or else a new
# one with TAB_PADDING.
static func _tab_style(theme: Theme, style_name: StringName, theme_type: StringName) -> StyleBoxFlat:
	var style : StyleBoxFlat
	if theme.has_stylebox(style_name, theme_type):
		style = theme.get_stylebox(style_name, theme_type).duplicate() as StyleBoxFlat
	else:
		style = StyleBoxFlat.new()
		style.set_content_margin(SIDE_LEFT, TAB_PADDING.x)
		style.set_content_margin(SIDE_RIGHT, TAB_PADDING.x)
		style.set_content_margin(SIDE_TOP, TAB_PADDING.y)
		style.set_content_margin(SIDE_BOTTOM, TAB_PADDING.y)
		style.corner_radius_top_left = 6
		style.corner_radius_top_right = 6
	style.bg_color = TAB_COLORS[style_name]
	return style
