extends Node

## Autoload: plays the game's music and sound effects, on the Music and SFX
## buses (default_bus_layout.tres). An autoload, not a node in the game scene,
## so the music keeps playing while the scene reloads between fights.
##
## Game events play their sound from here, by listening to EventBus (see
## _ready()), so the game code doesn't call it. Feedback that EventBus doesn't
## announce (a button pressed or hovered, the forecast tapped, a card picked
## up, hovered or discarded from the hand, poison damage, a reveal, the pause
## menu opening and closing) calls play_sfx(), play_hover_sfx() or
## bind_button() directly.
##
## Most sound effects play PLACEHOLDER_SFX until they get a file of their own.
##
## The music is a track (MAIN on the main menu, BASE in a fight) with, in a
## fight, layers on top (LAYERS; see play_music()): a day and a night layer
## (DAY, NIGHT), of which only the current shift's is heard, each shift
## (EventBus.shifted) crossfading to it, and the BOSS layer, heard only in the
## boss fight.
##
## It plays on while the game is paused (PauseMenu).
##
## While `enabled` is false nothing plays: the simulator turns it off, like
## Animations, so simulated games don't spend time on sounds.

## Emitted for each sound effect play_sfx() plays (not while disabled), so
## tests can check which events make which sound.
signal sfx_played(id: Sfx)

enum Sfx {
	BUTTON, FORECAST_CLICK, BUTTON_HOVER,
	CARD_DRAW, CARD_PICK_UP, CARD_DISCARD, CARD_PLAY, HAND_CARD_HOVER,
	HIT, ON_HIT_DAMAGE, CARD_KILL, MONSTER_KILL, BOSS_KILL, REVEAL,
	DAY_SHIFT, NIGHT_SHIFT, TURN_START,
	WIN_ROUND, LOSE_GAME, WIN_GAME,
	OPEN_MENU, CLOSE_MENU,
}
enum Music { MAIN, BASE, BOSS, DAY, NIGHT }

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

## The stand-in for every sound effect that has no file of its own yet.
const SFX_STREAMS : Dictionary[Sfx, AudioStream] = {
	Sfx.BOSS_KILL: preload("uid://bglxrli4t5gj4"),
	Sfx.BUTTON: preload("uid://d0pwkhmc106f2"),
	Sfx.BUTTON_HOVER: preload("uid://bl8h55fyrf0b6"),
	Sfx.CARD_DISCARD: preload("uid://ccw8liauyhg2k"),
	Sfx.CARD_DRAW: preload("uid://bp6an2kxa5xqw"),
	Sfx.CARD_KILL: preload("uid://cv12pnnnyepws"),
	Sfx.CARD_PICK_UP: preload("uid://dhn2ksg75jlgt"),
	Sfx.CARD_PLAY: preload("uid://epstifyfc0bs"),
	Sfx.CLOSE_MENU: preload("uid://cr2yxf83b77f6"),
	Sfx.DAY_SHIFT: preload("uid://bthtkufh6r6ue"),
	Sfx.FORECAST_CLICK: preload("res://assets/sfx/forecast_click.wav"),
	Sfx.HAND_CARD_HOVER: preload("uid://cik4lk7w6o341"),
	Sfx.HIT: preload("uid://lw7o7nkg700o"),
	Sfx.LOSE_GAME: preload("uid://c761txqr1pnjw"),
	Sfx.MONSTER_KILL: preload("uid://k28erqkk8u0s"),
	Sfx.NIGHT_SHIFT: preload("uid://4gcr77xj4520"),
	Sfx.ON_HIT_DAMAGE: preload("uid://cy1hkeox1dt8d"),
	Sfx.OPEN_MENU: preload("uid://cr145f0dccpm2"),
	Sfx.REVEAL: preload("uid://dvh4xpcp7lqh3"),
	Sfx.TURN_START: preload("uid://b3qr5sh0jj60g"),
	Sfx.WIN_GAME: preload("uid://bqhxs5fhnewsb"),
	Sfx.WIN_ROUND: preload("uid://h4n3aiwc5iu5")
}
## The sound each shift (EventBus.shifted) plays.
const SHIFT_SFX : Dictionary[Shift.Type, Sfx] = {
	Shift.Type.DAY: Sfx.DAY_SHIFT,
	Shift.Type.NIGHT: Sfx.NIGHT_SHIFT,
}
## The sound each game end (EventBus.game_ended) plays: a fight won (a round
## of the run), the boss defeated (the run won) or the game lost.
const GAME_END_SFX : Dictionary[GameResult.Type, Sfx] = {
	GameResult.Type.MONSTER_DEFEATED: Sfx.WIN_ROUND,
	GameResult.Type.BOSS_DEFEATED: Sfx.WIN_GAME,
	GameResult.Type.OUT_OF_CARDS: Sfx.LOSE_GAME,
}
## Looped in their import settings (MAIN loops back to 5 seconds in, past its
## intro: loop_offset). The layers (DAY, NIGHT, BOSS) are as long as BASE,
## so they stay in step with it.
const MUSIC_STREAMS : Dictionary[Music, AudioStream] = {
	Music.MAIN: preload("res://assets/music/main.ogg"),
	Music.BASE: preload("res://assets/music/base.ogg"),
	Music.BOSS: preload("res://assets/music/boss.ogg"),
	Music.DAY: preload("res://assets/music/day.ogg"),
	Music.NIGHT: preload("res://assets/music/night.ogg"),
}
## The layers played over a fight's track, silent until faded in.
const LAYERS : Array[Music] = [Music.DAY, Music.NIGHT, Music.BOSS]
## The layer heard over a fight's track in each shift.
const SHIFT_LAYERS : Dictionary[Shift.Type, Music] = {
	Shift.Type.DAY: Music.DAY,
	Shift.Type.NIGHT: Music.NIGHT,
}
## Seconds a track fades in, and a layer fades in or out over.
const MUSIC_FADE := 1.0
const LAYER_FADE := 1.5

