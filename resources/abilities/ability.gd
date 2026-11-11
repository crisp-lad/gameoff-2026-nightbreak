@abstract
class_name Ability extends Resource

## Runs the ability for `card`. `shift` is the shift it was triggered in, so
## effects that only last for that shift can be scoped to it.
@abstract func trigger_ability(card: Card, shift: Shift.Type) -> void

## Returns the short rules text shown on the card, e.g. "Draw 1 card".
@abstract func get_description() -> String

## Returns e.g. "1 card" or "2 cards", for descriptions.
static func count_text(count: int, noun: String) -> String:
	return "%d %s%s" % [count, noun, "" if count == 1 else "s"]

## True if the ability only does something on a card with stats (a CREATURE),
## for example because it changes the card's own stat. The CardData inspector
## doesn't offer it for other card types. Override it in a subclass to change
## it; CardData calls it on the script, so it must stay static.
static func needs_stats() -> bool:
	return false
