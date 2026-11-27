## An on-hit effect on an attacking card (held by Card) for one shift: every
## hit the card's attacks land in that shift gives the defender `amount`
## stacks of `status` (create_status(), Card.add_status(), Combat), even a
## hit its armor blocks. The on-hit abilities (PoisonAbility, BrittleAbility,
## FrailAbility and their neighbour versions) give it. Like Thorns, it is a
## StatModifier so that those abilities can add and remove it exactly like
## stat changes (StatModifierAbility), but it never counts towards a stat
## (CardEffects).
class_name OnHit extends StatModifier

## The status each hit gives (Poison, Brittle, Frail).
enum Status { POISON, BRITTLE, FRAIL }

## Each status's keyword, for descriptions ("Poison 1") and AbilityText.
const STATUS_NAMES : Dictionary[Status, String] = {
	Status.POISON: "Poison",
	Status.BRITTLE: "Brittle",
	Status.FRAIL: "Frail",
}

## Each status's on-hit icon token (AbilityText.TOKEN_ICONS), drawn before
## its keyword in descriptions ("Apply {poison_hit} Poison 1"): the status's
## own icon on an impact burst, so it doesn't read as stacks on the card.
const STATUS_TOKENS : Dictionary[Status, String] = {
	Status.POISON: "poison_hit",
	Status.BRITTLE: "brittle_hit",
	Status.FRAIL: "frail_hit",
}

var status : Status

func _init(p_status: Status, p_amount: int) -> void:
	super(p_amount)
	status = p_status

func with_amount(p_amount: int) -> StatModifier:
	return OnHit.new(status, p_amount)

## The status's keyword: "Poison", "Brittle" or "Frail".
func get_effect_name() -> String:
	return STATUS_NAMES[status]

## An on-hit counts only in the shift its ability triggered in, like Piercing.
func counts_in_its_shift_only() -> bool:
	return true

## The status's on-hit icon as a description token: "{poison_hit}".
func get_token() -> String:
	return "{%s}" % STATUS_TOKENS[status]

## A new status of `amount` stacks for one hit, to add to the defender.
func create_status() -> StatModifier:
	match status:
		Status.POISON: return Poison.new(amount)
		Status.BRITTLE: return Brittle.new(amount)
	return Frail.new(amount)

## The shifts the status of a hit landed in `shift` counts in: Poison in
## both, since it hurts at the end of every round whatever the shift;
## Brittle and Frail only in `shift`, lowering the armor or damage of that
## shift.
func get_status_shifts(shift: Shift.Type) -> Array[Shift.Type]:
	if status == Status.POISON:
		return [Shift.Type.DAY, Shift.Type.NIGHT]
	return [shift]