## How many copies of one sound effect can play at once. A combat with many
## hits then plays them overlapping, without one sound getting ever louder.
const SFX_POLYPHONY := 4
## How far play_sfx() varies a sound's pitch at random by default, as a
## fraction of it, so a sound repeated quickly doesn't sound mechanical.
const PITCH_JITTER := 0.05
## Sound effects that fade in as they start and out as they end, and the
## seconds each fade takes. A fade takes at most half the sound, so a short
## one still reaches full volume.
const SFX_FADES : Dictionary[Sfx, float] = {
	Sfx.DAY_SHIFT: 0.5,
	Sfx.NIGHT_SHIFT: 0.5,
}

## False plays nothing (see the class comment). Whoever turns it off turns it
## back on.
var enabled := true

# One player per sound effect (max_polyphony lets it overlap itself).
var _sfx_players : Dictionary[Sfx, AudioStreamPlayer] = {}
var _track_player : AudioStreamPlayer
# One player per layer (LAYERS), and the volume (0 or 1) it is at or fading
# to.
var _layer_players : Dictionary[Music, AudioStreamPlayer] = {}
var _layer_volumes : Dictionary[Music, float] = {}
# The volume fade running on each player (_new_fade()).
var _fades : Dictionary[AudioStreamPlayer, Tween] = {}

# --- Lifecycle ---

func _ready() -> void:
	# The music and the button sounds go on while the pause menu (PauseMenu)
	# pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id : Sfx in SFX_STREAMS:
		_sfx_players[id] = _add_player(SFX_BUS, SFX_STREAMS[id])
		_sfx_players[id].max_polyphony = SFX_POLYPHONY
	_track_player = _add_player(MUSIC_BUS)
	for layer : Music in LAYERS:
		_layer_players[layer] = _add_player(MUSIC_BUS, MUSIC_STREAMS[layer])

	EventBus.game_started.connect(_on_game_started)
	EventBus.shifted.connect(_on_shifted)
	EventBus.card_drawn.connect(_on_card_drawn)
	EventBus.card_played.connect(_on_card_played)
	EventBus.hit.connect(play_sfx.bind(Sfx.HIT).unbind(1))
	EventBus.killed.connect(_on_killed)
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.game_ended.connect(_on_game_ended)

func _add_player(bus: StringName, stream: AudioStream = null) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.stream = stream
	add_child(player)
	return player

# --- Sound effects ---

## Plays sound effect `id`, its pitch varied at random by up to
## `pitch_jitter` (a fraction of it; 0 plays it as recorded), faded in and
## out if it is one of SFX_FADES.
func play_sfx(id: Sfx, pitch_jitter := PITCH_JITTER) -> void:
	if not enabled:
		return
	var player := _sfx_players[id]
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()
	if SFX_FADES.has(id):
		_fade_sfx(id)
	sfx_played.emit(id)

# Fades sound effect `id`, just started, in from silence and back out by its
# end (SFX_FADES), its length counted at the pitch it plays at. Playing it
# again restarts the fade, for every copy still playing.
func _fade_sfx(id: Sfx) -> void:
	var player := _sfx_players[id]
	var seconds := player.stream.get_length() / player.pitch_scale
	var fade := minf(SFX_FADES[id], seconds / 2.0)
	player.volume_linear = 0.0
	var tween := _new_fade(player)
	tween.tween_property(player, ^"volume_linear", 1.0, fade)
	tween.tween_interval(seconds - 2.0 * fade)
	tween.tween_property(player, ^"volume_linear", 0.0, fade)

