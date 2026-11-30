## The badge under one shift's stat on a card's face (CardFace, which
## creates one per shift): it places the stat's number and its damage or armor
## icon at the shift's corner, the day's top left and the night's bottom
## right, so the stat reads at a glance and the ability text gets the rest of
## the row.
##
## The badge is the stat's icon itself (CardFace sets it to DAMAGE_ICON or
## ARMOR_ICON), drawn at ICON_SCALE of its file's size and placed so that
## OVERHANG of it hangs off the card past both edges at the corner. The number
## keeps its own size whatever the icon's, and its digits centre on the icon's
## face (ICON_FACES: the disc behind the sword, the shield's middle). A label
## centres its line box, which has room for the font's accents above and its
## descenders below, so the digits' ink sits lower in it than its middle: the
## badge raises the label by that much (_digit_rise).
class_name StatBadge extends RefCounted

## The stat's icons: the shift that triggers deals damage, the other one is
## the card's armor then (Card.get_damage(), Card.get_armor()). Cut for the
## badge (tools/slice_icons.gd) larger than they show, so they stay
## sharp on a card zoomed in the card viewer.
const DAMAGE_ICON : Texture2D = preload("res://assets/icons/damage_badge.png")
const ARMOR_ICON : Texture2D = preload("res://assets/icons/armor_badge.png")
## The size the icons show at, as a fraction of their files'.
const ICON_SCALE := 0.4
## Where on each icon, in its file's pixels, the number's digits centre: the
## middle of the icon's solid area, where the number reads.
const ICON_FACES : Dictionary[Texture2D, Vector2] = {
	DAMAGE_ICON: Vector2(48.5, 53.0),
	ARMOR_ICON: Vector2(42.5, 52.5),
}
## How much of the icon hangs off the card past each edge at its corner, as
## a fraction of its size.
const OVERHANG := 0.1
## The digit whose ink the number centres on the face: one without a
## descender, so every number sits at the same height.
const REFERENCE_DIGIT := "0"

var shift : Shift.Type
var _stat : Label
var _icon : TextureRect
# How far below the middle of the stat's line box its digits' ink centres.
var _digit_rise : float

## A badge for `stat` and its `icon` (card.tscn's).
func _init(p_shift: Shift.Type, stat: Label, icon: TextureRect) -> void:
	shift = p_shift
	_stat = stat
	_icon = icon
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_digit_rise = get_digit_rise(stat)

## How far a badge reaches past a card's edges at its corner, at the card's
## scale (the same at both corners). CardFrame keeps room for it.
static func get_overhang() -> Vector2:
	var reach := Vector2.ZERO
	for icon : Texture2D in ICON_FACES:
		reach = reach.max(icon.get_size() * ICON_SCALE * OVERHANG)
	return reach

## Places the stat and its icon at the corner of a card of `card_size` (see
## the class comment). Returns the rect the icon covers, empty while it is
## hidden.
func place(card_size: Vector2) -> Rect2:
	if not _icon.visible:
		return Rect2()
	var item_size := _icon.texture.get_size() * ICON_SCALE
	var overhang := item_size * OVERHANG
	_icon.size = item_size
	_icon.position = card_size + overhang - item_size if shift == Shift.Type.NIGHT else -overhang
	var centre := _icon.position + ICON_FACES[_icon.texture] * ICON_SCALE
	_stat.size = _stat.get_minimum_size()
	_stat.position = centre - _stat.size / 2.0 - Vector2(0.0, _digit_rise)
	return Rect2(_icon.position, _icon.size)

## How far below the middle of `stat`'s line box (the font's height) the ink
## of REFERENCE_DIGIT centres, from the glyph's bounds below the baseline.
## Raise a label by it to centre its digits on something (CardFace's life).
static func get_digit_rise(stat: Label) -> float:
	var font := stat.get_theme_font(&"font")
	var font_size := stat.get_theme_font_size(&"font_size")
	var server := TextServerManager.get_primary_interface()
	var rid := font.get_rids()[0]
	var glyph := server.font_get_glyph_index(rid, font_size, REFERENCE_DIGIT.unicode_at(0), 0)
	var top := server.font_get_glyph_offset(rid, Vector2i(font_size, 0), glyph).y
	var height := server.font_get_glyph_size(rid, Vector2i(font_size, 0), glyph).y
	return font.get_ascent(font_size) + top + height / 2.0 - font.get_height(font_size) / 2.0
