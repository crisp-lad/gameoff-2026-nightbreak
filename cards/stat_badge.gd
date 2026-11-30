## The badge under one shift's stat on a card's face (CardFace, which
## creates one per shift): it places the stat's number and its damage or armor
## icon at the shift's corner, the day's top left and the night's bottom
## right, so the stat reads at a glance and the ability text gets the rest of
## the row.
##
## The number is centred on a point INSET in from both edges at the corner,
## so the badge hangs about half off the card. The badge is the stat's icon
## itself (CardFace sets it to DAMAGE_ICON or ARMOR_ICON), drawn at
## ICON_SCALE of its file's size, with the point the number centres on
## (ICON_FACES: the disc behind the sword, the shield's middle) there. A card with no shift its
## ability triggers for shows no icon (CardFace._has_current_shift()), and
## the badge draws a circle in the shift's colors (FILL_COLORS,
## BORDER_COLORS) in its place. The badge ignores the mouse, like the labels.
class_name StatBadge extends Control

## The stat's icons: the shift that triggers deals damage, the other one is
## the card's armor then (Card.get_damage(), Card.get_armor()). Cut for the
## badge (tools/slice_icons.gd) at twice the size they show, so they stay
## sharp on a card zoomed in the card viewer.
const DAMAGE_ICON : Texture2D = preload("res://assets/icons/damage_badge.png")
const ARMOR_ICON : Texture2D = preload("res://assets/icons/armor_badge.png")
## The size the icons show at, as a fraction of their files'.
const ICON_SCALE := 0.5
## Where on each icon, as shown, the number centres: the middle of the
## icon's solid area, where the number reads.
const ICON_FACES : Dictionary[Texture2D, Vector2] = {
	DAMAGE_ICON: Vector2(22.75, 27.25),
	ARMOR_ICON: Vector2(21.25, 26.25),
}
## How far in from both edges the number's centre is.
const INSET := 14.0
## The circle shown without an icon: its size and colors, the sun's gold by
## day and the night's blue.
const CIRCLE_SIZE := 52.0
const FILL_COLORS : Dictionary[Shift.Type, Color] = {
	Shift.Type.DAY: Color(0.85, 0.6, 0.1),
	Shift.Type.NIGHT: Color(0.12, 0.16, 0.45),
}
const BORDER_COLORS : Dictionary[Shift.Type, Color] = {
	Shift.Type.DAY: Color(1.0, 0.88, 0.45),
	Shift.Type.NIGHT: Color(0.87, 0.9, 1.0),
}
const BORDER_WIDTH := 3.0

var shift : Shift.Type
var _stat : Label
var _icon : TextureRect

## A badge for `stat` and its `icon` (card.tscn's), hidden until place()
## shows it.
func _init(p_shift: Shift.Type, stat: Label, icon: TextureRect) -> void:
	shift = p_shift
	_stat = stat
	_icon = icon
	name = "DayBadge" if shift == Shift.Type.DAY else "NightBadge"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

## How far any badge reaches past a card's edges, at the card's scale: past
## its top left corner (the day badge) if `top_left`, else past its bottom
## right corner (the night badge). CardFrame keeps room for it.
static func get_overhang(top_left: bool) -> Vector2:
	var reach := Vector2.ONE * (CIRCLE_SIZE / 2.0 - INSET)
	for icon : Texture2D in ICON_FACES:
		var face := ICON_FACES[icon]
		var past := face if top_left else icon.get_size() * ICON_SCALE - face
		reach = reach.max(past - Vector2.ONE * INSET)
	return reach

## Places the stat and its icon at the corner of a card of `card_size` (see
## the class comment), the circle showing only while the stat shows without
## an icon. Returns the rect the badge covers, empty while the stat is hidden.
func place(card_size: Vector2) -> Rect2:
	var night := shift == Shift.Type.NIGHT
	var inward := -1.0 if night else 1.0
	var point := (card_size if night else Vector2.ZERO) + Vector2.ONE * INSET * inward
	_stat.size = _stat.get_minimum_size()
	_stat.position = point - _stat.size / 2.0
	visible = _stat.visible and not _icon.visible
	if _icon.visible:
		_icon.size = _icon.texture.get_size() * ICON_SCALE
		_icon.position = point - ICON_FACES[_icon.texture]
		return Rect2(_icon.position, _icon.size)
	size = Vector2.ONE * CIRCLE_SIZE
	position = point - size / 2.0
	return Rect2(position, size) if visible else Rect2()

func _draw() -> void:
	var centre := size / 2.0
	var radius := size.x / 2.0
	draw_circle(centre, radius, FILL_COLORS[shift], true, -1.0, true)
	draw_circle(centre, radius - BORDER_WIDTH / 2.0, BORDER_COLORS[shift], false, BORDER_WIDTH, true)
