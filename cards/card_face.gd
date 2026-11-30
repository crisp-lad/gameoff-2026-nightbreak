## What its card shows. On the front: its name, its background tinted by card
## type, and its art over it (CardData.art, or else Card.default_art, or else
## its type's DEFAULT_ARTS), tinted in the same color (_type_color()), its
## border by rarity, its life, and for each shift its stat, stat icon, thorns,
## statuses (poison, brittle, frail), on-hit statuses, pierce and ability text.
## Each shift has a row at its edge of the card, laid out from its own side
## so that the card reads the same turned upside down: at the top left, the
## day stat on its badge (StatBadge: the damage or armor icon, a tenth off
## the card) with the day ability right of it, right-aligned; at the bottom right,
## the night stat on its badge with the night ability left of it,
## left-aligned. Each ability is on one line with its icons, at the largest
## size from ABILITY_FONT_SIZES that fits (_fit_ability()), so short ones read
## larger. The thorns, statuses, on-hit statuses and
## pierce (AMOUNT_ROW) go in a column on the stat's side, past the badge:
## the day's down the left edge, the night's up the right edge
## (_layout_shift_rows()). The name sits
## a third of the way up from the bottom, and the life, centred, just below
## it (_layout_life()). The card is 187×323, the 11:19 ratio of a tarot card
## (card.tscn). Every text has an outline: white letters outlined in black,
## except over art's light top the day text has black letters outlined in
## white (_light_outline_theme). On the back: only
## Card.back_art, in Art. A child of Card (card.tscn) that owns the card's labels
## and icons, and sets its sibling Art (first in the card, so the highlight
## borders draw over it). The art draws with its own copy of the card's shader
## (CardMotion.SHADER), which tints it (art_tint.gdshaderinc) and moves it
## with the card. It only reads the card's state and changes nothing on it except
## the colors of the card's panel stylebox. Card calls update_face() when
## what the card looks like changes, and queue_labels() whenever something
## the labels show changes. The face also queues a label refresh on shifts,
## which change what is dimmed, and when the cards an ability counts change,
## which change the amount it shows (_watch_counted_zones()).
## Label refreshes are queued to the end of the frame, so a card whose
## modifiers, damage and shift all change in one action (a shift, a hit)
## rebuilds its labels once: in simulated games, about a third of the
## refreshes were left once repeats in the same frame were dropped. Deferred
## calls run before the frame is drawn, so the player never sees a stale face.
## Code that reads the labels right after a change calls flush_labels()
## (Card.flush_face()) first.
##
## While a combat forecast is shown (show_forecast(), a CardForecast from
## ForecastDisplay), the stats, amounts and life show the creature's
## forecast stats in place of its own, a Pack amount in the ability text
## counts the player creatures expected to be left, a creature expected to
## die is greyed out like a used-up card with a skull over its art, and a
## face-down card expected to be revealed shows an eye over its back
## (CardOverlay, which also shows a crossed-out sword over a creature the
## player holds back).
class_name CardFace extends Control

