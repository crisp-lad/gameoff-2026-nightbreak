## What its card shows. On the front: its name, its background tinted by card
## type, its border by rarity, its type's icon (or Card.icon_override), and
## for each shift its stat, stat icon, shield and ability text. On the back:
## only Card.back_icon. A child of Card (card.tscn) that owns the card's labels
## and icons. It only reads the card's state and changes nothing on it except
## the colors of the card's panel stylebox. Card calls update_face() and
## update_labels() whenever something shown changes. The face refreshes itself
## on shifts, which change what is dimmed.
class_name CardFace extends Control

## Stat label colors when modifiers raise or lower a stat from its base value.
const BUFFED_STAT_COLOR := Color.GREEN
const DEBUFFED_STAT_COLOR := Color.RED
## Color of the life stat label while the card is damaged. It then shows the
## remaining life over the life stat.
const DAMAGED_STAT_COLOR := Color.ORANGE
## Opacity of the ability label and shield icon for the shift that won't
## trigger (Card.is_inactive_shift()), so the player sees which ability and
## protection apply now.
const INACTIVE_SHIFT_ALPHA := 0.35
## Icons next to the stats: the stat of the shift that triggers deals damage,
## the other one is the card's life (Card.get_damage(), Card.get_life()).
const DAMAGE_ICON : Texture2D = preload("res://assets/damage.svg")
const LIFE_ICON : Texture2D = preload("res://assets/life.svg")
## Space between a stat's icon and its number. Without the icon, the number
## moves left into the icon's place.
const STAT_ICON_GAP := 4.0
## Background color of the card for each card type. Dark enough that the
## white text stays readable.
const TYPE_COLORS : Dictionary[CardData.Type, Color] = {
	CardData.Type.CREATURE: Color(0.2, 0.42, 0.22),
	CardData.Type.MODIFIER: Color(0.2, 0.3, 0.55),
	CardData.Type.INSTANCE: Color(0.55, 0.48, 0.12),
}
## Icon shown in the middle of the card for each card type.
const TYPE_ICONS : Dictionary[CardData.Type, Texture2D] = {
	CardData.Type.CREATURE: preload("res://assets/creature.svg"),
	CardData.Type.MODIFIER: preload("res://assets/modifier.svg"),
	CardData.Type.INSTANCE: preload("res://assets/instance.svg"),
}
## Border color of the card for each rarity. Kept clear of Shift.COLORS, which
## the highlight borders use.
const RARITY_COLORS : Dictionary[CardData.Rarity, Color] = {
	CardData.Rarity.COMMON: Color(0.6, 0.6, 0.6),
	CardData.Rarity.UNCOMMON: Color(0.45, 0.85, 1.0),
	CardData.Rarity.RARE: Color(0.75, 0.4, 1.0),
	CardData.Rarity.LEGENDARY: Color(1.0, 0.55, 0.1),
}
## Background color of a face-down card.
const BACK_COLOR := Color(0.25, 0.12, 0.3)
## Border color of a face-down card, which hides its rarity.
const BACK_BORDER_COLOR := Color(0.8, 0.8, 0.8)

@onready var _card := get_parent() as Card
# Text shown on the card: the day stat and ability on top, the night ones at
# the bottom.
@onready var _day_stat_label : Label = $DayStat
@onready var _day_ability_label : Label = $DayAbility
@onready var _name_label : Label = $Name
@onready var _night_stat_label : Label = $NightStat
@onready var _night_ability_label : Label = $NightAbility
# DAMAGE_ICON or LIFE_ICON, left of each stat.
@onready var _day_stat_icon : TextureRect = $DayStatIcon
@onready var _night_stat_icon : TextureRect = $NightStatIcon
# A shield right of each stat, shown while the card is protected in that
# shift or will be (Card.shows_protection()), dimmed like the ability for the
# inactive shift.
@onready var _day_protected_icon : TextureRect = $DayProtectedIcon
@onready var _night_protected_icon : TextureRect = $NightProtectedIcon
# The card type's icon (TYPE_ICONS) or Card.icon_override, in the middle of
# the card, or Card.back_icon while it is face down.
@onready var _type_icon : Sprite2D = $Icon

