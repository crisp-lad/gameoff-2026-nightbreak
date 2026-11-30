## The icons drawn over a card's face, centred on it (a child of CardFace,
## added last so it draws over the labels): the forecast's SKULL_ICON over a
## creature it expects to die and EYE_ICON over a face-down card it expects to
## be revealed, and HOLD_ICON over a creature the player holds back
## (Card.held_back), except while the skull is shown there. CardFace calls
## update() whenever it redraws the face. It ignores the mouse, like the
## labels.
class_name CardOverlay extends Control

## A skull: the creature is expected to die.
const SKULL_ICON : Texture2D = preload("res://assets/icons/skull.png")
const EYE_ICON : Texture2D = preload("res://assets/icons/eye.png")
## The width of SKULL_ICON and EYE_ICON, as a fraction of the card's, so they
## scale with the card on a phone.
const FORECAST_ICON_WIDTH := 0.6
## A crossed-out sword: the creature won't attack.
const HOLD_ICON : Texture2D = preload("res://assets/icons/hold.png")
## The width of HOLD_ICON, as a fraction of the card's.
const HOLD_ICON_WIDTH := 0.45

var _skull : TextureRect
var _eye : TextureRect
var _hold : TextureRect

## An overlay for a card of `card_size`, its icons hidden until update().
func _init(card_size: Vector2) -> void:
	name = "Overlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = card_size
	_hold = _add_icon("Hold", HOLD_ICON, HOLD_ICON_WIDTH)
	_skull = _add_icon("Skull", SKULL_ICON, FORECAST_ICON_WIDTH)
	_eye = _add_icon("Eye", EYE_ICON, FORECAST_ICON_WIDTH)

## Shows the icons `card` needs, with `forecast` shown on it (or null).
func update(card: Card, forecast: CardForecast) -> void:
	_skull.visible = forecast != null and forecast.killed and card.revealed
	_eye.visible = forecast != null and forecast.revealed and not card.revealed
	_hold.visible = card.held_back and card.revealed and not _skull.visible

# Adds `texture` centred on the card, `width_fraction` of its width.
func _add_icon(icon_name: String, texture: Texture2D, width_fraction: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = icon_name
	icon.texture = texture
	UiTheme.tint_icon(icon, texture)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var width := size.x * width_fraction
	icon.size = Vector2(width, width)
	icon.position = (size - icon.size) / 2.0
	icon.visible = false
	add_child(icon)
	return icon