## Stat label colors when modifiers raise or lower a stat from its base value.
const BUFFED_STAT_COLOR := Color.GREEN
const DEBUFFED_STAT_COLOR := Color.RED
## Color of the life label while the card is damaged. It then shows the
## remaining life over the full life.
const DAMAGED_STAT_COLOR := Color.ORANGE
## Outline of a stat or life shown in one of the colors above, whatever the
## card's text style: green, red and orange don't stand out against a white
## outline (_light_outline_theme, e.g. the bottom row of the monster's
## starting card, on its art's light half).
const CHANGED_OUTLINE_COLOR := Color.BLACK
## Opacity of the ability label, thorns, statuses, on-hit statuses and pierce
## icon for the shift that won't trigger (Card.is_inactive_shift()), so the
## player sees which of them apply now.
const INACTIVE_SHIFT_ALPHA := 0.35
## Space between the items of a row: an AMOUNT_ROW icon and its amount, and
## the life's icon and number.
const STAT_ICON_GAP := 5.0
## Background color of the card for each card type, and the tint of its art.
## Dark enough that the white text stays readable. The tint only takes the
## color's hue and saturation, not its lightness (art_tint.gdshaderinc).
const TYPE_COLORS : Dictionary[CardData.Type, Color] = {
	CardData.Type.CREATURE: Color(0.2, 0.42, 0.22),
	CardData.Type.MODIFIER: Color(0.2, 0.3, 0.55),
	CardData.Type.INSTANCE: Color(0.55, 0.48, 0.12),
}
## Used in place of TYPE_COLORS on the monster's starting card
## (Card.type_color_override, set by Monster): red, as dark as TYPE_COLORS.
const MONSTER_STARTING_COLOR := Color(0.6, 0.14, 0.14)
## Icon for each card type, shown in the card type's explanation
## (AbilityText).
const TYPE_ICONS : Dictionary[CardData.Type, Texture2D] = {
	CardData.Type.CREATURE: preload("res://assets/icons/creature.png"),
	CardData.Type.MODIFIER: preload("res://assets/icons/modifier.svg"),
	CardData.Type.INSTANCE: preload("res://assets/icons/instance.svg"),
}
## Art shown face up for each card type when the card has none of its own
## (CardData.art) and no Card.default_art, so every front has art.
const DEFAULT_ARTS : Dictionary[CardData.Type, Texture2D] = {
	CardData.Type.CREATURE: preload("uid://bc4drp81mbyi2"),
	CardData.Type.MODIFIER: preload("res://assets/cards/art/generic_equip.png"),
	CardData.Type.INSTANCE: preload("res://assets/cards/art/generic_spell.png"),
}
## Border color of the card for each rarity. Kept clear of Shift.COLORS, which
## the highlight borders use.
const RARITY_COLORS : Dictionary[CardData.Rarity, Color] = {
	CardData.Rarity.COMMON: Color(0.6, 0.6, 0.6),
	CardData.Rarity.UNCOMMON: Color("2F5FBF"),
	CardData.Rarity.RARE: Color("b158a8ff"),
	CardData.Rarity.LEGENDARY: Color("e78f4aff"),
	CardData.Rarity.BOSS: Color("9E1B32"),
}
## A used-up card (Card.is_used_up()), or one set Card.greyed_out, is
## greyed out: its background and art tint (grey, so the art loses its
## colors), its border, and everything on its face, which is drawn in
## USED_UP_MODULATE.
const USED_UP_COLOR := Color(0.3, 0.3, 0.3)
const USED_UP_BORDER_COLOR := Color(0.45, 0.45, 0.45)
const USED_UP_MODULATE := Color(0.6, 0.6, 0.6)
## Background color of a face-down card.
const BACK_COLOR := Color(0.25, 0.12, 0.3)
## Border color of a face-down card, which hides its rarity.
const BACK_BORDER_COLOR := Color(0.8, 0.8, 0.8)
## Space between the ability and the stat beside it (or the column's first
## entry when the ability wraps).
const ABILITY_GAP := 7.0
## The amounts in each shift's icon column, from the stat towards the middle
## of the card: the card's thorns, the statuses on it (Card.get_poison(),
## get_brittle(), get_frail()), then the on-hit statuses its attacks give
## (Card.get_on_hit_amount()), and last its pierce (Card.get_pierce()), the
## other effect on its attacks. Each is hidden at 0. "node" is the name of its label in
## card.tscn after "Day" or "Night" (its icon's ends in "Icon"), "icon" the
## face icon explaining it. _get_amounts() reads them in this order.
const AMOUNT_ROW : Array[Dictionary] = [
	{"node": "Thorns", "icon": AbilityText.FaceIcon.THORNS},
	{"node": "Poison", "icon": AbilityText.FaceIcon.POISON},
	{"node": "Brittle", "icon": AbilityText.FaceIcon.BRITTLE},
	{"node": "Frail", "icon": AbilityText.FaceIcon.FRAIL},
	{"node": "PoisonHit", "icon": AbilityText.FaceIcon.POISON_HIT},
	{"node": "BrittleHit", "icon": AbilityText.FaceIcon.BRITTLE_HIT},
	{"node": "FrailHit", "icon": AbilityText.FaceIcon.FRAIL_HIT},
	{"node": "Pierce", "icon": AbilityText.FaceIcon.PIERCE},
]
## Space left free at the card's left and right edges.
const TEXT_MARGIN := 9.0
## Distance between two slots of a shift's icon column: a row's height.
const COLUMN_STEP := 30.0
## Space between a shift's stat badge (StatBadge) and its ability, and
## between the badge and its icon column (_column_offset()).
const BADGE_ABILITY_GAP := 3.0
const BADGE_COLUMN_GAP := 2.0
## The smallest and largest font sizes of the ability text, which takes the
## largest that fits it on one line (_fit_ability()), and its icons' size as a
## fraction of the font size.
const ABILITY_FONT_SIZES := Vector2i(15, 20)
const ABILITY_ICON_SCALE := 0.9

