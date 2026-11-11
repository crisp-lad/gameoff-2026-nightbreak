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

## Calls `action` with `target` when `card` leaves play, unless `target` has
## been freed by then. Returns the callable that does it, so it can also be
## connected to other signals (e.g. EventBus.shifted). Running it twice calls
## `action` twice, so `action` must be harmless to repeat.
## Ability resources are shared between cards, so the signal connection holds
## the per-card state. A lambda is used instead of bind(): callables that
## differ only in their bound arguments count as the same connection, so a
## second trigger on the same target (e.g. in the next shift) would fail to
## connect. `target` is held as a WeakRef because Godot logs an error when a
## lambda runs after one of its captured objects was freed.
static func _on_card_leaves(card: Card, target: Object, action: Callable) -> Callable:
	var target_ref : WeakRef = weakref(target)
	var run := func() -> void:
		var current : Object = target_ref.get_ref()
		if current != null:
			action.call(current)
	card.tree_exiting.connect(run, CONNECT_ONE_SHOT)
	return run
