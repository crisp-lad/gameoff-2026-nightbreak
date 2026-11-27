## The player's options, changed in OptionsDialog: music and sound effects
## volume, fullscreen and animation speed. Each is applied as it changes
## (apply(), or Fullscreen.set_on() for fullscreen) and saved to `path` between sessions, as a ConfigFile. The main
## menu loads them as the game starts (load_saved()).
##
## - The volumes set the Music and SFX buses' volume (Audio.MUSIC_BUS,
##   Audio.SFX_BUS); 0 mutes the bus.
## - The animation speed scales the whole game's clock (Engine.time_scale,
##   TIME_SCALES), so every tween, timer and pause plays faster or slower,
##   also those that don't go through Animations. Timers that measure the
##   player's input (CardPress's long press) ignore it.
## - `fullscreen` is whether the player wants it, on by default on a phone's
##   web browser. It changes only when the player flips the switch, not when
##   the window leaves fullscreen another way (Escape, a phone's back
##   gesture), so the next session still starts fullscreen. Switching the
##   window is Fullscreen's job. A browser only allows fullscreen in answer
##   to a tap, so on the web it isn't entered on load but on the session's
##   first tap of a main menu button (restore_fullscreen()).
##
## Only the game itself loads and saves them (`saving`): the tests and tools
## run as `-s` scripts and keep the defaults, so a player's animation speed
## or volume never changes a simulation, a test or a recording.
class_name Settings extends RefCounted

const PATH := "user://settings.cfg"
const SECTION := "options"
enum AnimationSpeed { SLOW, NORMAL, FAST }
## How fast the game's clock runs at each animation speed.
const TIME_SCALES : Dictionary[AnimationSpeed, float] = {
	AnimationSpeed.SLOW: 0.75,
	AnimationSpeed.NORMAL: 1.0,
	AnimationSpeed.FAST: 1.5,
}
## The volumes' default, from 0 (muted) to 1 (as mixed).
const DEFAULT_VOLUME := 1.0

## Whether the options are loaded and saved: on only in the game itself, off
## when a script runs as the main loop (`-s`), as the tests and every tool
## do (like RunManager.saving). Tests of saving turn it on, with `path` in a
## folder of their own.
static var saving := (Engine.get_main_loop() as SceneTree).get_script() == null
static var path := PATH
static var music_volume := DEFAULT_VOLUME
static var sfx_volume := DEFAULT_VOLUME
static var fullscreen := MobileUi.is_mobile_web()
static var animation_speed := AnimationSpeed.NORMAL

# Whether load_saved() has run, so returning to the menu doesn't reload them.
static var _loaded := false
# Whether restore_fullscreen() has run, so it only happens once a session.
static var _fullscreen_restored := false

## Loads the saved options and applies them, the first time it is called
## while `saving`. Missing or unreadable values keep their defaults.
static func load_saved() -> void:
	if not saving or _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(path) == OK:
		music_volume = _read_volume(file, "music_volume", music_volume)
		sfx_volume = _read_volume(file, "sfx_volume", sfx_volume)
		var saved_fullscreen : Variant = _read(file, "fullscreen")
		if saved_fullscreen is bool:
			fullscreen = saved_fullscreen as bool
		var speed : Variant = _read(file, "animation_speed")
		if speed is int and TIME_SCALES.has(speed as int):
			animation_speed = speed as AnimationSpeed
	apply()
	if not OS.has_feature("web"):
		Fullscreen.set_on(fullscreen)

## Enters fullscreen if the player wants it, the first time it is called in a
## session. The main menu calls it when one of its buttons is pressed: on
## the web, the first moment a browser allows it.
static func restore_fullscreen() -> void:
	if _fullscreen_restored:
		return
	_fullscreen_restored = true
	if fullscreen:
		Fullscreen.set_on(true)

## Saves the options to `path`, while `saving`.
static func save() -> void:
	if not saving:
		return
	var file := ConfigFile.new()
	file.set_value(SECTION, "music_volume", music_volume)
	file.set_value(SECTION, "sfx_volume", sfx_volume)
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "animation_speed", animation_speed)
	var error := file.save(path)
	if error != OK:
		push_error("Settings: can't write %s (%s)" % [path, error_string(error)])

## Applies the options to the audio buses and the game's clock. Fullscreen
## is switched apart (Fullscreen.set_on()), only when the player asks, so
## changing a volume never pulls a window the player left back into
## fullscreen.
static func apply() -> void:
	_set_bus_volume(Audio.MUSIC_BUS, music_volume)
	_set_bus_volume(Audio.SFX_BUS, sfx_volume)
	Engine.time_scale = TIME_SCALES[animation_speed]

## Puts the defaults back and applies them, unsaved, with `path` back to
## PATH. For tests, which may change them.
static func reset() -> void:
	saving = false
	path = PATH
	_loaded = false
	_fullscreen_restored = false
	music_volume = DEFAULT_VOLUME
	sfx_volume = DEFAULT_VOLUME
	fullscreen = MobileUi.is_mobile_web()
	animation_speed = AnimationSpeed.NORMAL
	apply()

# The volume saved as `key`, between 0 and 1, or `default` if it isn't a
# number.
static func _read_volume(file: ConfigFile, key: String, default: float) -> float:
	var volume : Variant = _read(file, key)
	if not (volume is float or volume is int):
		return default
	return clampf(float(volume), 0.0, 1.0)

# The value saved as `key`, or null if there is none. get_value() logs an
# error for a missing key, even with null as its default.
static func _read(file: ConfigFile, key: String) -> Variant:
	return file.get_value(SECTION, key) if file.has_section_key(SECTION, key) else null

static func _set_bus_volume(bus_name: StringName, volume: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(bus, volume <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