## Thickness of the outline around every text on the card: the stats, life
## and name (Labels), and the smaller ability text (RichTextLabels).
const TEXT_OUTLINE_SIZE := 4
const ABILITY_OUTLINE_SIZE := 3

## Text styles: every text on the card has an outline in the opposite color
## of its letters, so it reads on any background. By default white letters
## with a black outline (_dark_outline_theme). On a card with art, which is
## light at the top and dark at the bottom, the day text (the top rows) gets
## black letters with a white outline (_light_outline_theme), and the name,
## life and night text (the bottom rows) keep the default; on art swapped by
## Card.invert_art, the other way round. A Theme on the label, not a color
## override, so the stat's own overrides (BUFFED_STAT_COLOR...) still win and
## removing them falls back to these.
static var _dark_outline_theme := _text_theme(Color.WHITE, Color.BLACK)
static var _light_outline_theme := _text_theme(Color.BLACK, Color.WHITE)

## False skips every face update (update_face(), update_labels(),
## queue_labels()), so a card
## keeps whatever its face showed before. The simulation (tools/) turns it
## off while it plays a game, like Animations.enabled: nothing is drawn
## headless, and the labels were about a third of a simulated game's time
## (every modifier, damage and shift change rebuilds both shifts' text and
## layout). Nothing in the game logic reads the face; get_shown_icons() and
## shows_life() read the card, not the labels. A card made while it is off
## shows a blank face until its next update after it is turned back on.
## Global: whoever turns it off turns it back on.
static var enabled := true

# True if one of the card's abilities counts the cards in a zone, whose
# changes then refresh the labels (_watch_counted_zones()).
var _counts_zone := false
# A used-up card's ability text for each shift, as it was when the card
# resolved (_get_ability_text()).
var _frozen_ability_texts : Dictionary[Shift.Type, String] = {}
# True while a label refresh is queued for the end of the frame
# (queue_labels()).
var _labels_queued := false
# What the card shows for the combat forecast shown, or null (show_forecast()).
var _forecast : CardForecast
# The forecast's and the hold's icons over the face.
var _overlay : CardOverlay

@onready var _card := get_parent() as Card
@onready var _art : TextureRect = _card.get_node(^"Art")
@onready var _name_label : Label = $Name
# Each shift's labels and icons: the day ones on top, the night ones at the
# bottom.
@onready var _shift_nodes : Dictionary[Shift.Type, ShiftNodes] = {
	Shift.Type.DAY: ShiftNodes.new(self, "Day", false),
	Shift.Type.NIGHT: ShiftNodes.new(self, "Night", true),
}
# The card's life (Card.get_life()) and its heart icon, below the name.
@onready var _life : Label = $Life
@onready var _life_icon : TextureRect = $LifeIcon

# --- Lifecycle ---

# The card entering a zone changes what a counted amount shows
# (_watch_counted_zones()).
func _enter_tree() -> void:
	if _counts_zone and is_node_ready():
		queue_labels()

func _ready() -> void:
	# Every card, in play or not, dims the ability of the shift that won't
	# trigger.
	EventBus.shifted.connect(func(_shift: Shift.Type) -> void: queue_labels())
	# Before the card's _ready, which shows the face, and before CardMotion
	# looks for the items with their own copy of its shader.
	var art_material := ShaderMaterial.new()
	art_material.shader = CardMotion.SHADER
	_art.material = art_material
	_overlay = CardOverlay.new(_card.size)
	add_child(_overlay)
	UiTheme.tint_icon(_life_icon, _life_icon.texture)

# --- Face ---

