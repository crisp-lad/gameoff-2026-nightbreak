## Turns ability descriptions (Ability.get_description()) into what a card
## shows and what tools print, and explains the keywords they use.
##
## A description is short enough for one line next to a stat (about 103px of
## 12px text, test_ability_text.gd checks every card). To fit, it marks some
## words with tokens drawn as icons: {day} and {night} for the day and night
## stat, {left}, {right} and {sides} for the neighbour(s) it affects. The card
## face draws them as icons (to_bbcode()); tools and tests read them as words
## (to_plain()). The card viewer lists the keywords of each ability of the
## card it shows (get_keywords()), so a player can look up what they mean, on
## a phone too, and explains the card's type the same way (get_type_text()).
class_name AbilityText extends RefCounted

## Height of an icon in a description: the height of its 12px text, which
## also keeps "{sides} +1 night armor" on one line.
const ICON_SIZE := 12
## Color of a keyword's name in the keyword list. A color, not bold: the
## default font has no bold face, and its faked bold smears the letters.
const KEYWORD_COLOR := Color(0.95, 0.82, 0.5)
## The icon each token is drawn as. Tools print the token's name instead.
const TOKEN_ICONS : Dictionary[String, String] = {
	"day": "res://assets/icons/sun.svg",
	"night": "res://assets/icons/moon.svg",
	"left": "res://assets/icons/arrow_left.svg",
	"right": "res://assets/icons/arrow_right.svg",
	"sides": "res://assets/icons/arrow_sides.svg",
}
## Each keyword the card viewer explains: the pattern that finds it in a
## description (a token, or a whole word), its name as shown (tokens drawn
## as icons) and what it means. In the order they are listed.
const KEYWORDS : Array[Dictionary] = [
	{"pattern": "\\{day\\}", "name": "{day} Day stat",
		"text": "Deals damage in the day, and is the card's life at night."},
	{"pattern": "\\{night\\}", "name": "{night} Night stat",
		"text": "Deals damage at night, and is the card's life in the day."},
	{"pattern": "\\bstats\\b", "name": "Stats", "text": "Both the day and the night stat."},
	{"pattern": "\\{left\\}", "name": "{left} Left", "text": "The creature to its left."},
	{"pattern": "\\{right\\}", "name": "{right} Right", "text": "The creature to its right."},
	{"pattern": "\\{sides\\}", "name": "{sides} Sides", "text": "The creatures on both sides of it."},
	{"pattern": "\\bGrow\\b", "name": "Grow",
		"text": "Adds the amount again every time it triggers, on top of what it added before."},
	{"pattern": "\\bRally\\b", "name": "Rally",
		"text": "The creatures on both sides of it Grow (or the one an arrow points at)."},
	{"pattern": "\\barmor\\b", "name": "Armor",
		"text": "Every attack on the creature deals that much less damage."},
	{"pattern": "\\bProtect\\b", "name": "Protect",
		"text": "Attacks on the creature deal no damage, except a Pierce hit."
				+ " Protects for day and night on one creature cancel out."},
	{"pattern": "\\bflanked\\b", "name": "Flanked",
		"text": "With a creature on both sides of it."},
	{"pattern": "\\bPierce\\b", "name": "Pierce",
		"text": "Its attacks go through Protect when they deal more damage than the target's life."},
	{"pattern": "\\bMill\\b", "name": "Mill",
		"text": "Discards that many cards from the top of your deck."},
	{"pattern": "\\bDiscard\\b", "name": "Discard",
		"text": "Discards that many cards from your hand, picked at random."},
	{"pattern": "\\bDraw\\b", "name": "Draw",
		"text": "Puts that many cards from your deck into your hand, even past your hand size."},
	{"pattern": "\\bBring\\b", "name": "Bring", "text": "Immediately turns day or night."},
	{"pattern": "\\bhand size\\b", "name": "Hand size",
		"text": "Your hand draws up to it each turn."},
]

## What each card type means, shown below its icon (the card face's,
## CardFace.TYPE_ICONS) and name (TYPE_NAMES). The card's play rules are CardData's (is_persistent(),
## is_played_on_creature()); keep these in step with them.
const TYPE_TEXTS : Dictionary[CardData.Type, String] = {
	CardData.Type.CREATURE: "Stays in your row and fights with its stats. Its abilities trigger"
			+ " each shift. Their effects last for that shift while it's in play.",
	CardData.Type.MODIFIER: "Played on a creature, and leaves play with it. Its abilities trigger"
			+ " each shift from that creature. Their effects last for that shift while it's in play.",
	CardData.Type.INSTANCE: "Triggers the ability of the shift it's played in, then goes to the"
			+ " discard pile. Its effects are permanent across shifts.",
}
const TYPE_NAMES : Dictionary[CardData.Type, String] = {
	CardData.Type.CREATURE: "Creature",
	CardData.Type.MODIFIER: "Modifier",
	CardData.Type.INSTANCE: "Instance",
}

static var _token_pattern := RegEx.create_from_string("\\{(\\w+)\\}")

## `description` with its tokens drawn as icons `icon_size` tall, as BBCode
## for a RichTextLabel.
static func to_bbcode(description: String, icon_size := ICON_SIZE) -> String:
	return _replace_tokens(description, func(token: String) -> String:
		return _icon(TOKEN_ICONS[token], icon_size))

## `description` with its tokens written as words, e.g. "{left} +1 {night}"
## becomes "left +1 night".
static func to_plain(description: String) -> String:
	return _replace_tokens(description, func(token: String) -> String: return token)

## Explains the keywords `data`'s ability in `shift` uses, one BBCode text
## each: the name (icons `icon_size` tall) on its own line, then what it
## means. In KEYWORDS order; none without an ability.
static func get_keywords(data: CardData, shift: Shift.Type, icon_size := ICON_SIZE) -> PackedStringArray:
	var lines := PackedStringArray()
	var ability := data.get_ability(shift)
	if ability == null:
		return lines
	var description := ability.get_description(data, shift)
	for keyword in KEYWORDS:
		if RegEx.create_from_string(keyword["pattern"] as String).search(description) != null:
			lines.append(_explain(to_bbcode(keyword["name"] as String, icon_size),
					keyword["text"] as String))
	return lines

## Explains card type `type` as BBCode, like a keyword (get_keywords()): its
## icon (`icon_size` tall) and name on their own line, then what it means.
static func get_type_text(type: CardData.Type, icon_size := ICON_SIZE) -> String:
	return _explain("%s %s" % [_icon(CardFace.TYPE_ICONS[type].resource_path, icon_size), TYPE_NAMES[type]],
			TYPE_TEXTS[type])

# `name` (BBCode) in the keyword color on its own line, then `text`.
static func _explain(name: String, text: String) -> String:
	return "[color=#%s]%s[/color]\n%s" % [KEYWORD_COLOR.to_html(false), name, text]

# The icon at `path`, `size` tall, as BBCode.
static func _icon(path: String, size: int) -> String:
	return "[img=%dx%d]%s[/img]" % [size, size, path]

# `text` with each known token replaced by `replacement(token)`.
static func _replace_tokens(text: String, replacement: Callable) -> String:
	var result := ""
	var last := 0
	for found in _token_pattern.search_all(text):
		var token := found.get_string(1)
		if not TOKEN_ICONS.has(token):
			continue
		result += text.substr(last, found.get_start() - last) + (replacement.call(token) as String)
		last = found.get_end()
	return result + text.substr(last)
