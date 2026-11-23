## What its card shows. On the front: its name, its background tinted by card
## type, or CardData.art (or Card.default_art) over it, tinted in the same
## color (_type_color()), its border by rarity,
## its type's icon (hidden by art), and for each shift its stat, stat icon, armor, thorns, poison, shield, pierce and ability text. Each shift has a row
## at its edge of the card (day at the top, night at the bottom): the stat
## and, on the same row right of it, the ability, right-aligned on one line
## with its icons (AbilityText.to_bbcode()); the shield, armor, thorns, poison and pierce go on
## a row next to it, towards the middle, which the ability only makes room
## for if it wraps (_layout_shift_rows()). The name sits
## a quarter of the way up from the bottom. Over art, the top text is dark
## and the bottom text light (_art_top_theme). On the back: only
## Card.back_art, in Art. A child of Card (card.tscn) that owns the card's labels
## and icons, and sets its sibling Art (first in the card, so the highlight
## borders draw over it). The art draws with its own copy of the card's shader
## (CardMotion.SHADER), which tints it (art_tint.gdshaderinc) and moves it
## with the card. It only reads the card's state and changes nothing on it except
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
## Opacity of the ability label, armor, thorns, poison, shield and pierce icon
## for the shift that won't trigger (Card.is_inactive_shift()), so the player
## sees which ability, armor, thorns, poison, protection and piercing apply
## now.
const INACTIVE_SHIFT_ALPHA := 0.35
## Icons next to the stats: the stat of the shift that triggers deals damage,
## the other one is the card's life (Card.get_damage(), Card.get_life()).
const DAMAGE_ICON : Texture2D = preload("res://assets/icons/damage.svg")
const LIFE_ICON : Texture2D = preload("res://assets/icons/life.svg")
## The armor icon (card.tscn's), and the icon it turns into while the armor
## is negative, showing the brittleness instead (Card.get_armor()).
const ARMOR_ICON : Texture2D = preload("res://assets/icons/armor.svg")
const BRITTLE_ICON : Texture2D = preload("res://assets/icons/brittle.svg")
## Space between the items of a row: a stat's icon and its number, and the
## shield, armor icon and armor, thorns icon and thorns, poison icon and
## poison, pierce icon. A hidden item leaves no gap: without the
## stat icon, the number moves left into its place.
const STAT_ICON_GAP := 4.0
## Background color of the card for each card type, and the tint of its art.
## Dark enough that the white text stays readable. The tint only takes the
## color's hue and saturation, not its lightness (art_tint.gdshaderinc).
const TYPE_COLORS : Dictionary[CardData.Type, Color] = {
	CardData.Type.CREATURE: Color(0.2, 0.42, 0.22),
	CardData.Type.MODIFIER: Color(0.2, 0.3, 0.55),
	CardData.Type.INSTANCE: Color(0.55, 0.48, 0.12),
}
## Used in place of TYPE_COLORS on the monster's starting card
## (Card.type_color_override, set by Monster).
const MONSTER_STARTING_COLOR := Color(1.0, 1.0, 1.0, 1.0)
## Icon shown in the middle of the card for each card type.
const TYPE_ICONS : Dictionary[CardData.Type, Texture2D] = {
	CardData.Type.CREATURE: preload("res://assets/icons/creature.svg"),
	CardData.Type.MODIFIER: preload("res://assets/icons/modifier.svg"),
	CardData.Type.INSTANCE: preload("res://assets/icons/instance.svg"),
}
## Border color of the card for each rarity. Kept clear of Shift.COLORS, which
## the highlight borders use.
const RARITY_COLORS : Dictionary[CardData.Rarity, Color] = {
	CardData.Rarity.COMMON: Color(0.6, 0.6, 0.6),
	CardData.Rarity.UNCOMMON: Color(0.45, 0.85, 1.0),
	CardData.Rarity.RARE: Color(0.75, 0.4, 1.0),
	CardData.Rarity.LEGENDARY: Color(1.0, 0.55, 0.1),
	CardData.Rarity.BOSS: Color(0.9, 0.1, 0.25),
}
## Background color of a face-down card.
const BACK_COLOR := Color(0.25, 0.12, 0.3)
## Border color of a face-down card, which hides its rarity.
const BACK_BORDER_COLOR := Color(0.8, 0.8, 0.8)
## Space between the ability and the row it sits right of (the stat, or the
## shield, armor, thorns, poison and pierce when it wraps).
const ABILITY_GAP := 6.0
## Space left free at the card's right edge, as at its left (the stat icon's x).
const TEXT_MARGIN := 8.0