## Shows the card's front: its name, its background tinted by card type, its
## art (CardData.art, or else Card.default_art, or else its type's
## DEFAULT_ARTS), tinted in the same color, and its border by rarity, the
## art's light and dark swapped if Card.invert_art. Or, while it is face
## down, its back with no text and only
## Card.back_art, untinted and unswapped, in place of the art. Then updates the labels
## (update_labels()). Does nothing while `enabled` is off.
func update_face() -> void:
	if not enabled:
		return
	var data := _card.data
	var style := _card.get_theme_stylebox(&"panel") as StyleBoxFlat
	_name_label.text = data.display_name if _card.revealed and data != null else ""
	_art.texture = null
	var tint := Color.TRANSPARENT
	if not _card.revealed:
		_art.texture = _card.back_art
		style.bg_color = BACK_COLOR
		style.border_color = BACK_BORDER_COLOR
	elif data != null:
		_art.texture = data.art if data.art != null else _card.default_art
		if _art.texture == null:
			_art.texture = DEFAULT_ARTS[data.type]
		tint = USED_UP_COLOR if _is_greyed() else _type_color()
		style.bg_color = tint
		style.border_color = USED_UP_BORDER_COLOR if _is_greyed() else RARITY_COLORS[data.rarity]
	var art_material := _art.material as ShaderMaterial
	art_material.set_shader_parameter(&"tint_color", tint)
	art_material.set_shader_parameter(&"invert", _card.revealed and _card.invert_art)
	_art.visible = _art.texture != null
	modulate = USED_UP_MODULATE if _is_greyed() else Color.WHITE
	_overlay.update(_card, _forecast)
	_set_text_style(_art.visible)
	_watch_counted_zones()
	update_labels()

# True if the card is drawn greyed out: used up, expected to die in a
# forecast, or greyed out by whoever made it (Card.greyed_out).
func _is_greyed() -> bool:
	return _card.greyed_out or _card.is_used_up() or (_forecast != null and _forecast.killed)

# The face-up card's background and art tint: its type's color
# (TYPE_COLORS), or Card.type_color_override if it has one.
func _type_color() -> Color:
	if _card.type_color_override.a > 0.0:
		return _card.type_color_override
	return TYPE_COLORS[_card.data.type]

# Gives every label its text style: _dark_outline_theme without art; on art,
# _dark_outline_theme on the top rows and _light_outline_theme on the bottom
# ones, swapped on swapped art (Card.invert_art).
func _set_text_style(on_art: bool) -> void:
	var top_theme := _light_outline_theme if on_art else _dark_outline_theme
	var bottom_theme := _dark_outline_theme
	if on_art and _card.invert_art:
		top_theme = _dark_outline_theme
		bottom_theme = _light_outline_theme
	for shift : Shift.Type in _shift_nodes:
		var nodes := _shift_nodes[shift]
		var text_theme := top_theme if shift == Shift.Type.DAY else bottom_theme
		var labels : Array[Control] = [nodes.ability]
		labels.append_array(nodes.amounts)
		for label in labels:
			label.theme = text_theme
		# On its badge, not the art: always white letters.
		nodes.stat.theme = _dark_outline_theme
	_name_label.theme = bottom_theme
	_life.theme = bottom_theme

# `color` letters with an `outline` around them. The ability labels are
# RichTextLabels (for icons), whose text color is default_color.
static func _text_theme(color: Color, outline: Color) -> Theme:
	var text_theme := Theme.new()
	text_theme.set_color(&"font_color", &"Label", color)
	text_theme.set_color(&"font_outline_color", &"Label", outline)
	text_theme.set_constant(&"outline_size", &"Label", TEXT_OUTLINE_SIZE)
	text_theme.set_color(&"default_color", &"RichTextLabel", color)
	text_theme.set_color(&"font_outline_color", &"RichTextLabel", outline)
	text_theme.set_constant(&"outline_size", &"RichTextLabel", ABILITY_OUTLINE_SIZE)
	return text_theme

# --- Labels ---

## Shows each shift's stat, its thorns, statuses, on-hit statuses and pierce
## (AMOUNT_ROW, each hidden at 0) and its ability text, with all but the stat
## dimmed for the inactive shift, and the card's life (_update_life()). The
## stats and life are hidden on cards without stats, and everything on a
## face-down card.
## The stat of the shift that triggers shows on StatBadge.DAMAGE_ICON the
## damage it deals (Card.get_damage(), less its frailty); the other shows on
## StatBadge.ARMOR_ICON the card's whole armor in the shift that triggers
## (Card.get_armor(): that stat less brittleness), following the same shift as
## the dimmed ability (Card.is_inactive_shift()). Without either (a card in a
## pile), the stats show as they would in the day, the shift a game starts
## in: the day stat as damage, the night stat as armor (_shows_armor()).
## Runs now, and drops a queued refresh (queue_labels()). Does nothing while
## `enabled` is off.
func update_labels() -> void:
	if not enabled:
		return
	_labels_queued = false
	for shift : Shift.Type in _shift_nodes:
		_update_shift_labels(shift, _shift_nodes[shift])
	_update_life()