## Plays hover sound effect `id`, on desktop only: on a phone (MobileUi) a
## tap moves the emulated mouse onto what it taps, which would play the hover
## sound with every press.
func play_hover_sfx(id: Sfx) -> void:
	if not MobileUi.enabled:
		play_sfx(id)

## Makes `button` play sound effect `id` whenever it is pressed, and
## BUTTON_HOVER when the mouse moves onto it while it can be pressed.
func bind_button(button: BaseButton, id := Sfx.BUTTON) -> void:
	button.pressed.connect(play_sfx.bind(id))
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			play_hover_sfx(Sfx.BUTTON_HOVER))

# A player creature dies to CARD_KILL. A monster kill defeats the monster
# (TurnManager), BOSS_KILL in the boss fight.
func _on_killed(side: Side.Type) -> void:
	if side == Side.Type.PLAYER:
		play_sfx(Sfx.CARD_KILL)
	else:
		play_sfx(Sfx.BOSS_KILL if RunManager.is_boss_fight() else Sfx.MONSTER_KILL)

# The player's draws only: the monster has no deck.
func _on_card_drawn(side: Side.Type, _card: CardData) -> void:
	if side == Side.Type.PLAYER:
		play_sfx(Sfx.CARD_DRAW)

# The player's plays only: the monster plays its whole deck at once on game
# start (Monster.play_starting_cards()), which would be a burst of sounds.
func _on_card_played(side: Side.Type, _card: CardData) -> void:
	if side == Side.Type.PLAYER:
		play_sfx(Sfx.CARD_PLAY)

func _on_turn_started(side: Side.Type) -> void:
	if side == Side.Type.PLAYER:
		play_sfx(Sfx.TURN_START)

func _on_game_ended(result: GameResult.Type) -> void:
	play_sfx(GAME_END_SFX[result])

# --- Music ---

## Plays track `id` (MAIN or BASE), fading it in. BASE starts every layer
## (LAYERS) with it, silent until faded in, so they keep in step with it; MAIN
## stops them. Does nothing if `id` is already playing, so a new fight
## (game_started) carries the music on instead of restarting it.
func play_music(id: Music) -> void:
	if not enabled or is_playing_music(id):
		return
	_track_player.stream = MUSIC_STREAMS[id]
	_track_player.volume_linear = 0.0
	_track_player.play()
	_new_fade(_track_player).tween_property(_track_player, ^"volume_linear", 1.0, MUSIC_FADE)
	for layer : Music in LAYERS:
		_fade_layer(layer, 0.0, 0.0)
		_layer_players[layer].volume_linear = 0.0
		_layer_players[layer].stop()
		if id == Music.BASE:
			_layer_players[layer].play()

## True while track or layer `id` is playing (a layer also while silent).
func is_playing_music(id: Music) -> bool:
	var player := _layer_players[id] if _layer_players.has(id) else _track_player
	return player.playing and player.stream == MUSIC_STREAMS[id]

## True while layer `id` is playing and heard, or fading in.
func is_layer_heard(id: Music) -> bool:
	return is_playing_music(id) and _layer_volumes.get(id, 0.0) > 0.0

# Fades in the BOSS layer in the boss fight, out in any other. Run.monster
# is set before the game starts (Game._ready()).
func _on_game_started() -> void:
	play_music(Music.BASE)
	_fade_layer(Music.BOSS, 1.0 if RunManager.is_boss_fight() else 0.0)

# Plays the new shift's sound (SHIFT_SFX) and crossfades to its layer.
func _on_shifted(shift: Shift.Type) -> void:
	play_sfx(SHIFT_SFX[shift])
	for layer : Music in SHIFT_LAYERS.values():
		_fade_layer(layer, 1.0 if layer == SHIFT_LAYERS[shift] else 0.0)

# Fades layer `id` to `volume` (linear) over `seconds`.
func _fade_layer(id: Music, volume: float, seconds := LAYER_FADE) -> void:
	if not enabled:
		return
	_layer_volumes[id] = volume
	_new_fade(_layer_players[id]).tween_property(_layer_players[id], ^"volume_linear", volume, seconds)

# --- Fades ---

# A new tween to fade `player`'s volume with, which stops the fade it had
# running, so two fades never fight over one player.
func _new_fade(player: AudioStreamPlayer) -> Tween:
	if _fades.has(player):
		_fades[player].kill()
	_fades[player] = create_tween()
	return _fades[player]