## Text colors on a card with art: card art is light at the top and dark at
## the bottom, so the day text (the top rows) is dark, and the name and the
## night text (the bottom rows) light; on art swapped by Card.invert_art,
## the other way round. A Theme on the label, not a color override, so the stat's own overrides (BUFFED_STAT_COLOR...) still win and
## removing them falls back to these.
static var _art_top_theme := _text_theme(Color.BLACK)
static var _art_bottom_theme := _text_theme(Color.WHITE)

@onready var _card := get_parent() as Card
@onready var _art : TextureRect = _card.get_node(^"Art")
@onready var _name_label : Label = $Name
# Each shift's labels and icons: the day ones on top, the night ones at the
# bottom.
@onready var _shift_nodes : Dictionary[Shift.Type, ShiftNodes] = {
	Shift.Type.DAY: ShiftNodes.new(self, "Day"),
	Shift.Type.NIGHT: ShiftNodes.new(self, "Night"),
}
# The card type's icon (TYPE_ICONS), in the middle of the card.
@onready var _type_icon : Sprite2D = $Icon

# --- Lifecycle ---

func _ready() -> void:
	# Every card, in play or not, dims the ability of the shift that won't
	# trigger.
	EventBus.shifted.connect(func(_shift: Shift.Type) -> void: update_labels())
	# Before the card's _ready, which shows the face, and before CardMotion
	# looks for the items with their own copy of its shader.
	var art_material := ShaderMaterial.new()
	art_material.shader = CardMotion.SHADER
	_art.material = art_material

# --- Face ---

## Shows the card's front: its name, its background tinted by card type, its
## art (CardData.art, or else Card.default_art) if it has any, tinted in the
## same color, its border by rarity and its icon picked by card type (unless
## it has art), the art's light and dark swapped if Card.invert_art. Or,
## while it is face down, its back with no text or icon and only
## Card.back_art, untinted and unswapped, in place of the art. Then updates the labels
## (update_labels()).
func update_face() -> void:
	var data := _card.data
	var style := _card.get_theme_stylebox(&"panel") as StyleBoxFlat
	_name_label.text = data.display_name if _card.revealed and data != null else ""
	_art.texture = null
	_type_icon.texture = null
	var tint := Color.TRANSPARENT
	if not _card.revealed:
		_art.texture = _card.back_art
		style.bg_color = BACK_COLOR
		style.border_color = BACK_BORDER_COLOR
	elif data != null:
		_art.texture = data.art if data.art != null else _card.default_art
		tint = _type_color()
		style.bg_color = tint
		style.border_color = RARITY_COLORS[data.rarity]
		if _art.texture == null:
			_type_icon.texture = TYPE_ICONS[data.type]
	var art_material := _art.material as ShaderMaterial
	art_material.set_shader_parameter(&"tint_color", tint)
	art_material.set_shader_parameter(&"invert", _card.revealed and _card.invert_art)
	_art.visible = _art.texture != null
	_type_icon.visible = _type_icon.texture != null
	_set_text_style(_art.visible)
	update_labels()

# The face-up card's background and art tint: its type's color
# (TYPE_COLORS), or Card.type_color_override if it has one.
func _type_color() -> Color:
	if _card.type_color_override.a > 0.0:
		return _card.type_color_override
	return TYPE_COLORS[_card.data.type]

# Gives every label the art text colors (_art_top_theme, _art_bottom_theme),
# swapped on swapped art (Card.invert_art), or the plain style without art.
func _set_text_style(on_art: bool) -> void:
	var top_theme := _art_top_theme
	var bottom_theme := _art_bottom_theme
	if _card.invert_art:
		top_theme = _art_bottom_theme
		bottom_theme = _art_top_theme
	for shift : Shift.Type in _shift_nodes:
		var nodes := _shift_nodes[shift]
		var text_theme := top_theme if shift == Shift.Type.DAY else bottom_theme
		for label : Control in [nodes.stat, nodes.armor, nodes.thorns, nodes.poison, nodes.ability]:
			label.theme = text_theme if on_art else null
	_name_label.theme = bottom_theme if on_art else null

# The ability labels are RichTextLabels (for icons), whose text color is
# default_color.
static func _text_theme(color: Color) -> Theme:
	var text_theme := Theme.new()
	text_theme.set_color(&"font_color", &"Label", color)
	text_theme.set_color(&"default_color", &"RichTextLabel", color)
	return text_theme

# --- Labels ---

