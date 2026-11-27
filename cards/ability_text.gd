## Turns ability descriptions (Ability.get_description()) into what a card
## shows and what tools print, and explains the keywords they use.
##
## A description is short enough for one line next to a stat (about 103px of
## 12px text, test_ability_text.gd checks every card). To fit, it marks some
## words with tokens drawn as icons (TOKEN_ICONS). The card face draws them
## as icons (to_bbcode()); tools and tests read them as words (to_plain()).
## The card viewer lists the keywords of each ability of the card it shows
## (get_keywords()), so a player can look up what they mean, on a phone too,
## and explains the card's type (get_type_text()) and the icons on its face
## (get_face_text()) the same way.
##
## Guidelines for icons and tokens:
## - Every icon in text is a token: a description, a keyword's name and a
##   face icon's name all write "{name}", never an image path or BBCode, so
##   tools can print it as a word and one icon is never drawn two ways.
## - A new icon gets its file in assets/icons and its token in TOKEN_ICONS.
##   An icon the card face also shows (damage, life, armor, thorns, poison,
##   brittle, frail, their on-hit icons, pierce) uses
##   the face's file, so the explanation shows what the player sees.
## - A description uses a token only for what reads clearly as an icon in a
##   short line: the day and night stat ({day}, {night}, "{day}{night}" for
##   both), the creatures it affects ({sides}, {all}) and an on-hit status
##   ({poison_hit}, {brittle_hit}, {frail_hit}: the status's face icon on an
##   impact burst, so it doesn't read as stacks on the card; the face shows
##   it too, on a creature whose attacks give the status). Everything else is
##   a word or a keyword: "+1 thorns", "Pierce", "Heal". The armor, thorns,
##   poison, brittle, frail and pierce tokens are for explanation names; in a description they would look
##   like the card's own armor, statuses and pierce. An on-hit keyword is
##   named with its on-hit icon, as the description shows it, and shares its
##   name and text with that on-hit face icon, and its text with the status's.
## - An explanation's name starts with the token of the icon it explains, if
##   any ("{armor} Armor"), and the same thing is explained with the same
##   name and text wherever it shows: a keyword and a face icon share their
##   text constant (THORNS_TEXT...).
class_name AbilityText extends RefCounted

## Height of an icon in a description: the height of its 12px text, which
## also keeps "{sides} Grow +1 thorns" on one line.
const ICON_SIZE := 14
## What the day and the night stat are, for the keywords and the face icons.
const DAY_STAT_TEXT := "Deals damage in the day, and is the card's armor at night."
const NIGHT_STAT_TEXT := "Deals damage at night, and is the card's armor in the day."
## What armor does, for the face icon.
const ARMOR_TEXT := "Attacks on it deal that much less damage, but at least 1, except a Pierce hit."
## What the on-hit statuses (OnHit) do, for the keywords (the on-hit
## abilities) and the face icons (the stacks on a card), which share them.
const POISON_TEXT := "On hit, gives the target that much poison. At the end of each round," \
		+ " a creature takes its poison as damage, past armor, then loses 1 poison."
const BRITTLE_TEXT := "On hit, gives the target that much brittle. Each brittle lowers its" \
		+ " armor by 1 in that shift."
const FRAIL_TEXT := "On hit, gives the target that much frail. Each frail lowers its damage" \
		+ " by 1 in that shift."