## Refreshes the labels (update_labels()) at the end of the frame, once
## however many times it is called before then (see the class comment).
## Does nothing while `enabled` is off.
func queue_labels() -> void:
	if enabled and not _labels_queued:
		_labels_queued = true
		_run_queued_labels.call_deferred()

## Refreshes the labels now if a refresh is queued (queue_labels()), for code
## that reads them right after a change.
func flush_labels() -> void:
	if _labels_queued:
		update_labels()

# Skipped if update_labels() already ran since the refresh was queued (an
# update_face(), or flush_labels()).
func _run_queued_labels() -> void:
	if _labels_queued:
		update_labels()

# Refreshes the labels each time a card enters or leaves a zone one of the
# card's abilities counts (Ability.get_counted_zone()), so a counted amount
# (Stash, Pack) shows what it gives now (Ability.get_face_description()).
# The card moving itself also refreshes them once it has arrived
# (_enter_tree()): while the counted zone announces it leaving, it is in no
# zone yet. A freed face's connections go with it.
func _watch_counted_zones() -> void:
	_counts_zone = false
	for shift : Shift.Type in _shift_nodes:
		var ability := _card.get_ability(shift)
		var zone := ability.get_counted_zone() if ability != null else null
		if zone == null:
			continue
		_counts_zone = true
		if not zone.child_order_changed.is_connected(queue_labels):
			zone.child_order_changed.connect(queue_labels)

func _update_shift_labels(shift: Shift.Type, nodes: ShiftNodes) -> void:
	var stat_label := nodes.stat
	var stat_icon := nodes.stat_icon
	var ability_label := nodes.ability
	var revealed := _card.revealed
	var data := _card.data
	var inactive := _card.is_inactive_shift(shift)
	stat_label.visible = revealed and data != null and data.has_stats()
	var as_armor := _shows_armor(shift)
	stat_icon.visible = stat_label.visible
	stat_icon.texture = StatBadge.ARMOR_ICON if as_armor else StatBadge.DAMAGE_ICON
	UiTheme.tint_icon(stat_icon, stat_icon.texture)
	var alpha := INACTIVE_SHIFT_ALPHA if inactive else 1.0
	var stats := _shown_stats()
	var amounts := _get_amounts(shift)
	for i in amounts.size():
		_show_amount(nodes.amount_icons[i], nodes.amounts[i], amounts[i] if revealed else 0, alpha)
	ability_label.visible = revealed
	# As armor, the stat shows the whole armor in the shift that triggers,
	# brittleness included; as damage, frailty included.
	# The color compares what it shows with the base stat, so a buffed stat
	# shows as buffed and brittleness or frailty as debuffed.
	var shown := stats.get_armor(Shift.opposite(shift)) if as_armor else stats.get_damage(shift)
	stat_label.text = str(shown)
	_set_label_color(stat_label, get_change_color(shown, _card.get_base_stat(shift)))
	nodes.description = _get_ability_text(shift)
	ability_label.modulate.a = alpha
	_layout_shift_rows(nodes)

# The card's ability description for `shift` (Ability.get_face_description()),
# its icons still as tokens: _fit_ability() draws them at the text's size. A
# used-up card's stays as it was when the card resolved, its counted amount
# (Stash, Pack) included: its change was counted once and no longer changes
# (StatModifierAbility.get_count()).
func _get_ability_text(shift: Shift.Type) -> String:
	if _frozen_ability_texts.has(shift):
		return _frozen_ability_texts[shift]
	var ability := _card.get_ability(shift)
	var creatures := _forecast.creatures if _forecast != null else -1
	var text := ability.get_face_description(_card, shift, creatures) if ability != null else ""
	if _card.is_used_up():
		_frozen_ability_texts[shift] = text
	return text

# Shows `label` in `color` outlined in CHANGED_OUTLINE_COLOR, or in its
# text style's plain color and outline while `color` is transparent.
static func _set_label_color(label: Label, color: Color) -> void:
	if color.a > 0.0:
		label.add_theme_color_override("font_color", color)
		label.add_theme_color_override("font_outline_color", CHANGED_OUTLINE_COLOR)
	else:
		label.remove_theme_color_override("font_color")
		label.remove_theme_color_override("font_outline_color")

