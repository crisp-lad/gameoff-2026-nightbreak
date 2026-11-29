## Spaces out cards that start flying together, so they are seen going one by
## one: each card booked starts at least `gap` seconds after the one booked
## before it (DiscardPile.discard(), Hand.draw_card()). It only hands out
## start times; the zone waits for them in the card's own tween, which dies
## with the card.
## A tween's wait can end early after a long frame (it is stepped by the
## whole frame's delta), so when it ends the zone checks seconds_until() and
## waits again if the start hasn't come (Hand._on_draw_wait_over(),
## DiscardPile._on_wait_over()).
class_name FlightQueue extends RefCounted

# When the next card booked may start flying, in Time.get_ticks_msec().
var _next_start_msec := 0

## Books a flight and returns when it may start, in Time.get_ticks_msec():
## now, or `gap` seconds after the last flight booked started, whichever is
## later. While animations are off every flight starts at once.
func book(gap: float) -> int:
	var start := maxi(_next_start_msec, Time.get_ticks_msec())
	_next_start_msec = start + roundi(Animations.duration(gap) * 1000.0)
	return start

## Seconds left until `start_msec` (from book()), or 0 once it has passed.
static func seconds_until(start_msec: int) -> float:
	return maxi(start_msec - Time.get_ticks_msec(), 0) / 1000.0