## What pierce does, for the keyword and the face icon.
const PIERCE_TEXT := "Its attacks ignore the target's armor."
## What thorns do, for the keyword and the face icon.
const THORNS_TEXT := "Each attack on it in that shift deals that much damage back to the attacker."
## Color of a keyword's name in the keyword list. A color, not bold: the
## default font has no bold face, and its faked bold smears the letters.
const KEYWORD_COLOR := Color(0.95, 0.82, 0.5)
## The icon each token is drawn as. Tools print the token's name instead.
## Damage, life, armor, thorns, poison, brittle, frail and pierce are the card face's own icons
## (CardFace.DAMAGE_ICON, ARMOR_ICON, card.tscn).
const TOKEN_ICONS : Dictionary[String, String] = {
	"day": "res://assets/icons/sun.svg",
	"night": "res://assets/icons/moon.svg",
	"sides": "res://assets/icons/arrow_sides.svg",
	"all": "res://assets/icons/arrow_all.svg",
	"damage": "res://assets/icons/damage.svg",
	"life": "res://assets/icons/life.svg",
	"armor": "res://assets/icons/armor.svg",
	"brittle": "res://assets/icons/brittle.svg",
	"frail": "res://assets/icons/frail.svg",
	"thorns": "res://assets/icons/thorns.svg",
	"poison": "res://assets/icons/poison.svg",
	"poison_hit": "res://assets/icons/poison_hit.svg",
	"brittle_hit": "res://assets/icons/brittle_hit.svg",
	"frail_hit": "res://assets/icons/frail_hit.svg",
	"pierce": "res://assets/icons/pierce.svg",
}
## Each keyword the card viewer explains: the pattern that finds it in a
## description (a token, or a whole word), its name as shown (tokens drawn
## as icons) and what it means. Listed in the order they appear in the
## description.
const KEYWORDS : Array[Dictionary] = [
	{"pattern": "\\{day\\}", "name": "{day} Day stat", "text": DAY_STAT_TEXT},
	{"pattern": "\\{night\\}", "name": "{night} Night stat", "text": NIGHT_STAT_TEXT},
	{"pattern": "\\{sides\\}", "name": "{sides} Sides", "text": "The creatures on both sides of it."},
	{"pattern": "\\{all\\}", "name": "{all} All", "text": "Every creature in its row, itself included."},
	{"pattern": "\\bGrow\\b", "name": "Grow",
		"text": "Adds the amount again every time it triggers, on top of what it added before."},
	{"pattern": "\\bStash\\b", "name": "Stash",
		"text": "Counts the amount once for each card in your hand, kept up to date."},
	{"pattern": "\\bPack\\b", "name": "Pack",
		"text": "Counts the amount once for each of your creatures in play, kept up to date."},
	{"pattern": "\\bthorns\\b", "name": "{thorns} Thorns", "text": THORNS_TEXT},
	{"pattern": "\\bPoison\\b", "name": "{poison_hit} Poison", "text": POISON_TEXT},
	{"pattern": "\\bBrittle\\b", "name": "{brittle_hit} Brittle", "text": BRITTLE_TEXT},
	{"pattern": "\\bFrail\\b", "name": "{frail_hit} Frail", "text": FRAIL_TEXT},
	{"pattern": "\\bPierce\\b", "name": "{pierce} Pierce", "text": PIERCE_TEXT},
	{"pattern": "\\bHeal\\b", "name": "{life} Heal",
		"text": "Removes all the damage it has taken, back to full life."},
	{"pattern": "\\bMill\\b", "name": "Mill",
		"text": "Discards that many cards from the top of your deck."},
	{"pattern": "\\bKill\\b", "name": "Kill",
		"text": "Kills a random creature in your row, never itself or the creature it's on."},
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

## What a card's face can show (CardFace.get_shown_icons(), shows_life()):
## on a shift's row, its stat as damage or armor (with their icons; as armor
## it is the whole armor, after brittleness), or as the day or night stat
## (without an icon, on a card no shift triggers for yet), its thorns, its
## statuses (poison, brittle, frail), the on-hit statuses its attacks give
## (with their on-hit icons) and its pierce; above its name, its life.
enum FaceIcon { DAMAGE, LIFE, DAY_STAT, NIGHT_STAT, ARMOR, THORNS, PIERCE, POISON, BRITTLE, FRAIL,
		POISON_HIT, BRITTLE_HIT, FRAIL_HIT }
## Each face icon's name as shown (with its icon's token, as the card face
## shows it) and what it means. Named like the keyword explaining the same.
const FACE_ICONS : Dictionary[FaceIcon, Dictionary] = {
	FaceIcon.DAMAGE: {"name": "{damage} Damage", "text": "The damage it deals when it attacks."},
	FaceIcon.LIFE: {"name": "{life} Life", "text": "The damage it can take before it dies."},
	FaceIcon.DAY_STAT: {"name": "{day} Day stat", "text": DAY_STAT_TEXT},
	FaceIcon.NIGHT_STAT: {"name": "{night} Night stat", "text": NIGHT_STAT_TEXT},
	FaceIcon.ARMOR: {"name": "{armor} Armor", "text": ARMOR_TEXT},
	FaceIcon.THORNS: {"name": "{thorns} Thorns", "text": THORNS_TEXT},
	FaceIcon.PIERCE: {"name": "{pierce} Pierce", "text": PIERCE_TEXT},
	FaceIcon.POISON: {"name": "{poison} Poison", "text": POISON_TEXT},
	FaceIcon.BRITTLE: {"name": "{brittle} Brittle", "text": BRITTLE_TEXT},
	FaceIcon.FRAIL: {"name": "{frail} Frail", "text": FRAIL_TEXT},
	FaceIcon.POISON_HIT: {"name": "{poison_hit} Poison", "text": POISON_TEXT},
	FaceIcon.BRITTLE_HIT: {"name": "{brittle_hit} Brittle", "text": BRITTLE_TEXT},
	FaceIcon.FRAIL_HIT: {"name": "{frail_hit} Frail", "text": FRAIL_TEXT},
}

static var _token_pattern := RegEx.create_from_string("\\{(\\w+)\\}")

## `description` with its tokens drawn as icons `icon_size` tall, as BBCode
## for a RichTextLabel.
static func to_bbcode(description: String, icon_size := ICON_SIZE) -> String:
	return _replace_tokens(description, func(token: String) -> String:
		return _icon(TOKEN_ICONS[token], icon_size))

## `description` with its tokens written as words, each apart from the words
## around it, e.g. "{all}Grow +1 {day}{night}" becomes
## "all Grow +1 day night".
static func to_plain(description: String) -> String:
	var spaced := _replace_tokens(description, func(token: String) -> String:
		return " %s " % token)
	return " ".join(spaced.split(" ", false))

## Explains the keywords `data`'s ability in `shift` uses, one BBCode text
## each: the name (icons `icon_size` tall) on its own line, then what it
## means. In the order they first appear in the description, as it is read
## left to right; none without an ability.
static func get_keywords(data: CardData, shift: Shift.Type, icon_size := ICON_SIZE) -> PackedStringArray:
	var lines := PackedStringArray()
	var ability := data.get_ability(shift)
	if ability == null:
		return lines
	var description := ability.get_description(data, shift)
	# Each keyword found, with where it starts.
	var found : Array[Array] = []
	for keyword in KEYWORDS:
		var hit := RegEx.create_from_string(keyword["pattern"] as String).search(description)
		if hit != null:
			found.append([hit.get_start(), keyword])
	found.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as int) < (b[0] as int))
	for entry in found:
		var keyword := entry[1] as Dictionary
		lines.append(_explain(to_bbcode(keyword["name"] as String, icon_size),
				keyword["text"] as String))
	return lines

## Explains card type `type` as BBCode, like a keyword (get_keywords()): its
## icon (`icon_size` tall) and name on their own line, then what it means.
static func get_type_text(type: CardData.Type, icon_size := ICON_SIZE) -> String:
	return _explain("%s %s" % [_icon(CardFace.TYPE_ICONS[type].resource_path, icon_size), TYPE_NAMES[type]],
			TYPE_TEXTS[type])

## Explains face icon `icon` as BBCode, like a keyword (get_keywords()): its
## name (icons `icon_size` tall) on its own line, then what it means.
static func get_face_text(icon: FaceIcon, icon_size := ICON_SIZE) -> String:
	var entry := FACE_ICONS[icon]
	return _explain(to_bbcode(entry["name"] as String, icon_size), entry["text"] as String)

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