## The color of a number that shows `shown` in place of `base`:
## BUFFED_STAT_COLOR above it, DEBUFFED_STAT_COLOR below it, or transparent
## for the plain text color. For the stats and for a counted amount in the
## ability text (StatModifierAbility.get_face_description()).
static func get_change_color(shown: int, base: int) -> Color:
	if shown > base:
		return BUFFED_STAT_COLOR
	if shown < base:
		return DEBUFFED_STAT_COLOR
	return Color.TRANSPARENT

## `text` in `color` outlined in CHANGED_OUTLINE_COLOR, as BBCode for an
## ability label: a counted amount (StatModifierAbility.get_amount_text())
## colored like a stat (get_change_color()) and outlined the same way.
static func get_changed_bbcode(text: String, color: Color) -> String:
	return "[outline_color=#%s][color=#%s]%s[/color][/outline_color]" % [
			CHANGED_OUTLINE_COLOR.to_html(false), color.to_html(false), text]

# Shows the card's full life (Card.get_max_life()), colored like a stat
# (get_change_color()) against its base life
# (CreatureStats.get_base_max_life()), so a life gain (Life) shows as
# buffed, or while it is damaged its remaining life over its full life in
# DAMAGED_STAT_COLOR outlined in CHANGED_OUTLINE_COLOR, with the life
# icon. Hidden on a face-down card and one without stats. Life is the same in
# both shifts, so it is never dimmed.
func _update_life() -> void:
	var data := _card.data
	_life.visible = _card.revealed and data != null and data.has_stats()
	_life_icon.visible = _life.visible
	var stats := _shown_stats()
	var full := stats.get_max_life()
	if stats.damage_taken > 0:
		_life.text = "%d/%d" % [maxi(0, stats.get_life()), full]
		_set_label_color(_life, DAMAGED_STAT_COLOR)
	else:
		_life.text = str(full)
		_set_label_color(_life, get_change_color(full, stats.get_base_max_life()))
	_layout_life()

# The card's amounts in `shift`, in AMOUNT_ROW's order.
func _get_amounts(shift: Shift.Type) -> Array[int]:
	var stats := _shown_stats()
	return [stats.get_thorns(shift), stats.get_poison(shift), stats.get_brittle(shift),
			stats.get_frail(shift), stats.get_on_hit_amount(OnHit.Status.POISON, shift),
			stats.get_on_hit_amount(OnHit.Status.BRITTLE, shift),
			stats.get_on_hit_amount(OnHit.Status.FRAIL, shift), stats.get_pierce(shift)]

## True if the face shows the card's life (_update_life()), for the card
## viewer to explain.
func shows_life() -> bool:
	return _life.visible

# Shows `amount` (an AMOUNT_ROW entry) in `label` next to `icon`, both at `alpha`
# opacity, or hides both at 0.
static func _show_amount(icon: TextureRect, label: Label, amount: int, alpha: float) -> void:
	icon.visible = amount > 0
	label.visible = icon.visible
	label.text = str(amount)
	icon.modulate.a = alpha
	label.modulate.a = alpha

## What the card's row for `shift` shows, for the card viewer to explain
## (AbilityText.get_face_text()), from the card's edge: its stat as damage or
## armor, then its
## icon column: thorns, statuses, on-hit statuses and pierce (AMOUNT_ROW). None for a
## face-down card or one without stats, any of those. The life isn't on a row (shows_life()).
func get_shown_icons(shift: Shift.Type) -> Array[AbilityText.FaceIcon]:
	var nodes := _shift_nodes[shift]
	var shown : Array[AbilityText.FaceIcon] = []
	if nodes.stat_icon.visible:
		shown.append(AbilityText.FaceIcon.ARMOR if nodes.stat_icon.texture == StatBadge.ARMOR_ICON
				else AbilityText.FaceIcon.DAMAGE)
	for i in AMOUNT_ROW.size():
		if nodes.amount_icons[i].visible:
			shown.append(AMOUNT_ROW[i]["icon"] as AbilityText.FaceIcon)
	return shown

# True if the card has a shift its ability triggers for: its active shift in
# play, or the shift token's current one for any other card.
func _has_current_shift() -> bool:
	return _card.has_active_shift() \
			or (_card.shows_current_shift and ShiftToken.get_shift_token() != null)