## Shows each shift's current stat (with modifiers), its armor, thorns and
## poison (Card.get_armor(), Card.get_thorns(), Card.get_poison(), each
## hidden at 0; negative armor as brittleness, with BRITTLE_ICON), the shield icon (Card.shows_protection()), the pierce icon
## (Card.pierces_protection()) and its ability text, with the armor, thorns,
## poison, shield, pierce and text
## dimmed for the
## inactive shift. The stat is hidden on cards without stats,
## and everything on a face-down card.
## While the card is damaged, the life stat shows the remaining life over the
## full life. Each stat shows DAMAGE_ICON or LIFE_ICON, following the same
## shift as the dimmed ability (Card.is_inactive_shift()). Without either, it
## shows no icon and its number takes the icon's place.
func update_labels() -> void:
	for shift : Shift.Type in _shift_nodes:
		_update_shift_labels(shift, _shift_nodes[shift])

func _update_shift_labels(shift: Shift.Type, nodes: ShiftNodes) -> void:
	var stat_label := nodes.stat
	var stat_icon := nodes.stat_icon
	var ability_label := nodes.ability
	var revealed := _card.revealed
	var data := _card.data
	var inactive := _card.is_inactive_shift(shift)
	stat_label.visible = revealed and data != null and data.has_stats()
	stat_icon.visible = stat_label.visible and _has_current_shift()
	stat_icon.texture = LIFE_ICON if inactive else DAMAGE_ICON
	var alpha := INACTIVE_SHIFT_ALPHA if inactive else 1.0
	nodes.protected_icon.visible = revealed and _card.shows_protection(shift)
	nodes.protected_icon.modulate.a = alpha
	nodes.pierce_icon.visible = revealed and _card.pierces_protection(shift)
	nodes.pierce_icon.modulate.a = alpha
	var armor := _card.get_armor(shift) if revealed else 0
	nodes.armor_icon.texture = BRITTLE_ICON if armor < 0 else ARMOR_ICON
	_show_amount(nodes.armor_icon, nodes.armor, absi(armor), alpha)
	_show_amount(nodes.thorns_icon, nodes.thorns, _card.get_thorns(shift) if revealed else 0, alpha)
	_show_amount(nodes.poison_icon, nodes.poison, _card.get_poison(shift) if revealed else 0, alpha)
	ability_label.visible = revealed
	var stat := _card.get_stat(shift)
	var base_stat := _card.get_base_stat(shift)
	var is_life := _card.has_active_shift() and inactive
	# As life, the stat shows Card.get_max_life() (never below 1); the color
	# still compares the stat itself, so a lowered life shows as debuffed.
	var shown := _card.get_max_life(Shift.opposite(shift)) if is_life else stat
	stat_label.text = str(shown)
	if is_life and _card.damage_taken > 0:
		stat_label.text = "%d/%d" % [shown - _card.damage_taken, shown]
		stat_label.add_theme_color_override("font_color", DAMAGED_STAT_COLOR)
	elif stat > base_stat:
		stat_label.add_theme_color_override("font_color", BUFFED_STAT_COLOR)
	elif stat < base_stat:
		stat_label.add_theme_color_override("font_color", DEBUFFED_STAT_COLOR)
	else:
		stat_label.remove_theme_color_override("font_color")
	var ability := _card.get_ability(shift)
	ability_label.text = AbilityText.to_bbcode(ability.get_description(data, shift)) \
			if ability != null else ""
	ability_label.modulate.a = alpha
	_layout_shift_rows(nodes)

# Shows `amount` (armor, thorns or poison) in `label` next to `icon`, both at `alpha`
# opacity, or hides both at 0.
static func _show_amount(icon: TextureRect, label: Label, amount: int, alpha: float) -> void:
	icon.visible = amount > 0
	label.visible = icon.visible
	label.text = str(amount)
	icon.modulate.a = alpha
	label.modulate.a = alpha

## What the card's row for `shift` shows, for the card viewer to explain
## (AbilityText.get_face_text()), left to right: its stat as damage or life,
## or as the day or night stat when it shows no stat icon, then its shield,
## its armor, its thorns, its poison and its pierce. None for a face-down
## card or one without stats, shield, armor, thorns, poison and pierce.
func get_shown_icons(shift: Shift.Type) -> Array[AbilityText.FaceIcon]:
	var nodes := _shift_nodes[shift]
	var shown : Array[AbilityText.FaceIcon] = []
	if nodes.stat_icon.visible:
		shown.append(AbilityText.FaceIcon.LIFE if nodes.stat_icon.texture == LIFE_ICON
				else AbilityText.FaceIcon.DAMAGE)
	elif nodes.stat.visible:
		shown.append(AbilityText.FaceIcon.DAY_STAT if shift == Shift.Type.DAY
				else AbilityText.FaceIcon.NIGHT_STAT)
	if nodes.protected_icon.visible:
		shown.append(AbilityText.FaceIcon.PROTECT)
	if nodes.armor_icon.visible:
		shown.append(AbilityText.FaceIcon.BRITTLE if nodes.armor_icon.texture == BRITTLE_ICON
				else AbilityText.FaceIcon.ARMOR)
	if nodes.thorns_icon.visible:
		shown.append(AbilityText.FaceIcon.THORNS)
	if nodes.poison_icon.visible:
		shown.append(AbilityText.FaceIcon.POISON)
	if nodes.pierce_icon.visible:
		shown.append(AbilityText.FaceIcon.PIERCE)
	return shown

