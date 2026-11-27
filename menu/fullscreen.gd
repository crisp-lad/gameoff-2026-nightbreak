## Whether the game is fullscreen, and switching it, for Settings and
## OptionsDialog.
##
## - In a web browser, fullscreen is only allowed in answer to a tap or click,
##   and only where the browser supports it for a page: iPhone browsers don't
##   (only video goes fullscreen there). `supported` is false there
##   (browser_allows()), and the options show a hint instead of a switch that
##   would do nothing.
## - On a phone's web browser, entering fullscreen also turns the game to
##   landscape (LANDSCAPE_LOCK_JS), which a browser only allows in fullscreen,
##   so a phone held upright still shows the whole game.
## - The window can leave fullscreen without the game asking (Escape, or a
##   phone's back gesture), so is_on() always reads the window; Godot keeps
##   its window mode up to date with the browser's.
class_name Fullscreen extends RefCounted

## Run once, in the browser: locks the screen to landscape each time the page
## enters fullscreen. A refused lock is ignored.
const LANDSCAPE_LOCK_JS := """
document.addEventListener('fullscreenchange', function () {
	if (document.fullscreenElement && screen.orientation && screen.orientation.lock) {
		screen.orientation.lock('landscape').catch(function () {});
	}
});
"""
const SUPPORTED_JS := "!!(document.fullscreenEnabled || document.webkitFullscreenEnabled)"

## Whether the game can go fullscreen here. Tests may set it; GameTest puts
## it back after each test.
static var supported := browser_allows()

static var _landscape_lock_added := false

## Whether the window is fullscreen now.
static func is_on() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

## Enters or leaves fullscreen, if it is `supported` and not already so. In a
## browser, call it in answer to a tap or click.
static func set_on(on: bool) -> void:
	if not supported or on == is_on():
		return
	if on and MobileUi.is_mobile_web() and not _landscape_lock_added:
		_landscape_lock_added = true
		JavaScriptBridge.eval(LANDSCAPE_LOCK_JS)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on
			else DisplayServer.WINDOW_MODE_WINDOWED)

## False on an iPhone's browser, which doesn't allow this page to go
## fullscreen, true everywhere else. The browser's own answer (SUPPORTED_JS)
## is only asked on iOS, so that an answer that fails or misleads elsewhere
## never hides a switch that works (it did on a desktop browser); iPads,
## which do allow it, still get the switch.
static func browser_allows() -> bool:
	return not OS.has_feature("web_ios") or JavaScriptBridge.eval(SUPPORTED_JS, true) == true