# --- Lifecycle ---

func _ready() -> void:
	# Every card, in play or not, dims the ability of the shift that won't
	# trigger.
	EventBus.shifted.connect(func(_shift: Shift.Type) -> void: update_labels())

# --- Face ---

## Shows the card's front: its name, its background tinted by card type, its
## border by rarity and its icon picked by card type (unless
## Card.icon_override is set). Or, while it is face down, its back with no text
## and only Card.back_icon. Then updates the labels (update_labels()).
func update_face() -> void:
	var data := _card.data
	var style := _card.get_theme_stylebox(&"panel") as StyleBoxFlat
	_name_label.text = data.display_name if _card.revealed and data != null else ""
	if not _card.revealed:
		style.bg_color = BACK_COLOR
		style.border_color = BACK_BORDER_COLOR
		_type_icon.texture = _card.back_icon
	elif data != null:
		style.bg_color = TYPE_COLORS[data.type]
		style.border_color = RARITY_COLORS[data.rarity]
		_type_icon.texture = _card.icon_override if _card.icon_override != null else TYPE_ICONS[data.type]
	else:
		_type_icon.texture = null
	_type_icon.visible = _type_icon.texture != null
	update_labels()

# --- Labels ---

## Shows each shift's current stat (with modifiers), the shield icon
## (Card.shows_protection()), and its ability text, with the shield and text
## dimmed for the inactive shift. The stat is hidden on cards without stats,
## and everything on a face-down card.
## While the card is damaged, the life stat shows the remaining life over the
## full life. Each stat shows DAMAGE_ICON or LIFE_ICON, following the same
## shift as the dimmed ability (Card.is_inactive_shift()). Without either, it
## shows no icon and its number takes the icon's place.
func update_labels() -> void:
	_update_shift_labels(Shift.Type.DAY, _day_stat_label, _day_stat_icon, _day_protected_icon,
			_day_ability_label)
	_update_shift_labels(Shift.Type.NIGHT, _night_stat_label, _night_stat_icon,
			_night_protected_icon, _night_ability_label)

func _update_shift_labels(shift: Shift.Type, stat_label: Label, stat_icon: TextureRect,
		protected_icon: TextureRect, ability_label: Label) -> void:
	var revealed := _card.revealed
	var data := _card.data
	var inactive := _card.is_inactive_shift(shift)
	stat_label.visible = revealed and data != null and data.has_stats()
	stat_icon.visible = stat_label.visible and _has_current_shift()
	stat_label.position.x = stat_icon.position.x
	if stat_icon.visible:
		stat_label.position.x += stat_icon.size.x + STAT_ICON_GAP
	stat_icon.texture = LIFE_ICON if inactive else DAMAGE_ICON
	protected_icon.visible = revealed and _card.shows_protection(shift)
	var alpha := INACTIVE_SHIFT_ALPHA if inactive else 1.0
	protected_icon.modulate.a = alpha
	ability_label.visible = revealed
	var stat := _card.get_stat(shift)
	var base_stat := _card.get_base_stat(shift)
	stat_label.text = str(stat)
	var is_life := _card.has_active_shift() and inactive
	if is_life and _card.damage_taken > 0:
		stat_label.text = "%d/%d" % [stat - _card.damage_taken, stat]
		stat_label.add_theme_color_override("font_color", DAMAGED_STAT_COLOR)
	elif stat > base_stat:
		stat_label.add_theme_color_override("font_color", BUFFED_STAT_COLOR)
	elif stat < base_stat:
		stat_label.add_theme_color_override("font_color", DEBUFFED_STAT_COLOR)
	else:
		stat_label.remove_theme_color_override("font_color")
	var ability := _card.get_ability(shift)
	ability_label.text = ability.get_description(data, shift) if ability != null else ""
	ability_label.modulate.a = alpha

# True if the card has a shift its ability triggers for: its active shift in
# play, or the shift token's current one for any other card.
func _has_current_shift() -> bool:
	return _card.has_active_shift() \
			or (_card.shows_current_shift and ShiftToken.get_shift_token() != null)
