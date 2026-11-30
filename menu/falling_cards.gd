## The cards drifting down behind the main menu (MainMenu), between its
## background and its title. Each falls at its own depth: a far card is
## smaller, darker and slower than a near one, and drawn behind it, so they
## read as layers. As it falls a card sways from side to side, leans with the
## sway and slowly turns over, showing its back for half of each turn (its
## width follows the turn, and it darkens edge-on). Every card is dimmed and
## see-through, so the title and buttons stay easy to read. A card that falls
## past the bottom is freed and a new one starts above the top, so the screen
## always holds count() cards. The first ones start anywhere on screen and
## fade in, so the menu doesn't open empty.
##
## The cards are creatures and monsters: the player's creature cards they can
## get (not those of unlocks not reached yet, Progress.get_available()), and
## the starting card of each monster they have fought (Progress.has_fought()),
## styled as in a fight, with the monster deck's back (Monster); a player card
## shows the player's card back (PLAYER_BACK_ART). So the menu gives nothing
## away, as the card gallery doesn't. The pools' files load one
## per frame, not all at once (ResourceFolder.load_all()), so the menu's first
## frame isn't delayed.
##
## Purely visual: nothing takes the mouse (UiTheme.ignore_mouse()), and with
## animations off (Animations.enabled) nothing is added or moves. It runs on
## real time, not the game's clock, so the animation speed option (Settings)
## doesn't change it.
class_name FallingCards extends Control

## How many cards are on screen; fewer on a phone (MobileUi), whose browser
## draws them more slowly.
const COUNT := 14
const MOBILE_COUNT := 9
## A card's scale, fall speed (pixels per second), brightness and opacity,
## from the farthest (x) to the nearest (y). Its depth is random between them.
## See-through, they blend into the background as a haze instead of reading
## as holes in it, and far ones fade the most.
const SCALES := Vector2(0.45, 1.0)
const FALL_SPEEDS := Vector2(30.0, 90.0)
const BRIGHTNESS := Vector2(0.55, 1.0)
const OPACITY := Vector2(1, 1)
## Every card is darkened by this night blue, so the title and buttons stay
## easy to read over them.
const DIM_COLOR := Color(0.83, 0.83, 0.83, 1.0)
## How dark a card gets edge-on, halfway through a turn, relative to face on.
const EDGE_SHADE := 0.55
## How fast a card turns over, in radians per second (a half turn every 4 to
## 10 seconds).
const FLIP_SPEEDS := Vector2(0.3, 0.8)
## How far a card sways each side of its line, in pixels at full scale, and
## how fast, in radians per second.
const SWAY_DISTANCE := 50.0
const SWAY_SPEEDS := Vector2(0.25, 0.6)
## How far a card leans at the end of its sway, in radians.
const LEAN := 0.2
## How far above the top a new card may start, in pixels past its height, so
## cards don't arrive in rows.
const SPAWN_SPREAD := 300.0
## Seconds the first cards take to fade in.
const FADE_IN := 1.2
## The back of a falling player card: the player's card back, as on their
## deck and discard pile (deck.tscn, discard_pile.tscn). A monster's shows the
## monster deck's back (Monster.CARD_BACK_ART).
const PLAYER_BACK_ART : Texture2D = preload("res://assets/cards/art/player_deck.png")

## One falling card and how it moves.
class Faller extends RefCounted:
	var card : Card
	## What it shows, from the pool (get_pool()).
	var entry : Resource
	## 0 the farthest, 1 the nearest.
	var depth : float
	## The centre of its sway, in pixels.
	var line_x : float
	var sway_phase : float
	var sway_speed : float
	## How far it has turned over, in radians: face up while its cosine is
	## positive.
	var flip : float
	var flip_speed : float
	## Seconds since it was added, for its fade-in.
	var age : float
	var fades_in : bool

var _fallers : Array[Faller] = []
## The pools' files not loaded yet, in random order.
var _paths := PackedStringArray()
## What can fall, loaded so far: creature cards (CardData) and monsters
## fought (MonsterData).
var _pool : Array[Resource] = []
## The cards of unlocks not reached yet, which never show.
var _locked : Array[CardData] = []
## How many cards were added so far: the first count() fill the screen.
var _added := 0

# --- Lifecycle ---

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for unlock in Progress.get_locked_card_unlocks():
		_locked.append_array(unlock.cards)
	var paths := Array(ResourceFolder.list_paths(StartingDeck.CARD_DIR) + ResourceFolder.list_paths(Run.MONSTER_DIR))
	paths.shuffle()
	_paths = PackedStringArray(paths)

func _process(delta: float) -> void:
	if not Animations.enabled:
		return
	_load_next()
	var seconds := delta / maxf(Engine.time_scale, 0.01)
	for faller in _fallers.duplicate():
		_move(faller, seconds)
	# Waits for more of the pool than is falling, so the first cards don't
	# all come from the few files loaded so far.
	var enough := _pool.size() > _fallers.size() or (is_pool_loaded() and not _pool.is_empty())
	if _fallers.size() < count() and enough:
		_add_card()