# True if the card has a shift its ability triggers for: its active shift in
# play, or the shift token's current one for any other card.
func _has_current_shift() -> bool:
	return _card.has_active_shift() \
			or (_card.shows_current_shift and ShiftToken.get_shift_token() != null)

# --- Layout ---

# Lays out one shift's two rows from the card's left edge (the stat icon's x),
# each item after the visible ones before it: the stat row (icon, number) and,
# below the day stat or above the night one (card.tscn), the defense row
# (shield, armor icon, armor, thorns icon, thorns, poison icon, poison, pierce icon). The ability sits on the
# stat's row, right of the stat, and wraps away from the card's edge. Only if
# it wraps does it reach the defense row's line, so only then does it move
# right of the defense row too: a full defense row (shield, armor, thorns, poison, pierce)
# would otherwise squeeze a one-line ability until it wraps.
func _layout_shift_rows(nodes: ShiftNodes) -> void:
	var left := nodes.stat_icon.position.x
	var stat_end := _layout_row([nodes.stat_icon, nodes.stat], left)
	var defense_end := _layout_row([nodes.protected_icon, nodes.armor_icon, nodes.armor,
			nodes.thorns_icon, nodes.thorns, nodes.poison_icon, nodes.poison, nodes.pierce_icon], left)
	_place_ability(nodes.ability, stat_end, left)
	if defense_end > stat_end and nodes.ability.get_line_count() > 1:
		_place_ability(nodes.ability, defense_end, left)

# Places `ability` ABILITY_GAP right of `row_end` (at `left` if the row is
# empty), stretching to TEXT_MARGIN from the card's right edge.
func _place_ability(ability: RichTextLabel, row_end: float, left: float) -> void:
	ability.position.x = row_end + ABILITY_GAP if row_end > left else left
	ability.size.x = size.x - TEXT_MARGIN - ability.position.x

# Places the visible `items` left to right from `left`, STAT_ICON_GAP apart,
# each label as wide as its text. Returns where the last one ends, or `left`
# if none is visible.
func _layout_row(items: Array[Control], left: float) -> float:
	var x := left
	for item in items:
		if not item.visible:
			continue
		item.position.x = x
		if item is Label:
			item.size.x = item.get_minimum_size().x
		x += item.size.x + STAT_ICON_GAP
	return x - STAT_ICON_GAP if x > left else left

## One shift's labels and icons, found by their names in card.tscn (e.g.
## "DayStat", "NightStat").
class ShiftNodes extends RefCounted:
	## The stat (with modifiers), or the remaining life over the full life
	## while the card is damaged.
	var stat : Label
	## DAMAGE_ICON or LIFE_ICON, left of the stat.
	var stat_icon : TextureRect
	## The armor (Card.get_armor()) and its icon, left of the shield. While
	## the armor is negative, the brittleness and BRITTLE_ICON.
	var armor : Label
	var armor_icon : TextureRect
	## The thorns (Card.get_thorns()) and their icon, right of the armor.
	var thorns : Label
	var thorns_icon : TextureRect
	## The poison (Card.get_poison()) and its icon, right of the thorns.
	var poison : Label
	var poison_icon : TextureRect
	## An arrow through a shield, right of the poison, shown while the card
	## pierces protection in this shift (Card.pierces_protection()).
	var pierce_icon : TextureRect
	## A shield right of the stat, shown while the card is protected in this
	## shift or will be (Card.shows_protection()).
	var protected_icon : TextureRect
	## The ability's description, with its icons (AbilityText.to_bbcode()).
	var ability : RichTextLabel

	func _init(face: Node, prefix: String) -> void:
		stat = face.get_node(prefix + "Stat") as Label
		stat_icon = face.get_node(prefix + "StatIcon") as TextureRect
		armor = face.get_node(prefix + "Armor") as Label
		armor_icon = face.get_node(prefix + "ArmorIcon") as TextureRect
		thorns = face.get_node(prefix + "Thorns") as Label
		thorns_icon = face.get_node(prefix + "ThornsIcon") as TextureRect
		poison = face.get_node(prefix + "Poison") as Label
		poison_icon = face.get_node(prefix + "PoisonIcon") as TextureRect
		pierce_icon = face.get_node(prefix + "PierceIcon") as TextureRect
		protected_icon = face.get_node(prefix + "ProtectedIcon") as TextureRect
		ability = face.get_node(prefix + "Ability") as RichTextLabel