# True if `shift`'s stat shows as armor: in the shift that doesn't trigger
# (Card.is_inactive_shift()), or for the night stat on a card with no
# current shift, which shows the day's stats (see update_labels()).
func _shows_armor(shift: Shift.Type) -> bool:
	if _has_current_shift():
		return _card.is_inactive_shift(shift)
	return shift == Shift.Type.NIGHT

# --- Forecast ---

## Shows `forecast` (see the class comment) until clear_forecast().
func show_forecast(forecast: CardForecast) -> void:
	_forecast = forecast
	update_face()

## Shows the card as it is again.
func clear_forecast() -> void:
	if _forecast == null:
		return
	_forecast = null
	update_face()

## True while a forecast is shown (show_forecast()).
func shows_forecast() -> bool:
	return _forecast != null

# The stats the labels show: a creature's forecast stats while a forecast is
# shown, else the card's own.
func _shown_stats() -> CreatureStats:
	return _forecast.stats if _forecast != null and _forecast.stats != null else _card.stats

# --- Layout ---

# Lays out one shift's stat badge, icon column and ability (see the class
# comment), from the shift's own side of the card: the day's from the left
# edge downwards, the night's from the right edge upwards, so a card reads the
# same turned upside down. The badge (StatBadge) sits at the corner. The
# column holds AMOUNT_ROW, each visible one in the next slot (COLUMN_STEP
# apart), starting past the badge (_column_offset()), its icon on the edge and
# its amount towards the middle. A long night column covers the name, which
# spans the card: kept tight, the column reads as one group. The ability fills
# the rest of the badge's row (_place_ability()). Only if it wraps does it
# reach the first slot's line, so only then does it also make room for the
# first entry when that reaches further in than the badge.
func _layout_shift_rows(nodes: ShiftNodes) -> void:
	var edge := size.x - TEXT_MARGIN if nodes.from_right else TEXT_MARGIN
	var badge := nodes.badge.place(size)
	var row_end := edge
	if badge.has_area():
		# _place_ability() adds ABILITY_GAP past the row's end.
		row_end = badge.position.x - BADGE_ABILITY_GAP + ABILITY_GAP if nodes.from_right \
				else badge.end.x + BADGE_ABILITY_GAP - ABILITY_GAP
	var first_end := edge
	var first := true
	var offset := _column_offset(nodes, badge)
	for i in nodes.amounts.size():
		var entry : Array[Control] = [nodes.amount_icons[i], nodes.amounts[i]]
		if not entry[0].visible:
			continue
		for item in entry:
			item.position.y = nodes.column_y[item] + offset
		var entry_end := _layout_row(entry, edge, nodes.from_right)
		if first:
			first_end = entry_end
			first = false
		offset += -COLUMN_STEP if nodes.from_right else COLUMN_STEP
	_place_ability(nodes, row_end, edge)
	var wider := first_end < row_end if nodes.from_right else first_end > row_end
	if wider and nodes.ability.get_line_count() > 1:
		_place_ability(nodes, first_end, edge)

# How far the shift's icon column moves away from its corner so its first
# slot starts BADGE_COLUMN_GAP past the `badge` rect: down for the day, up
# (negative) for the night. 0 without a badge.
func _column_offset(nodes: ShiftNodes, badge: Rect2) -> float:
	if not badge.has_area():
		return 0.0
	var label := nodes.amounts[0]
	var slot_top := nodes.column_y[label]
	if nodes.from_right:
		return -maxf(0.0, slot_top + label.size.y + BADGE_COLUMN_GAP - badge.position.y)
	return maxf(0.0, badge.end.y + BADGE_COLUMN_GAP - slot_top)

# Centres the life's icon and number across the card, on their row below the
# name (card.tscn), with the number's digits centred on the icon's height the
# way a stat's are on its badge (StatBadge.get_digit_rise()).
func _layout_life() -> void:
	_life.size = _life.get_minimum_size()
	var width := _life_icon.size.x + STAT_ICON_GAP + _life.size.x
	_layout_row([_life_icon, _life], (size.x - width) / 2.0)
	var centre_y := _life_icon.position.y + _life_icon.size.y / 2.0
	_life.position.y = centre_y - _life.size.y / 2.0 - StatBadge.get_digit_rise(_life)