# --- Cards ---

## How many cards fall at once (COUNT, MOBILE_COUNT on a phone).
static func count() -> int:
	return MOBILE_COUNT if MobileUi.enabled else COUNT

## The cards falling now, farthest first.
func get_cards() -> Array[Card]:
	var cards : Array[Card] = []
	for faller in _fallers:
		cards.append(faller.card)
	return cards

## True once every file of the pools has loaded (get_pool()).
func is_pool_loaded() -> bool:
	return _paths.is_empty()

## What can fall, loaded so far: creature cards (CardData) and monsters
## (MonsterData).
func get_pool() -> Array[Resource]:
	return _pool

# Loads one more file of the pools, kept if it can show: a creature card the
# player can get, or a monster they fought.
func _load_next() -> void:
	if _paths.is_empty():
		return
	var resource := load(_paths[_paths.size() - 1])
	_paths.remove_at(_paths.size() - 1)
	var data := resource as CardData
	var monster := resource as MonsterData
	if (data != null and data.type == CardData.Type.CREATURE and not _locked.has(data)) \
			or (monster != null and Progress.has_fought(monster)):
		_pool.append(resource)

## A new card for `entry` of the pool (get_pool()): a creature card as it
## is, or a monster's starting card as in a fight.
static func create_card(entry: Resource) -> Card:
	var monster := entry as MonsterData
	if monster == null:
		var player_card := Card.create_for_display(entry as CardData)
		player_card.back_art = PLAYER_BACK_ART
		return player_card
	var card := Card.create_for_display(monster.starting_card)
	Monster.style_starting_card(card)
	Monster.style_deck_card(card)
	return card

# A random entry of the pool, one not falling now if there is one.
func _pick_entry() -> Resource:
	var falling := _fallers.map(func(faller: Faller) -> Resource: return faller.entry)
	var fresh := _pool.filter(func(entry: Resource) -> bool: return not falling.has(entry))
	return (fresh if not fresh.is_empty() else _pool).pick_random() as Resource

# Adds a random card at a random depth, drawn behind the nearer ones. Until
# the screen has filled once, it starts anywhere on it and fades in;
# afterwards above the top.
func _add_card() -> void:
	var faller := Faller.new()
	faller.entry = _pick_entry()
	faller.card = create_card(faller.entry)
	faller.depth = randf()
	faller.line_x = randf() * size.x
	faller.sway_phase = randf() * TAU
	faller.sway_speed = randf_range(SWAY_SPEEDS.x, SWAY_SPEEDS.y)
	faller.flip = randf() * TAU
	faller.flip_speed = randf_range(FLIP_SPEEDS.x, FLIP_SPEEDS.y)
	var index := 0
	while index < _fallers.size() and _fallers[index].depth < faller.depth:
		index += 1
	_fallers.insert(index, faller)
	add_child(faller.card)
	move_child(faller.card, index)
	UiTheme.ignore_mouse(faller.card)
	var card := faller.card
	card.pivot_offset = card.size / 2.0
	faller.fades_in = _added < count()
	_added += 1
	if faller.fades_in:
		card.position.y = randf_range(-card.size.y, size.y - card.size.y / 2.0)
	else:
		card.position.y = -card.size.y * 1.3 - randf() * SPAWN_SPREAD
	_move(faller, 0.0)

# Moves `faller` on by `seconds`: down, along its sway, and turning over.
# Past the bottom, it is freed for a new card (_add_card()).
func _move(faller: Faller, seconds: float) -> void:
	var card := faller.card
	var scale_now := lerpf(SCALES.x, SCALES.y, faller.depth)
	faller.age += seconds
	faller.sway_phase += faller.sway_speed * seconds
	faller.flip += faller.flip_speed * seconds
	card.position.y += lerpf(FALL_SPEEDS.x, FALL_SPEEDS.y, faller.depth) * seconds
	if card.position.y > size.y + card.size.y * 0.3:
		_fallers.erase(faller)
		card.queue_free()
		return
	var sway := sin(faller.sway_phase)
	card.position.x = faller.line_x + sway * SWAY_DISTANCE * scale_now - card.size.x / 2.0
	card.rotation = cos(faller.sway_phase) * LEAN
	var turn := cos(faller.flip)
	card.revealed = turn > 0.0
	card.scale = Vector2(scale_now * maxf(absf(turn), 0.02), scale_now)
	var brightness := lerpf(BRIGHTNESS.x, BRIGHTNESS.y, faller.depth) * lerpf(EDGE_SHADE, 1.0, absf(turn))
	var alpha := lerpf(OPACITY.x, OPACITY.y, faller.depth)
	if faller.fades_in:
		alpha *= clampf(faller.age / FADE_IN, 0.0, 1.0)
	card.modulate = Color(DIM_COLOR.r * brightness, DIM_COLOR.g * brightness, DIM_COLOR.b * brightness, alpha)
