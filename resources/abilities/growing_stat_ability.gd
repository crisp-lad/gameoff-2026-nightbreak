## Changes this card's own stat by `amount` (from StatModifierAbility) every
## time it triggers, and the change is kept: each shift adds to the last
## instead of replacing it, so a card with this ability in both shifts gains
## `amount` on every shift. `stat` picks whether the day stat, the night stat
## or both grow, whichever shift the ability triggered in.
## Unlike other stat abilities, a persistent card's (CREATURE or MODIFIER)
## change is not scoped to the shift it triggered in, because growing over
## shifts is the point of the ability. It still only lasts while the card is
## in play: a card leaving play drops all its modifiers, so the growth starts
## over if it is played again.
class_name GrowingStatAbility extends StatModifierAbility

enum Stat { DAY, NIGHT, BOTH }

## Which of this card's stats grow.
@export var stat : Stat = Stat.BOTH

func get_description() -> String:
	return "Grow %+d %s" % [amount, get_stat_text(stat)]

## Names the stat(s) `grown_stat` picks, for descriptions. Shared with
## AdjacentGrowingStatAbility.
static func get_stat_text(grown_stat: Stat) -> String:
	match grown_stat:
		Stat.DAY: return "day stat"
		Stat.NIGHT: return "night stat"
	return "stat"

func _add_modifier(_card: Card, target: Card, modifier: StatModifier, _shift: Shift.Type) -> void:
	add_growth(target, modifier, stat)

## Adds `modifier` to `target` for the chosen `stat`(s) until it is removed.
## Shared with AdjacentGrowingStatAbility.
static func add_growth(target: Card, modifier: StatModifier, grown_stat: Stat) -> void:
	match grown_stat:
		Stat.DAY: target.add_stat_modifier(modifier, Shift.Type.DAY)
		Stat.NIGHT: target.add_stat_modifier(modifier, Shift.Type.NIGHT)
		Stat.BOTH: target.add_modifier(modifier)