# Places the shift's ability ABILITY_GAP past `row_end` (BADGE_ABILITY_GAP
# past the badge, or past the first column entry's inner end; at `edge`
# without either), stretching to TEXT_MARGIN from the card's other edge: right
# of the day stat, left of the night stat.
func _place_ability(nodes: ShiftNodes, row_end: float, edge: float) -> void:
	var ability := nodes.ability
	var direction := -1.0 if nodes.from_right else 1.0
	var inner := row_end + ABILITY_GAP * direction if row_end != edge else edge
	var outer := TEXT_MARGIN if nodes.from_right else size.x - TEXT_MARGIN
	ability.position.x = minf(inner, outer)
	ability.size.x = absf(outer - inner)
	_fit_ability(nodes)
	# A wrapped ability grows away from the card's edge: the day's down, the
	# night's up, so it never runs off the card.
	var rect := nodes.ability_rect
	ability.size.y = maxf(rect.size.y, ability.get_content_height())
	ability.position.y = rect.end.y - ability.size.y if nodes.from_right else rect.position.y

# Shows the shift's ability at the largest font size from ABILITY_FONT_SIZES
# that fits it on one line at its width, its icons ABILITY_ICON_SCALE of that
# size; at the smallest one it wraps if it must.
func _fit_ability(nodes: ShiftNodes) -> void:
	var ability := nodes.ability
	for font_size in range(ABILITY_FONT_SIZES.y, ABILITY_FONT_SIZES.x - 1, -1):
		ability.add_theme_font_size_override(&"normal_font_size", font_size)
		ability.text = AbilityText.to_bbcode(nodes.description, roundi(font_size * ABILITY_ICON_SCALE))
		if ability.get_line_count() <= 1:
			return

# Places the visible `items` in a row from `start`, STAT_ICON_GAP apart, each
# label as wide as its text: left to right, or right to left (the first item
# ending at `start`) if `from_right`. Returns where the last one ends (its
# left side from the right), or `start` if none is visible.
func _layout_row(items: Array[Control], start: float, from_right := false) -> float:
	var x := start
	for item in items:
		if not item.visible:
			continue
		if item is Label:
			item.size.x = item.get_minimum_size().x
		if from_right:
			item.position.x = x - item.size.x
			x -= item.size.x + STAT_ICON_GAP
		else:
			item.position.x = x
			x += item.size.x + STAT_ICON_GAP
	if x == start:
		return start
	return x + STAT_ICON_GAP if from_right else x - STAT_ICON_GAP

## One shift's labels and icons, found by their names in card.tscn (e.g.
## "DayStat", "NightStat").
class ShiftNodes extends RefCounted:
	## The damage, or the armor in the other shift (update_labels()).
	var stat : Label
	## Places the stat and its icon at the shift's corner (StatBadge).
	var badge : StatBadge
	## StatBadge.DAMAGE_ICON or ARMOR_ICON, under the stat.
	var stat_icon : TextureRect
	## The labels of the icon column's amounts and their icons, in
	## AMOUNT_ROW's order.
	var amounts : Array[Label] = []
	var amount_icons : Array[TextureRect] = []
	## The ability's text, with its icons (_fit_ability()).
	var ability : RichTextLabel
	## The ability's rect in card.tscn, for one line (_place_ability()).
	var ability_rect : Rect2
	## The ability's description, its icons as tokens (_fit_ability()).
	var description := ""
	## True for the night: its row and column start from the card's right
	## edge, and the column goes up (_layout_shift_rows()).
	var from_right : bool
	## Each column item's y in its first slot (card.tscn).
	var column_y : Dictionary[Control, float] = {}

	func _init(face: Node, prefix: String, p_from_right: bool) -> void:
		from_right = p_from_right
		stat = face.get_node(prefix + "Stat") as Label
		stat_icon = face.get_node(prefix + "StatIcon") as TextureRect
		badge = StatBadge.new(Shift.Type.NIGHT if from_right else Shift.Type.DAY, stat, stat_icon)
		for entry in AMOUNT_ROW:
			var node_name := prefix + (entry["node"] as String)
			amounts.append(face.get_node(node_name) as Label)
			var icon := face.get_node(node_name + "Icon") as TextureRect
			UiTheme.tint_icon(icon, icon.texture)
			amount_icons.append(icon)
		ability = face.get_node(prefix + "Ability") as RichTextLabel
		ability_rect = Rect2(ability.position, ability.size)
		var column : Array[Control] = []
		column.append_array(amounts)
		column.append_array(amount_icons)
		for item in column:
			column_y[item] = item.position.y
