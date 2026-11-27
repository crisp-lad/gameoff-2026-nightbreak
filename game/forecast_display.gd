## Shows the combat forecast (CombatForecast) on the board while the player
## asks for it: tapping the shift token (ShiftToken.pressed) in the player's
## turn turns it on, tapping it again turns it off, and it goes off when the
## turn ends or the game ends. While a tap would turn it on, the token pulses
## (ShiftToken.pulsing), so the player sees it can be tapped. While it is on,
## every card in play shows what it expects (Card.show_forecast(),
## CardForecast): a creature the stats it is expected to have after the
## player's combat and the monster's, greyed out with a skull if it is
## expected to die, a Pack amount the player creatures expected to be left,
## and a face-down card expected to be revealed an eye (not what it does). A
## label under the token says "Forecast" and what the cards can't show: a
## win, how many cards are revealed, or the cards a direct hit makes the
## player discard.
## It is forecast again at the end of each frame in which the board may have
## changed: a card played or drawn, a row or the hand changing (Stash counts
## the hand), a creature held back or let attack again, or a shift. A child of the ShiftToken (game.tscn).
class_name ForecastDisplay extends Node2D

## The label's font size, on desktop and on a phone (MobileUi).
const FONT_SIZE := 32
const MOBILE_FONT_SIZE := 48
## The label's width, centred under the token, and its gap below the icon.
const LABEL_WIDTH := 320.0
const LABEL_GAP := 8.0

# True while the forecast is shown.
var _on := false
# True while a new forecast is queued for the end of the frame.
var _queued := false
# The cards showing the forecast, to clear them.
var _shown : Array[Card] = []
var _label : OutlinedLabel

# --- Lifecycle ---

func _ready() -> void:
	_add_label()
	_token().pressed.connect(toggle)
	EventBus.turn_started.connect(_update_pulse.unbind(1))
	EventBus.turn_ended.connect(_hide_forecast.unbind(1))
	EventBus.game_ended.connect(_hide_forecast.unbind(1))
	for event : Signal in [EventBus.card_played, EventBus.card_drawn, EventBus.hold_changed]:
		event.connect(_queue_forecast.unbind(2))
	EventBus.shifted.connect(_queue_forecast.unbind(1))

# Under the token's icon, centred on it.
func _add_label() -> void:
	_label = OutlinedLabel.new(MOBILE_FONT_SIZE if MobileUi.enabled else FONT_SIZE)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size.x = LABEL_WIDTH
	var icon := get_parent().get_node(^"Icon") as Sprite2D
	var icon_bottom := icon.position.y + icon.get_rect().size.y * icon.scale.y / 2.0
	_label.position = Vector2(icon.position.x - LABEL_WIDTH / 2.0, icon_bottom + LABEL_GAP)
	_label.visible = false
	add_child(_label)

# --- Showing ---

## Turns the forecast on, if the player's turn can end now
## (TurnManager.can_end_turn()), or off.
func toggle() -> void:
	if _on:
		_hide_forecast()
		return
	if _can_show():
		_on = true
		_watch_zones(true)
		_show_forecast()
		_update_pulse()

## True while the forecast is shown.
func is_on() -> bool:
	return _on

# Hides the forecast if it is on, and updates the pulse either way: a turn
# or the game ending also ends the player's chance to tap.
func _hide_forecast() -> void:
	if _on:
		_on = false
		_watch_zones(false)
		_clear_cards()
		_label.visible = false
	_update_pulse()

# Forecasts again from the board as it is now and shows it.
func _show_forecast() -> void:
	_queued = false
	if not _on:
		return
	_clear_cards()
	var forecast := CombatForecast.predict()
	if forecast == null:
		return
	for card in forecast.get_cards():
		card.show_forecast(forecast.get_card_forecast(card))
		_shown.append(card)
	_label.text = get_text(forecast)
	_label.visible = true

## The label's text for `forecast`: "Forecast", then a line each for a win,
## the cards revealed and a direct hit's discards.
static func get_text(forecast: CombatForecast) -> String:
	var lines : PackedStringArray = ["Forecast"]
	if forecast.wins:
		lines.append("Monster defeated!")
	if forecast.reveals > 0:
		lines.append("Reveals %s" % Ability.count_text(forecast.reveals, "card"))
	if forecast.direct_hit_discards > 0:
		lines.append("Hit! Discard %s" % Ability.count_text(forecast.direct_hit_discards, "card"))
	return "\n".join(lines)

func _clear_cards() -> void:
	for card in _shown:
		if is_instance_valid(card):
			card.clear_forecast()
	_shown.clear()

# True if a tap would show the forecast: the player's turn can end now
# (TurnManager.can_end_turn()).
static func _can_show() -> bool:
	var turn_manager := TurnManager.get_turn_manager()
	return turn_manager != null and turn_manager.can_end_turn(Side.Type.PLAYER)

func _token() -> ShiftToken:
	return get_parent() as ShiftToken

# --- Pulse ---

# The token pulses while a tap would show the forecast.
func _update_pulse() -> void:
	_token().pulsing = not _on and _can_show()

# --- Refreshing ---

# Forecasts again at the end of the frame, once however often the board
# changes in it, while the forecast is on.
func _queue_forecast() -> void:
	if _on and not _queued:
		_queued = true
		_show_forecast.call_deferred()

# Connects (or with `watch` false, disconnects) a new forecast to every
# change of both rows and the player's hand.
func _watch_zones(watch: bool) -> void:
	var zones : Array[CardZone] = [PlayArea.get_for_side(Side.Type.PLAYER),
			PlayArea.get_for_side(Side.Type.MONSTER), Hand.get_player_hand()]
	for zone in zones:
		if zone == null:
			continue
		if watch and not zone.child_order_changed.is_connected(_queue_forecast):
			zone.child_order_changed.connect(_queue_forecast)
		elif not watch and zone.child_order_changed.is_connected(_queue_forecast):
			zone.child_order_changed.disconnect(_queue_forecast)
